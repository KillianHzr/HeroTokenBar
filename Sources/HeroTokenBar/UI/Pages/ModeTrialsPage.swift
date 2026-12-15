import HeroRules
import SwiftUI

/// The faction trials: how many factions have started, the walls that hold, every faction as a row (how far, how many
/// heroes), the prizes on the way, the last battles.
struct TrialsPage: View {
    let store: AccountStore
    @Environment(Navigator.self) private var navigator

    private var account: Account { store.account }
    private var isOpen: Bool { account.campaign.count >= ModeGate.trials }

    var body: some View {
        PageFrame(title: Topic.trials.title,
                  purpose: tr("One trial for each faction, twenty-one stages, only its own heroes may enter: three at least. The steward takes each ready faction one stage further.",
                              "Une épreuve par faction, vingt et une étapes, seuls ses propres héros peuvent entrer\u{00A0}: trois au moins. L'intendant mène chaque faction prête une étape plus loin."),
                  topic: .trials, trailing: AnyView(KeyCount(store: store, kind: .trial))) {
            head
            if isOpen {
                walls
                factions
                TrialPrizes(reached: nil)
                ModeBattles(store: store, keys: ["trial."])
            } else {
                ModeLocked(store: store, needed: ModeGate.trials)
                TrialPrizes(reached: nil)
            }
        }
    }

    private var head: some View {
        let line = PlaceLine.trials(store, store.play())
        let won = Faction.all.reduce(0) { $0 + (account.trials[$1.id] ?? 0) }, all = Faction.all.count * Trial.stages
        let lead = Faction.all.max { (account.trials[$0.id] ?? 0) < (account.trials[$1.id] ?? 0) } ?? Faction.all[0]
        return VenueHead(place: line.place, state: line.state, line: line.headLine, value: line.value, unit: line.unit,
                         progress: (Double(won) / Double(all), tr("\(won) of \(all) stages won, all factions together", "\(won) étapes gagnées sur \(all), toutes factions comprises"))) {
            if isOpen { ModeSteward(store: store, venue: .trial(lead.id, stage: min(Trial.stages, (account.trials[lead.id] ?? 0) + 1))) }
        }
    }

