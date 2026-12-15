import HeroRules
import SwiftUI

// Pieces shared by the places and their pages, in the kit's look: the head card of a place (its painting inside, its state,
// where it stands), the team as a strip of hero cards, stages as small tiles, what a place gives as cells, the last battles
// there. Nothing is drawn over anything else; no text on a painting.

/// When keys come back. The pace is the rules' (`Play.refill`).
@MainActor
enum ModeKeys {
    static func every(_ kind: KeyKind) -> TimeInterval { kind.every }

    /// Time until the next key, nil when the keys are at their cap.
    static func wait(_ store: AccountStore, _ kind: KeyKind) -> TimeInterval? {
        guard Int(store.account.wallet[.key(kind)]) < kind.cap else { return nil }
        let last = store.account.keysAt[kind.rawValue] ?? store.now
        return max(60, last.addingTimeInterval(every(kind)).timeIntervalSince(store.now))
    }

    /// "one an hour", "one every 8 h".
    static func pace(_ kind: KeyKind) -> String {
        let hours = Int(every(kind) / 3600)
        return hours == 1 ? tr("one an hour", "une par heure") : tr("one every \(hours) h", "une toutes les \(hours) h")
    }

    /// Whether the programme lets the steward use these keys.
    static func isOn(_ kind: KeyKind, _ programme: Programme) -> Bool {
        switch kind {
        case .colossus: programme.colossus
        case .tower: programme.tower
        case .trial: programme.trials
        case .arena: programme.arena
        }
    }
}

/// The campaign stages each place waits for, as `Play.isOpen` says.
enum ModeGate {
    static let arena = Play.Gates.arena
    static let keeps = Play.Gates.keeps
    static let dungeons = Play.Gates.dungeons
    static let tower = Play.Gates.tower
    static let trials = Play.Gates.trials

    static func stages(_ dungeon: Dungeon) -> Int { dungeon.keep != nil ? keeps : dungeons }

    /// "Opens after 14 campaign stages won: 3 to go."
    @MainActor
    static func line(_ needed: Int, _ store: AccountStore) -> String {
        let left = max(0, needed - store.account.campaign.count)
        return tr("Opens after \(needed) campaign stages won: \(left) to go.", "S'ouvre après \(needed) étapes de campagne gagnées\u{00A0}: encore \(left).")
    }

    /// "After 14 stages", for a short place.
    @MainActor
    static func short(_ needed: Int) -> String { tr("After \(needed) stages", "Après \(needed) étapes") }

    /// "opens at 14 stages: 3 to go", for a place's line.
    @MainActor
    static func opens(_ needed: Int, _ store: AccountStore) -> String {
        let left = max(0, needed - store.account.campaign.count)
        return tr("opens at \(needed) stages: \(left) to go", "s'ouvre à \(needed) étapes\u{00A0}: encore \(left)")
    }
}

/// A painting and its hues: a place's, or another scene in a place's colors.
struct Painting: Hashable {
    let scene: String
    let light: Color
    let deep: Color

    init(_ place: Place) {
        scene = place.scene
        light = place.light
        deep = place.deep
    }

    init(scene: String, hues place: Place) {
        self.scene = scene
        light = place.light
        deep = place.deep
    }
}

/// The painting of each place, one each, the same on the places tab and on the place's own page. The campaign shows its
/// chapter's place: a place whose painting it is meanwhile shows another scene, so that no two rows look alike.
enum VenuePlace {
    /// A dungeon's own place, for its hues.
    static func place(_ dungeon: Dungeon) -> Place {
        switch dungeon {
        case .wyrm: .infernal
        case .golem: .catacombs
        case .knight: .forge
        case .spider: .silk
        case .labyrinth: .cellars
        case .tideKeep: .drowned
        case .emberKeep: .abyss
        case .groveKeep: .hoard
        case .voidKeep: .warrens
        }
    }

    private static func other(_ dungeon: Dungeon) -> String {
        switch dungeon {
        case .wyrm, .emberKeep: "origin/road"
        case .golem: "origin/free"
        case .knight: "dawn"
        case .spider, .groveKeep: "origin/wilds"
        case .labyrinth: "origin/sands"
        case .tideKeep, .voidKeep: "origin/winter"
        }
    }

    private static func painting(_ place: Place, other: String, _ account: Account) -> Painting {
        place == Place.of(chapter: account.frontier.number) ? Painting(scene: other, hues: place) : Painting(place)
    }

