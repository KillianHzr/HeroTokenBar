import HeroRules
import SwiftUI

/// The words of the idle game: where a wall stands, why it holds, where a place stands.
enum WallWords {
    /// "Campaign 9-3", "Wyrm's Lair, stage 11", "The Spire, floor 40".
    static func place(_ wall: Wall) -> String {
        switch wall.key {
        case "campaign": "\(tr("Campaign", "Campagne")) \(StageID.all.indices.contains(wall.stage) ? StageID.all[wall.stage].label : "")"
        case "tower": tr("The Spire, floor \(wall.stage)", "La Flèche, étage \(wall.stage)")
        default: tr("\(TeamKey(wall.key).name), stage \(wall.stage)", "\(TeamKey(wall.key).name), étape \(wall.stage)")
        }
    }

    /// Why it holds, in a few words.
    static func cause(_ cause: Cause) -> String {
        switch cause {
        case .outlasted(let turn): tr("The team falls at turn \(turn)", "L'équipe tombe au tour \(turn)")
        case .timedOut(let left): tr("Time runs out with the foes at \(Numbers.percent(left * 100)) of their life", "Le temps manque : il reste \(Numbers.percent(left * 100)) de vie aux ennemis")
        case .outhealed(let share): tr("The foes heal \(Numbers.percent(share * 100)) of the damage they take", "Les ennemis soignent \(Numbers.percent(share * 100)) des dégâts reçus")
        case .outpaced(let ratio): tr("The foes act \(String(format: "%.1f", ratio)) times as often", "Les ennemis jouent \(String(format: "%.1f", ratio).replacingOccurrences(of: ".", with: ",")) fois plus souvent")
        case .resisted(let share): tr("\(Numbers.percent(share * 100)) of the team's debuffs are resisted", "\(Numbers.percent(share * 100)) des malus de l'équipe sont résistés")
        case .seats(let have, let need): tr("Only \(have) heroes may enter, for \(need) seats", "Seulement \(have) héros admis pour \(need) places")
        case .warded(let hits): tr("Its guard takes \(hits) blows: many quick blows break it", "Sa garde encaisse \(hits) coups : il faut des coups multiples")
        }
    }

    /// Whether time alone will pass it: a mechanic, a lock or resisted debuffs ask for a hero, not for time.
    static func timePasses(_ wall: Wall) -> Bool {
        !wall.causes.contains { switch $0 { case .warded, .outhealed, .resisted, .seats: true; default: false } }
    }

    /// "for 3 h", "for 2 d".
    static func since(_ date: Date, now: Date) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds < 3600 { return tr("for less than an hour", "depuis moins d'une heure") }
        // Whole hours, written as everywhere else ("1 j 3 h", "1d 3h").
        let span = Numbers.duration((seconds / 3600).rounded(.down) * 3600)
        return tr("for \(span)", "depuis \(span)")
    }
}

/// A wall, as a row: where and since when, why, and the team the steward found, to take in one press.
struct WallRow: View {
    let store: AccountStore
    let wall: Wall
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let proposal = (wall.proposal ?? []).compactMap { store.hero($0) }
        let newcomer = proposal.first { id in !(store.account.teams[TeamKey(wall.key).key] ?? []).contains(id.id) } ?? proposal.first
        KitRow(title: WallWords.place(wall), detail: detail(newcomer)) {
            if let newcomer {
                HeroCard(hero: newcomer, width: 40, showsName: false)
            } else {
                KitIcon(symbol: "shield.lefthalf.filled", color: Kit.worse)
            }
        } trail: {
            if newcomer != nil {
                Button(tr("Take", "Prendre")) { store.adopt(wall.key) }.buttonStyle(.kit)
                    .help(tr("Puts this team in, until the wall falls", "Place cette équipe, jusqu'à la chute du mur"))
            } else {
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary)
            }
        }
    }

    private func detail(_ newcomer: Hero?) -> String {
        // French agrees with the place: "la Flèche, étage" is held ("bloqué"), every stage ("étape") is "bloquée".
        let held = tr("Held \(WallWords.since(wall.since, now: store.now))", "\(wall.key == "tower" ? "Bloqué" : "Bloquée") \(WallWords.since(wall.since, now: store.now))")
        let why = wall.causes.first.map(WallWords.cause) ?? tr("The foes are stronger", "Les ennemis sont plus forts")
        if let newcomer {
            return "\(held) · \(why). " + tr("With \(newcomer.data.shortName): \(wall.proposalWins) wins of \(wall.proposalTries) tried.", "Avec \(newcomer.data.shortName)\u{00A0}: \(wall.proposalWins) victoires sur \(wall.proposalTries) essais.")
        }
        return "\(held) · \(why). " + (WallWords.timePasses(wall) ? tr("Time alone should get past it.", "Le temps devrait suffire.") : tr("Power alone will not get past it.", "La puissance seule ne suffira pas."))
    }
}