    /// The trials that hold, the oldest first, each with the team the steward found.
    @ViewBuilder private var walls: some View {
        let held = account.walls.values.filter { $0.key.hasPrefix("trial.") && $0.isHeld }.sorted { ($0.since, $0.key) < ($1.since, $1.key) }
        if !held.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                KitSection(text: tr("Walls", "Murs"), trailing: "\(held.count)")
                ForEach(Array(held.prefix(3).enumerated()), id: \.element.key) { k, wall in
                    if k > 0 { Divider().opacity(0.4) }
                    WallRow(store: store, wall: wall)
                }
                if held.count > 3 {
                    Text(tr("\(held.count - 3) more below, in their factions", "\(held.count - 3) de plus ci-dessous, dans leurs factions")).font(Kit.small).foregroundStyle(.secondary)
                }
            }
            .kitCard()
        }
    }

    /// Factions with heroes enough first, the furthest first.
    private var ordered: [Faction] {
        Faction.all.sorted { a, b in
            let ra = owned(a.id) >= 3, rb = owned(b.id) >= 3
            if ra != rb { return ra }
            let sa = account.trials[a.id] ?? 0, sb = account.trials[b.id] ?? 0
            return sa != sb ? sa > sb : (owned(a.id), b.id) > (owned(b.id), a.id)
        }
    }

    private func owned(_ faction: String) -> Int { account.heroes.filter { $0.data.faction == faction }.count }

    private var factions: some View {
        VStack(alignment: .leading, spacing: 8) {
            KitSection(text: tr("Factions", "Factions"), trailing: tr("stages won", "étapes gagnées"))
            ForEach(Array(ordered.enumerated()), id: \.element.id) { k, faction in
                if k > 0 { Divider().opacity(0.4) }
                row(faction)
            }
        }
        .kitCard()
    }

    private func row(_ faction: Faction) -> some View {
        let reached = account.trials[faction.id] ?? 0, heroes = owned(faction.id), ready = heroes >= 3
        let wall = account.walls["trial.\(faction.id)"], held = wall?.isHeld == true
        let detail = !ready ? tr("\(heroes) of 3 heroes: \(3 - heroes) more needed", "\(heroes) héros sur 3\u{00A0}: il en manque \(3 - heroes)")
            : held ? (wall.map { PlaceWords.held($0, now: store.now) } ?? "")
            : reached >= Trial.stages ? tr("every stage won", "toutes les étapes gagnées")
            : tr("\(heroes) heroes · stage \(reached + 1) next", "\(heroes) héros · étape \(reached + 1) à venir")
        return Button { navigator.open(.trial(faction.id)) } label: {
            HStack(spacing: 10) {
                KitIcon(symbol: faction.symbol, color: faction.color, size: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text(faction.name.text).font(Kit.strong).lineLimit(1)
                    HStack(spacing: 4) {
                        if held || !ready { Image(systemName: held ? "exclamationmark.circle.fill" : "person.fill.questionmark").font(.system(size: 9.5, weight: .bold)) }
                        Text(detail).lineLimit(1)
                    }
                    .font(Kit.small).foregroundStyle(held || !ready ? Kit.worse : Color.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(reached)/\(Trial.stages)").font(Kit.figure(15)).foregroundStyle(ready ? Color.primary : Color.secondary).fixedSize()
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(faction.name.text)
    }
}

/// The prizes of the seventh, fourteenth and twenty-first stages.
@MainActor
enum TrialPrize {
    static func symbol(_ stage: Int) -> String {
        switch stage {
        case 7: "person.fill"
        case 14: "book.closed.fill"
        default: "crown.fill"
        }
    }

    static func text(_ stage: Int) -> String {
        switch stage {
        case 7: tr("An epic hero", "Un héros épique")
        case 14: tr("A legendary book and a sacred shard", "Un grimoire légendaire et un éclat sacré")
        default: tr("A legendary hero", "Un héros légendaire")
        }
    }

    static func rarity(_ stage: Int) -> Rarity { stage == 7 ? .epic : .legendary }
}

/// The prizes on a trial's way, taken ones checked when a faction is shown; the trinkets every win may give.
struct TrialPrizes: View {
    /// How far the faction is; nil for all the trials.
    let reached: Int?

    var body: some View {
        ModeDrops(title: tr("Prizes", "Prix"), trailing: reached == nil ? tr("for each faction", "pour chaque faction") : nil,
                  caption: [7, 14, 21].map { PlaceWords.glued("\($0)" + tr(": ", " : ") + TrialPrize.text($0).lowercased()) }.joined(separator: " · ")) {
            ForEach([7, 14, 21], id: \.self) { stage in
                ModeCell(label: tr("stage \(stage)", "étape \(stage)"), tip: TrialPrize.text(stage), tint: Kit.rarity(TrialPrize.rarity(stage)), isTaken: (reached ?? 0) >= stage) {
                    Image(systemName: TrialPrize.symbol(stage)).font(.system(size: 18, weight: .semibold)).foregroundStyle(.white.opacity(0.9))
                }
            }
            ModeCell(label: tr("trinkets", "bijoux"), tip: tr("Every win may give a trinket of the faction", "Chaque victoire peut donner un bijou de la faction")) {
                Image(systemName: Slot.ring.symbol).font(.system(size: 18, weight: .semibold)).foregroundStyle(Kit.rarity(.epic))
            }
        }
    }
}

/// One faction's trial: where it stands, its wall, its heroes if too few, its team, its twenty-one stages, its prizes, the
/// last battles.
struct TrialPage: View {
    let store: AccountStore
    let faction: String
    @Environment(Navigator.self) private var navigator

    private var account: Account { store.account }
    private var data: Faction? { Faction.byID[faction] }
    private var reached: Int { account.trials[faction] ?? 0 }
    private var next: Int { min(Trial.stages, reached + 1) }
    private var heroes: [Hero] { account.heroes.filter { $0.data.faction == faction } }
    private var isOpen: Bool { account.campaign.count >= ModeGate.trials }
    private var key: String { "trial.\(faction)" }

    var body: some View {
        PageFrame(title: data?.name.text ?? faction,
                  purpose: (data.map { $0.motto.text + ". " } ?? "") + tr("Only its heroes may enter; a stage lost keeps its key.", "Seuls ses héros peuvent entrer\u{00A0}; une étape perdue garde sa clé."),
                  topic: .trials, trailing: AnyView(KeyCount(store: store, kind: .trial))) {
            head
            if !isOpen {
                ModeLocked(store: store, needed: ModeGate.trials)
            } else {
                ModeWall(store: store, key: key)
                if heroes.count < 3 { short }
                ModeTeam(store: store, venue: .trial(faction, stage: next), note: tr("Only heroes of this faction may enter.", "Seuls les héros de cette faction peuvent entrer."))
                stages
                TrialPrizes(reached: reached)
                ModeBattles(store: store, keys: [key])
            }
        }
    }

    private var head: some View {
        var state = store.state(key, venue: .trial(faction, stage: next))
        if state != .locked, state != .held, !account.programme.trials { state = .waiting }
        let level = Foes.standing(Trial.tier(next)).level
        let line: String = switch state {
        case .held: account.walls[key].map { PlaceWords.since($0, now: store.now) } ?? ""
        case .climbing: PlaceWords.ago(account.climbed[key], now: store.now).map { tr("stage \(reached) won \($0)", "étape \(reached) gagnée \($0)") } ?? tr("on the move", "en route")
        case .waiting: PlaceWords.keys(store, .trial)
        case .locked: ModeGate.opens(ModeGate.trials, store)
        case .replaying: heroes.count < 3 ? tr("waits for 3 heroes of the faction", "attend 3 héros de la faction") : reached >= Trial.stages ? tr("every stage won", "toutes les étapes gagnées") : tr("stage \(next) next, foes level \(level)", "étape \(next) à venir, ennemis niveau \(level)")
        }
        return VenueHead(place: Painting(Place.of(faction: faction)), state: state, line: line, value: "\(next)", unit: tr("stage", "étape"),
                         progress: (Double(reached) / Double(Trial.stages), tr("\(reached) of \(Trial.stages) won · \(heroes.count) heroes of the faction", "\(reached) gagnées sur \(Trial.stages) · \(heroes.count) héros de la faction"))) {
            if isOpen { ModeSteward(store: store, venue: .trial(faction, stage: next)) }
        }
    }

    /// Not enough heroes of the faction: how many, and the way to more.
    private var short: some View {
        KitRow(title: tr("\(heroes.count) of 3 heroes of the faction", "\(heroes.count) héros de la faction sur 3"),
               detail: tr("Three at least may enter: summons and tournaments bring more.", "Il en faut trois au moins\u{00A0}: les invocations et les tournois en amènent.")) {
            KitIcon(symbol: "person.fill.questionmark", color: Kit.worse)
        } trail: {
            Button(tr("Summon", "Invoquer")) { navigator.go(.summon) }.buttonStyle(.kitQuiet)
        }
        .kitCard()
    }

    private var stages: some View {
        let held = account.walls[key]?.isHeld == true
        return ModeStages(title: tr("Stages", "Étapes"), count: tr("\(reached) of \(Trial.stages) won", "\(reached) gagnées sur \(Trial.stages)"), columns: 7, numbers: Array(1...Trial.stages),
                          legend: tr("Each opens when the one before is won. Prizes at 7, 14 and 21.", "Chacune s'ouvre quand la précédente est gagnée. Des prix à 7, 14 et 21.")) { n in
            ModeStageTile(number: n, state: n <= reached ? .won : n == reached + 1 ? (held ? .held : .next) : .ahead, prize: n % 7 == 0 ? TrialPrize.symbol(n) : nil)
                .help(n % 7 == 0 ? TrialPrize.text(n) : tr("Stage \(n), foes level \(Foes.standing(Trial.tier(n)).level)", "Étape \(n), ennemis niveau \(Foes.standing(Trial.tier(n)).level)"))
        }
    }
}