    static func of(_ dungeon: Dungeon, _ account: Account) -> Painting { painting(place(dungeon), other: other(dungeon), account) }
    static func colossus(_ account: Account) -> Painting { painting(.frozen, other: "origin/winter", account) }
    /// The spire: a tower in the sky, a scene no chapter uses.
    static let tower = Painting(scene: "origin/moonless", hues: .vaults)
    /// The arena: a palace of its own, never a faction's court.
    static func arena(_ account: Account) -> Painting { Painting(scene: "origin/crown", hues: .court) }
}

/// A place's state and lines, in few words: they fit on one line of a place's row.
@MainActor
enum PlaceWords {
    /// Why a wall holds, in two or three words.
    static func cause(_ cause: Cause?) -> String {
        switch cause {
        case .outlasted: tr("the team falls", "l'équipe tombe")
        case .timedOut: tr("time runs out", "le temps manque")
        case .outhealed: tr("the foes heal", "ils se soignent")
        case .outpaced: tr("foes too fast", "ennemis trop rapides")
        case .resisted: tr("debuffs resisted", "malus résistés")
        case .seats: tr("too few heroes", "trop peu de héros")
        case .warded: tr("a guard to break", "une garde à briser")
        case nil: tr("foes too strong", "ennemis trop forts")
        }
    }

    /// "held for 3 h · the team falls".
    static func held(_ wall: Wall, now: Date) -> String {
        tr("held \(span(wall.since, now: now)) · \(cause(wall.causes.first))", "bloquée \(span(wall.since, now: now)) · \(cause(wall.causes.first))")
    }

    /// "for 3 h · the team falls": the same, under the word "held".
    static func since(_ wall: Wall, now: Date) -> String {
        "\(span(wall.since, now: now)) · \(cause(wall.causes.first))"
    }

    /// "for 1 d 3 h": every span the same way.
    static func span(_ date: Date, now: Date) -> String {
        let seconds = now.timeIntervalSince(date)
        return seconds < 3600 ? tr("for less than an hour", "depuis moins d'une heure") : tr("for \(Numbers.duration(seconds))", "depuis \(Numbers.duration(seconds))")
    }

    /// Walls held, in a few words: their cause when they share one, else how many.
    static func walls(_ walls: [Wall], held: (String, String)) -> String {
        let causes = Set(walls.map { cause($0.causes.first) })
        let count = tr("\(walls.count) \(held.0)", "\(walls.count) \(held.1)")
        return causes.count == 1 ? "\(count) · \(causes.first ?? "")" : count
    }

    /// "next key in 3 h", or the keys stopped in the programme.
    static func keys(_ store: AccountStore, _ kind: KeyKind) -> String {
        if !ModeKeys.isOn(kind, store.account.programme) { return tr("stopped in the programme", "arrêté dans le programme") }
        guard let wait = ModeKeys.wait(store, kind) else { return tr("keys full", "clés au complet") }
        return kind == .arena ? tr("next ticket in \(Numbers.duration(wait))", "prochain ticket dans \(Numbers.duration(wait))")
                              : tr("next key in \(Numbers.duration(wait))", "prochaine clé dans \(Numbers.duration(wait))")
    }

    /// A venue given no energy: by the week's goal, or by the player's own shares.
    static func noEnergy(_ store: AccountStore) -> String {
        store.account.programme.week == .custom ? tr("no energy given", "aucune énergie donnée") : tr("not in this week's goal", "hors de l'objectif de la semaine")
    }

    /// "2 h ago".
    static func ago(_ date: Date?, now: Date) -> String? { date.map { HomeTime.ago($0, now: now) } }

    /// The places as proper nouns, at the head of a sentence or alone.
    static var colossus: String { tr("The Colossus", "Le Colosse") }
    static var spire: String { tr("The Spire", "La Flèche") }
    static var arena: String { tr("The Arena", "L'Arène") }

    /// A difficulty inside a sentence: "hard", "difficile".
    /// An act inside a sentence: "Act II", "acte II" (its numeral stays in capitals).
    static func lower(_ d: Difficulty) -> String { tr(d.name.en, d.name.fr.prefix(1).lowercased() + d.name.fr.dropFirst()) }
    static func lower(_ l: Colossus.Level) -> String { tr(l.name.en.lowercased(), l.name.fr.lowercased()) }