/// What happened while the player worked: one line worth telling first, then four figures.
struct ReportBlock: View {
    let store: AccountStore

    var body: some View {
        let report = store.report
        VStack(alignment: .leading, spacing: 8) {
            KitSection(text: tr("While you worked", "Pendant que tu codais"), trailing: HomeTime.ago(report.since, now: store.now))
            if let line = report.highlight {
                let words = HomeEntryWords(line, store)
                HStack(spacing: 8) {
                    if let kind = words.hero { Face(kind: kind, size: 26).frame(width: 26, height: 26) } else {
                        Image(systemName: words.symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(words.color).frame(width: 26, height: 26)
                    }
                    Text(words.text).font(Kit.body).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
            }
            if report.isEmpty {
                Text(tr("Nothing yet: your tokens will move the team.", "Rien encore : tes tokens feront avancer l'équipe.")).font(Kit.small).foregroundStyle(.secondary)
            } else {
                HStack(spacing: 6) {
                    KitTile(label: tr("Battles", "Combats"), value: "\(report.fought)", symbol: "figure.fencing")
                    KitTile(label: tr("Stages", "Étapes"), value: signed(report.stages), symbol: "flag.fill", tone: report.stages > 0 ? Kit.better : nil)
                    KitTile(label: tr("Gold", "Or"), value: (report.gold >= 0 ? "+" : "-") + Numbers.short(abs(report.gold)), symbol: "circle.circle.fill",
                            tone: report.gold > 0 ? Kit.better : report.gold < 0 ? Kit.worse : nil)
                    KitTile(label: tr("Levels", "Niveaux"), value: signed(report.levels), symbol: "arrow.up", tone: report.levels > 0 ? Kit.better : nil)
                }
            }
        }
        .kitCard()
    }

    private func signed(_ n: Int) -> String { n > 0 ? "+\(n)" : "\(n)" }
}

/// A place as a row: its picture, its name, where it stands and what it is doing, and its figure.
struct PlaceRow: View {
    let scene: String
    let name: String
    let state: VenueState
    let line: String
    let value: String
    var unit: String?

    var body: some View {
        HStack(spacing: 12) {
            Scene(scene).frame(width: 64, height: 48).clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(Kit.strong).lineLimit(1)
                HStack(spacing: 4) {
                    Image(systemName: PlaceRow.symbol(state)).font(.system(size: 10, weight: .bold)).foregroundStyle(PlaceRow.tone(state))
                    Text(line).font(Kit.small).foregroundStyle(state == .held ? Kit.worse : Color.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 0) {
                if let unit { Text(unit.uppercased()).font(Kit.caps).foregroundStyle(.tertiary).lineLimit(1) }
                Text(value).font(Kit.figure(16)).lineLimit(1)
            }
            .fixedSize()
            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
        }
        .kitCard(padding: 9)
    }

    static func symbol(_ state: VenueState) -> String {
        switch state {
        case .climbing: "arrow.up.right"
        case .replaying: "arrow.triangle.2.circlepath"
        case .held: "exclamationmark.circle.fill"
        case .waiting: "hourglass"
        case .locked: "lock.fill"
        }
    }

    static func tone(_ state: VenueState) -> Color {
        switch state {
        case .climbing: Kit.better
        case .held: Kit.worse
        default: Color.secondary
        }
    }

    static func word(_ state: VenueState) -> String {
        switch state {
        case .climbing: tr("climbing", "avance")
        case .replaying: tr("replays", "rejoue")
        case .held: tr("held", "bloquée")
        case .waiting: tr("waiting", "attend")
        case .locked: tr("closed", "fermée")
        }
    }
}