    /// Spaces that never break: "21 : un héros légendaire" stays on one line.
    static func glued(_ text: String) -> String { text.replacingOccurrences(of: " ", with: "\u{00A0}") }

    /// The states, most pressing first: a group of places (the keeps, the trials) shows its most pressing one.
    static func rank(_ state: VenueState) -> Int {
        switch state {
        case .held: 0
        case .climbing: 1
        case .replaying: 2
        case .waiting: 3
        case .locked: 4
        }
    }
}

/// A state as a word, with its symbol: never a color alone. A page may say something else than a venue's state ("won").
struct StateLabel: View {
    let state: VenueState
    var mark: StateMark?

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: mark?.symbol ?? PlaceRow.symbol(state)).font(.system(size: 10, weight: .bold))
            Text((mark?.word ?? PlaceRow.word(state)).uppercased()).font(Kit.caps).kerning(0.6).lineLimit(1).fixedSize()
        }
        .foregroundStyle(mark?.tone ?? PlaceRow.tone(state))
    }
}

/// A word and its symbol in place of a venue's state: a chapter won, a level shut.
struct StateMark {
    let symbol: String
    let word: String
    var tone: Color = .secondary

    @MainActor static var won: StateMark { StateMark(symbol: "checkmark.circle.fill", word: tr("won", "gagné"), tone: Kit.better) }
    @MainActor static var shut: StateMark { StateMark(symbol: "lock.fill", word: tr("closed", "fermé")) }
}

/// Keys of a kind, in the corner of a page: how many, out of how many kept at most.
struct KeyCount: View {
    let store: AccountStore
    let kind: KeyKind

    var body: some View {
        let have = Int(store.account.wallet[.key(kind)])
        HStack(spacing: 4) {
            ItemIcon(item: .key(kind), size: 13)
            Text("\(have)/\(kind.cap)").font(Kit.figure(12.5)).foregroundStyle(.primary)
        }
        .padding(.horizontal, 9).frame(height: 24)
        .background(Capsule().fill(Kit.card))
        .overlay(Capsule().strokeBorder(Kit.hairline))
        .fixedSize()
        .help(kind.name.text + (ModeKeys.wait(store, kind).map { tr(", the next in \(Numbers.duration($0))", ", la prochaine dans \(Numbers.duration($0))") } ?? ""))
        .accessibilityElement(children: .combine)
    }
}

// MARK: The head of a place

/// The one tinted card of a place's page: its painting inside the card with whoever waits there, then its state, a line and
/// where it stands; a bar of how far; the steward's line. Text is never on the painting.
struct VenueHead<Footer: View>: View {
    let place: Painting
    /// Who waits there, standing in the painting: a roster id.
    var boss: String?
    let state: VenueState
    var mark: StateMark?
    let line: String
    let value: String
    let unit: String
    /// How far, and what the bar counts.
    var progress: (share: Double, caption: String)?
    @ViewBuilder var footer: Footer
    @Environment(\.frozen) private var frozen

    static var paintingHeight: CGFloat { 118 }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            painting
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    StateLabel(state: state, mark: mark)
                    Text(line).font(Kit.small).foregroundStyle(state == .held ? Kit.worse : Color.secondary)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(unit.uppercased()).font(Kit.caps).kerning(0.6).foregroundStyle(.secondary).lineLimit(1)
                    Text(value).font(Kit.figure(24)).lineLimit(1)
                }
                .fixedSize()
            }
            if let progress {
                VStack(alignment: .leading, spacing: 5) {
                    KitBar(share: progress.share)
                    Text(progress.caption).font(Kit.small).foregroundStyle(.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
            }
            footer
        }
        .kitTinted(place.light)
    }

    private var painting: some View {
        let height = Self.paintingHeight
        return ZStack(alignment: .bottomTrailing) {
            place.deep
            Scene(place.scene)
            if let boss, let unit = Art.unit("u/\(boss)") {
                let drawn = unit.bounds.size
                let scale = max(1, min(2.6, (height - 18) / max(1, drawn.height), 150 / max(1, drawn.width)))
                // Its own frame, the painting's height, feet at the bottom: a tall picture overflows upward and is clipped.
                ZStack(alignment: .bottom) {
                    GroundShadow(width: min(150, max(70, drawn.width * scale * 0.8)))
                    Performer(name: "u/\(boss)", scale: scale, frozen: frozen)
                }
                .frame(width: 190, height: height - 4, alignment: .bottom)
                .padding(.trailing, 6)
            }
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityHidden(true)
    }
}

extension VenueHead where Footer == EmptyView {
    init(place: Painting, boss: String? = nil, state: VenueState, mark: StateMark? = nil, line: String, value: String, unit: String, progress: (share: Double, caption: String)? = nil) {
        self.init(place: place, boss: boss, state: state, mark: mark, line: line, value: value, unit: unit, progress: progress) { EmptyView() }
    }
}

/// What the steward does in a place, since the game fights by itself: its share of the energy, or whether it uses the keys;
/// the way to the programme.
struct ModeSteward: View {
    let store: AccountStore
    let venue: Venue
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let account = store.account, play = store.play()
        let line: (symbol: String, text: String, isOn: Bool) = {
            if !play.isOpen(venue) { return ("lock.fill", tr("Not open yet", "Pas encore ouvert"), false) }
            if account.team(venue).isEmpty { return ("person.crop.circle.badge.plus", tr("No team yet", "Pas encore d'équipe"), false) }
            if let key = venue.key {
                let used = key == .arena ? tr("Every ticket is used, one an hour", "Chaque ticket est utilisé, un par heure")
                                         : tr("Every key is used, \(ModeKeys.pace(key))", "Chaque clé est prise, \(ModeKeys.pace(key))")
                return ModeKeys.isOn(key, account.programme)
                    ? (key == .arena ? "ticket.fill" : "key.fill", used, true)
                    : ("pause.circle.fill", tr("Stopped in the programme", "Arrêté dans le programme"), false)
            }
            let share = ProgrammeText.share(play, venue.team)
            return share > 0 ? ("bolt.fill", tr("\(Numbers.percent(share * 100)) of your energy goes here", "\(Numbers.percent(share * 100)) de ton énergie va ici"), true)
                             : ("pause.circle.fill", tr("No energy goes here this week", "Aucune énergie ici cette semaine"), false)
        }()
        Button { navigator.open(.programme) } label: {
            HStack(spacing: 8) {
                Image(systemName: line.symbol).font(.system(size: 11, weight: .bold)).foregroundStyle(line.isOn ? Kit.action : Color.secondary).frame(width: 16)
                Text(line.text).font(Kit.small).foregroundStyle(line.isOn ? Color.primary : Color.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
            }
            .padding(.top, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(tr("The game fights by itself as your tokens come: the programme says where.", "Le jeu combat tout seul au fil de tes tokens\u{00A0}: le programme dit où."))
    }
}

/// A held venue: its wall, with the team the steward found, in a card.
struct ModeWall: View {
    let store: AccountStore
    let key: String

    var body: some View {
        if let wall = store.account.walls[key], wall.isHeld {
            VStack(alignment: .leading, spacing: 8) {
                KitSection(text: tr("The wall", "Le mur"))
                WallRow(store: store, wall: wall)
            }
            .kitCard()
        }
    }
}

/// A place not open yet: when it opens, how far it is, the way to the campaign.
struct ModeLocked: View {
    let store: AccountStore
    let needed: Int
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let won = min(needed, store.account.campaign.count)
        VStack(alignment: .leading, spacing: 8) {
            KitRow(title: tr("Opens after \(needed) campaign stages", "S'ouvre après \(needed) étapes de campagne"),
                   detail: tr("\(won) won, \(needed - won) to go: the steward gets there on its own", "\(won) gagnées, encore \(needed - won)\u{00A0}: l'intendant y arrive seul")) {
                KitIcon(symbol: "lock.fill", color: Color.secondary)
            } trail: {
                Button(tr("Campaign", "Campagne")) { navigator.open(.campaign) }.buttonStyle(.kitQuiet)
            }
            KitBar(share: Double(won) / Double(max(1, needed)))
        }
        .kitCard()
        .help(ModeGate.line(needed, store))
    }
}

// MARK: The team

/// The team saved for a place, as a strip of hero cards and its power; the whole card opens its page.
struct ModeTeam: View {
    let store: AccountStore
    /// The team's key: "campaign", "dungeon.wyrm", "trial.sunguard"...
    let key: String
    let seats: Int
    /// Where its strength is weighed (the leader's gift depends on it).
    let venue: Venue
    /// Who may go there, when not everyone may.
    var note: String?
    @Environment(Navigator.self) private var navigator

    static let width: CGFloat = 64

    init(store: AccountStore, venue: Venue, note: String? = nil) {
        self.init(store: store, key: venue.team, seats: venue.seats, weighedAt: venue, note: note)
    }

    init(store: AccountStore, key: String, seats: Int, weighedAt venue: Venue, note: String? = nil) {
        self.store = store
        self.key = key
        self.seats = seats
        self.venue = venue
        self.note = note
    }

    var body: some View {
        let team = (store.account.teams[key] ?? []).compactMap { store.hero($0) }.prefix(seats).map { $0 }
        let power = team.reduce(0) { $0 + store.sheet($1, venue: venue).power }
        Button { navigator.open(.team(key)) } label: {
            VStack(alignment: .leading, spacing: 9) {
                KitSection(text: tr("Team", "Équipe"), trailing: team.isEmpty ? nil : tr("power \(Numbers.short(power))", "puissance \(Numbers.short(power))"))
                HStack(spacing: 8) {
                    ForEach(0..<seats, id: \.self) { k in
                        if k < team.count { HeroCard(hero: team[k], width: ModeTeam.width, showsName: false) } else { empty }
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary)
                }
                if let note { Text(note).font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }
            .kitCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(tr("The steward picks the strongest; open the team to pin a hero", "L'intendant prend les plus forts\u{00A0}; ouvre l'équipe pour y fixer un héros"))
    }

    /// A free seat, as large as a card.
    private var empty: some View {
        let height = (ModeTeam.width * 0.92).rounded() + HeroCard.band, shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return Image(systemName: "plus").font(.system(size: 14, weight: .semibold)).foregroundStyle(.tertiary)
            .frame(width: ModeTeam.width, height: height)
            .background(shape.fill(Kit.card))
            .overlay(shape.strokeBorder(Color.white.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
            .help(tr("A free seat", "Une place libre"))
    }
}

// MARK: Stages

/// A stage's number in a small tile: won with a blue check, the next one lit, a held one in orange with its sign, the others
/// locked. A prize waiting there shows its symbol before the number.
struct ModeStageTile: View {
    enum Standing { case won, next, held, ahead }
    let number: String
    let state: Standing
    var isSelected = false
    /// A prize waits there: a symbol.
    var prize: String?
    var height: CGFloat = 32

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        HStack(spacing: 3) {
            if let prize { Image(systemName: prize).font(.system(size: 8.5, weight: .bold)).foregroundStyle(state == .next ? Color.white.opacity(0.85) : Kit.gold) }
            Text(number).font(Kit.figure(13)).foregroundStyle(state == .next ? Color.white : state == .ahead ? Color.secondary : Color.primary)
            switch state {
            case .won: Image(systemName: "checkmark").font(.system(size: 8, weight: .heavy)).foregroundStyle(Kit.better)
            case .held: Image(systemName: "exclamationmark").font(.system(size: 9, weight: .heavy)).foregroundStyle(Kit.worse)
            case .ahead: Image(systemName: "lock.fill").font(.system(size: 7.5)).foregroundStyle(.tertiary)
            case .next: EmptyView()
            }
        }
        .lineLimit(1).fixedSize()
        .frame(maxWidth: .infinity).frame(height: height)
        .background(shape.fill(fill))
        .overlay(shape.strokeBorder(isSelected ? Color.white.opacity(0.8) : state == .held ? Kit.worse.opacity(0.8) : Kit.hairline, lineWidth: isSelected ? 1.5 : 1))
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(number), " + word)
    }

    init(number: Int, state: Standing, isSelected: Bool = false, prize: String? = nil, height: CGFloat = 32) {
        self.init(label: "\(number)", state: state, isSelected: isSelected, prize: prize, height: height)
    }

    init(label: String, state: Standing, isSelected: Bool = false, prize: String? = nil, height: CGFloat = 32) {
        number = label
        self.state = state
        self.isSelected = isSelected
        self.prize = prize
        self.height = height
    }

    private var fill: Color {
        switch state {
        case .won: Kit.action.opacity(0.16)
        case .next: Kit.action
        case .held: Kit.worse.opacity(0.16)
        case .ahead: Kit.card
        }
    }

    private var word: String {
        switch state {
        case .won: tr("won", "gagnée")
        case .next: tr("next", "suivante")
        case .held: tr("held", "bloquée")
        case .ahead: tr("locked", "verrouillée")
        }
    }
}

/// Stages in a grid, a title and how many are won; under them, a line saying how the locked ones open and what the
/// symbols mean.
struct ModeStages<Tile: View>: View {
    let title: String
    let count: String
    let columns: Int
    let numbers: [Int]
    let legend: String
    @ViewBuilder let tile: (Int) -> Tile

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            KitSection(text: title, trailing: count)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columns), spacing: 6) {
                ForEach(numbers, id: \.self) { tile($0) }
            }
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Image(systemName: "lock.fill").font(.system(size: 8.5)).foregroundStyle(.tertiary)
                Text(legend).font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .kitCard()
    }
}

// MARK: What a place gives

/// A thing to win in a square cell, its word or amount under it.
struct ModeCell<Icon: View>: View {
    let label: String
    var tip: String?
    /// The cell's width: the same for every cell of a row.
    var width: CGFloat = 58
    /// The cell's wash: a rarity's color, shown with its pips elsewhere or its name in the tip.
    var tint: Color?
    var isTaken = false
    @ViewBuilder let icon: Icon

    /// Every cell the same: its tile fills its width, its word under it never widens it.
    static var width: CGFloat { 58 }
    static var size: CGFloat { 46 }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        VStack(spacing: 4) {
            ZStack { icon }
                .frame(width: width, height: ModeCell.size)
                .background(shape.fill(tint.map { $0.opacity(0.18) } ?? Kit.raised))
                .clipShape(shape)
                .overlay(shape.strokeBorder(tint.map { $0.opacity(0.45) } ?? Kit.hairline))
                .opacity(isTaken ? 0.45 : 1)
            HStack(spacing: 2) {
                if isTaken { Image(systemName: "checkmark").font(.system(size: 8, weight: .heavy)).foregroundStyle(Kit.better) }
                Text(label).font(.system(size: 11, weight: .medium, design: .rounded)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).fixedSize()
            }
            .frame(width: width)
        }
        .frame(width: width)
        .help(tip ?? label)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(tip ?? label)
    }
}

/// A row of cells under a title, from the card's left edge: what a place gives.
struct ModeDrops<Content: View>: View {
    let title: String
    var trailing: String?
    var topic: Topic?
    /// A line under the cells, when their words are not enough.
    var caption: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 4) {
                KitSection(text: title, trailing: trailing)
                if let topic { InfoButton(topic) }
            }
            HStack(alignment: .top, spacing: 6) { content }
            if let caption { Text(caption).font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
        .kitCard()
    }
}

/// A line of cells with what it is, on the left: "Each win", "First win".
struct ModeDropLine<Content: View>: View {
    let label: String
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Text(label).font(Kit.small).foregroundStyle(.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                .frame(width: 84, height: ModeCell<EmptyView>.size, alignment: .leading)
            content
            Spacer(minLength: 0)
        }
    }
}

/// What a loot holds, each thing in its cell with its amount; cells wrap, nothing is hidden.
struct ModeRewards: View {
    let loot: Loot
    /// Amounts with a sign: "+20".
    var signed = false
    /// The things named under the cells, when their icons are not enough.
    var names = false

    var body: some View {
        let items = loot.items.compactMap { id, amount in Item(id: id).map { ($0, amount) } }.sorted { $0.0.id < $1.0.id }
        VStack(alignment: .leading, spacing: 8) {
            grid(items)
            if names {
                Text(items.map { PlaceWords.glued("\($0.0.name.text) ×\(Numbers.short($0.1))") }.joined(separator: " · "))
                    .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func grid(_ items: [(Item, Double)]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(ModeCell<EmptyView>.width), spacing: 6, alignment: .top), count: 6), alignment: .leading, spacing: 8) {
            if loot.xp > 0 {
                ModeCell(label: amount(loot.xp), tip: tr("Experience for each hero", "Expérience pour chaque héros")) {
                    Text("XP").font(Kit.figure(14)).foregroundStyle(Kit.better)
                }
            }
            ForEach(items, id: \.0.id) { item, amount in
                if case .fragment(let kind) = item, let data = Roster.byID[kind] {
                    ModeCell(label: self.amount(amount), tip: item.name.text, tint: Kit.rarity(data.rarity)) { Face(kind: kind, size: 36) }
                } else {
                    ModeCell(label: self.amount(amount), tip: item.name.text) { ItemIcon(item: item, size: 22) }
                }
            }
            ForEach(loot.pieces) { piece in
                ModeCell(label: "\(piece.stars)★", tip: piece.rarity.name.text, tint: Kit.rarity(piece.rarity)) {
                    Image(systemName: piece.slot.symbol).font(.system(size: 18, weight: .semibold)).foregroundStyle(.white.opacity(0.9))
                }
            }
            ForEach(loot.heroes, id: \.self) { kind in
                if let data = Roster.byID[kind] {
                    ModeCell(label: tr("hero", "héros"), tip: "\(data.name.text), \(data.rarity.name.text)", tint: Kit.rarity(data.rarity)) { Face(kind: kind, size: 36) }
                }
            }
        }
    }

    private func amount(_ value: Double) -> String { (signed ? "+" : "×") + Numbers.short(value) }
}

// MARK: The last battles

/// The last battles fought there, to watch again; when there is none, what brings one.
struct ModeBattles: View {
    let store: AccountStore
    /// The battles' keys: "campaign", "dungeon.wyrm", "keep", "trial.sunguard"... A prefix ends with a dot.
    let keys: [String]
    var limit = 3
    /// Keeps a battle or not, beyond its key (a chapter keeps its own).
    var keeps: (HomeBattle) -> Bool = { _ in true }

    var body: some View {
        let battles = Array(HomeBattle.latest(store).filter { battle in keys.contains { $0.hasSuffix(".") ? battle.key.hasPrefix($0) : battle.key == $0 } && keeps(battle) }.prefix(limit))
        VStack(alignment: .leading, spacing: 6) {
            KitSection(text: tr("Last battles here", "Derniers combats ici"))
            if battles.isEmpty {
                Text(tr("None lately: the steward comes as your tokens do.", "Aucun ces derniers temps\u{00A0}: l'intendant vient au fil de tes tokens."))
                    .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(battles) { battle in
                    HomeBattleRow(battle: battle, store: store).padding(.horizontal, -10)
                }
            }
        }
        .kitCard()
    }
}

/// A choice among a few, some shut with a lock; a line under it says when the first shut one opens.
struct ModeTabs<Value: Hashable>: View {
    let options: [(value: Value, label: String, isOpen: Bool)]
    @Binding var selection: Value
    var tip: (Value) -> String = { _ in "" }

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options, id: \.value) { option in
                let isOn = selection == option.value
                Button { withAnimation(.easeOut(duration: 0.16)) { selection = option.value } } label: {
                    HStack(spacing: 3) {
                        if !option.isOpen { Image(systemName: "lock.fill").font(.system(size: 8.5)) }
                        Text(option.label).font(.system(size: 12, weight: .semibold)).lineLimit(1).fixedSize()
                    }
                    .foregroundStyle(isOn ? Color.white : option.isOpen ? Color.secondary : Color.secondary.opacity(0.6))
                    .frame(maxWidth: .infinity).frame(height: 26)
                    .background { if isOn { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Kit.action) } }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!option.isOpen)
                .help(tip(option.value))
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Kit.card))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Kit.hairline))
    }
}

/// Stars won out of three: filled ones and hollow ones, read by their shape.
struct ModeStars: View {
    let won: Int
    var size: CGFloat = 9

    var body: some View {
        HStack(spacing: 1) {
            ForEach(0..<3, id: \.self) { k in Image(systemName: k < won ? "star.fill" : "star").font(.system(size: size, weight: .bold)).foregroundStyle(k < won ? Kit.gold : Color.secondary.opacity(0.6)) }
        }
        .fixedSize()
        .accessibilityElement()
        .accessibilityLabel(tr("\(won) stars of 3", "\(won) étoiles sur 3"))
    }
}

/// A switch in the kit's colors: blue and to the right when on, whatever the window's state.
struct KitSwitch: View {
    @Binding var isOn: Bool
    var label: String

    var body: some View {
        Button { withAnimation(.easeOut(duration: 0.15)) { isOn.toggle() } } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule().fill(isOn ? Kit.action : Color.white.opacity(0.16))
                Circle().fill(Color.white).frame(width: 16, height: 16).shadow(color: .black.opacity(0.25), radius: 1, y: 0.5).padding(2)
            }
            .frame(width: 36, height: 20)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? tr("On", "Activé") : tr("Off", "Désactivé"))
        .accessibilityAddTraits(.isToggle)
    }
}
