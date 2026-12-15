import HeroRules
import SwiftUI

/// The places tab: the week's goal on top (where the energy goes), then every place as a row with its painting, its state
/// and where it stands; the held ones first. A row opens the place. Nothing to fight: the steward goes on its own.
struct BattlesPage: View {
    let store: AccountStore
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let lines = PlaceLine.all(store)
        PageFrame(title: Tab.places.name, hasBack: false,
                  purpose: tr("Where your heroes fight. The steward spends your energy and keys there as the week's goal says; open a place to see its team, its stages and its last battles.",
                              "Là où tes héros combattent. L'intendant y dépense ton énergie et tes clés selon l'objectif de la semaine\u{00A0}; ouvre un lieu pour voir son équipe, ses étapes et ses derniers combats.")) {
            WeekCard(store: store)
            ForEach(lines) { line in
                Button { navigator.open(line.page) } label: {
                    PlaceRow(scene: line.place.scene, name: line.name, state: line.state, line: line.line, value: line.value, unit: line.unit)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(line.name)
            }
        }
    }
}

/// The week's goal: four choices, the one taken in blue, and where the energy goes this week. The rest is in the programme.
struct WeekCard: View {
    let store: AccountStore
    @Environment(Navigator.self) private var navigator

    static let goals: [Programme.Week] = [.balanced, .growth, .gear, .potions]

    var body: some View {
        let programme = store.account.programme
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                KitSection(text: tr("This week's goal", "Objectif de la semaine"))
                InfoButton(.steward)
                Button { navigator.open(.programme) } label: {
                    HStack(spacing: 4) { Text(tr("Programme", "Programme")); Image(systemName: "chevron.right").font(.system(size: 9, weight: .bold)) }
                }
                .buttonStyle(.kitQuiet)
            }
            // The same control as on the programme's page.
            Choice(options: WeekCard.goals.map { ($0, ProgrammeText.week($0)) }, selection: Binding { programme.week } set: { value in
                var next = programme
                next.week = value
                store.setProgramme(next)
            })
            .help(ProgrammeText.weekHelp(programme.week))
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "bolt.fill").font(.system(size: 10, weight: .bold)).foregroundStyle(Kit.action)
                Text(ProgrammeText.weekLine(store)).font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .kitCard()
    }
}

/// A place as the tab lists it: its painting, its name, its state and line, where it stands, the page it opens.
struct PlaceLine: Identifiable {
    let id: String
    let place: Painting
    let name: String
    let state: VenueState
    let line: String
    let value: String
    let unit: String
    let page: Page
    /// The line on the place's own page, under its state's word: "for 3 h · the team falls" rather than "held for 3 h...".
    var head: String?

    var headLine: String { head ?? line }

    /// Every place, the held ones first and the shut ones last; otherwise in the order of the game.
    @MainActor static func all(_ store: AccountStore) -> [PlaceLine] {
        let play = store.play()
        var lines = [campaign(store, play)]
        lines += Dungeon.allCases.filter { $0.keep == nil }.map { dungeon($0, store, play) }
        lines += [keeps(store, play), colossus(store, play), tower(store, play), trials(store, play), arena(store, play)]
        func order(_ s: VenueState) -> Int { s == .held ? 0 : s == .locked ? 2 : 1 }
        return lines.enumerated().sorted { (order($0.element.state), $0.offset) < (order($1.element.state), $1.offset) }.map(\.element)
    }

    @MainActor static func campaign(_ store: AccountStore, _ play: Play) -> PlaceLine {
        let account = store.account, frontier = account.frontier, done = account.campaign.count == StageID.all.count
        let state = play.state("campaign", venue: .campaign(frontier))
        let line: String = switch state {
        case .held: account.walls["campaign"].map { PlaceWords.held($0, now: store.now) } ?? ""
        case .climbing:
            if let won = account.furthest, let ago = PlaceWords.ago(account.climbed["campaign"], now: store.now) {
                tr("\(won.label) won \(ago)", "\(won.label) gagnée \(ago)")
            } else { tr("on the move", "en route") }
        case .waiting: PlaceWords.noEnergy(store)
        case .locked: ""
        case .replaying:
            if done { tr("every stage won", "toutes les étapes gagnées") }
            else if let wall = account.walls["campaign"], wall.stage == frontier.order { tr("\(frontier.label) lost, tried again soon", "\(frontier.label) perdue, réessai bientôt") }
            else { tr("farms the stages won", "repasse les étapes gagnées") }
        }
        return PlaceLine(id: "campaign", place: Painting(Place.of(chapter: frontier.number)), name: tr("Campaign", "Campagne"), state: state, line: line,
                         value: done ? "\(Campaign.chapters)-\(Campaign.stages)" : frontier.label, unit: frontier.difficulty.name.text, page: .campaign,
                         head: state == .held ? account.walls["campaign"].map { PlaceWords.since($0, now: store.now) } : nil)
    }

    /// A dungeon's line by its state: what it won lately, what it replays, why it waits or holds.
    @MainActor static func line(_ state: VenueState, key: String, best: Int, gate: Int, _ store: AccountStore) -> String {
        switch state {
        case .held: return store.account.walls[key].map { PlaceWords.held($0, now: store.now) } ?? ""
        case .climbing:
            guard best > 0, let ago = PlaceWords.ago(store.account.climbed[key], now: store.now) else { return tr("on the move", "en route") }
            return tr("stage \(best) won \(ago)", "étape \(best) gagnée \(ago)")
        case .replaying:
            if best >= Dungeon.stages { return tr("every stage won", "toutes les étapes gagnées") }
            if let wall = store.account.walls[key], wall.stage == best + 1 {
                return tr("stage \(best + 1) lost, tried again soon", "étape \(best + 1) perdue, réessai bientôt")
            }
            return best > 0 ? tr("farms stage \(best)", "repasse l'étape \(best)") : tr("stage 1 next", "étape 1 à venir")
        case .waiting: return PlaceWords.noEnergy(store)
        case .locked: return ModeGate.opens(gate, store)
        }
    }

    @MainActor static func dungeon(_ d: Dungeon, _ store: AccountStore, _ play: Play) -> PlaceLine {
        let best = store.account.dungeons[d.rawValue] ?? 0, next = min(Dungeon.stages, best + 1), key = "dungeon.\(d.rawValue)"
        let state = play.state(key, venue: .dungeon(d, stage: next))
        var text = line(state, key: key, best: best, gate: ModeGate.dungeons, store)
        if state == .waiting, store.account.programme.week != .custom, let week = play.dungeonOfTheWeek, week != d {
            text = tr("not this week's dungeon", "pas le donjon de la semaine")
        }
        return PlaceLine(id: key, place: VenuePlace.of(d, store.account), name: d.name.text, state: state, line: text, value: "\(next)", unit: tr("stage", "étape"), page: .dungeon(d),
                         head: state == .held ? store.account.walls[key].map { PlaceWords.since($0, now: store.now) } : nil)
    }

    @MainActor static func keeps(_ store: AccountStore, _ play: Play) -> PlaceLine {
        let account = store.account
        let all = Dungeon.allCases.filter { $0.keep != nil }.map { d -> (Dungeon, VenueState, Int) in
            let best = account.dungeons[d.rawValue] ?? 0
            return (d, play.state("dungeon.\(d.rawValue)", venue: .dungeon(d, stage: min(Dungeon.stages, best + 1))), best)
        }
        // The keep that speaks for all: the most pressing state, then the one that held first or climbed last.
        let lead = all.min { a, b in
            let ra = PlaceWords.rank(a.1), rb = PlaceWords.rank(b.1)
            if ra != rb { return ra < rb }
            if a.1 == .held { return (account.walls["dungeon.\(a.0.rawValue)"]?.since ?? .distantFuture) < (account.walls["dungeon.\(b.0.rawValue)"]?.since ?? .distantFuture) }
            if a.1 == .climbing { return (account.climbed["dungeon.\(a.0.rawValue)"] ?? .distantPast) > (account.climbed["dungeon.\(b.0.rawValue)"] ?? .distantPast) }
            return a.2 > b.2
        } ?? (Dungeon.tideKeep, VenueState.locked, 0)
        let furthest = all.map { min(Dungeon.stages, $0.2 + 1) }.max() ?? 1
        let held = all.filter { $0.1 == .held }.count
        var text = line(lead.1, key: "dungeon.\(lead.0.rawValue)", best: lead.2, gate: ModeGate.keeps, store)
        var head: String?
        if lead.1 == .held, let wall = account.walls["dungeon.\(lead.0.rawValue)"] {
            head = PlaceWords.since(wall, now: store.now)
            if held > 1 {
                let walls = all.filter { $0.1 == .held }.compactMap { account.walls["dungeon.\($0.0.rawValue)"] }
                text = PlaceWords.walls(walls, held: ("held", "bloqués"))
                head = PlaceWords.walls(walls, held: ("keeps", "sanctuaires"))
            }
        }
        return PlaceLine(id: "keeps", place: VenuePlace.of(lead.0, account), name: tr("Keeps", "Sanctuaires"), state: lead.1, line: text,
                         value: "\(furthest)", unit: tr("stage", "étape"), page: .dungeon(lead.0), head: head)
    }

    @MainActor static func colossus(_ store: AccountStore, _ play: Play) -> PlaceLine {
        let account = store.account, level = Colossus.Level.allCases.last { play.isOpen(.colossus($0)) } ?? .easy
        let best = account.colossus[level.rawValue] ?? 0, chest = Colossus.chest(best, level: level)
        var state = play.state("colossus", venue: .colossus(level))
        if !account.programme.colossus { state = .waiting }
        let line = state == .waiting ? PlaceWords.keys(store, .colossus)
            : best > 0 ? tr("strikes on \(PlaceWords.lower(level)), best \(Numbers.short(best))", "frappe en \(PlaceWords.lower(level)), record \(Numbers.short(best))")
            : tr("strikes on \(PlaceWords.lower(level))", "frappe en \(PlaceWords.lower(level))")
        return PlaceLine(id: "colossus", place: VenuePlace.colossus(account), name: PlaceWords.colossus, state: state, line: line,
                         value: "\(chest)/6", unit: tr("chest", "coffre"), page: .colossus)
    }

    @MainActor static func tower(_ store: AccountStore, _ play: Play) -> PlaceLine {
        let account = store.account, next = min(Tower.floors, account.tower + 1), bossFloor = min(Tower.floors, (next + 9) / 10 * 10)
        var state = play.state("tower", venue: .tower(next))
        if state != .locked, state != .held, !account.programme.tower { state = .waiting }
        let line: String = switch state {
        case .held: account.walls["tower"].map { PlaceWords.held($0, now: store.now) } ?? ""
        case .climbing:
            PlaceWords.ago(account.climbed["tower"], now: store.now).map { tr("floor \(account.tower) won \($0)", "étage \(account.tower) gagné \($0)") } ?? tr("on the move", "en route")
        case .replaying: account.tower >= Tower.floors ? tr("the top is reached", "le sommet est atteint") : tr("a boss at floor \(bossFloor)", "un boss à l'étage \(bossFloor)")
        case .waiting: PlaceWords.keys(store, .tower)
        case .locked: ModeGate.opens(ModeGate.tower, store)
        }
        return PlaceLine(id: "tower", place: VenuePlace.tower, name: PlaceWords.spire, state: state, line: line,
                         value: "\(next)", unit: tr("floor", "étage"), page: .tower,
                         head: state == .held ? account.walls["tower"].map { PlaceWords.since($0, now: store.now) } : nil)
    }

    @MainActor static func trials(_ store: AccountStore, _ play: Play) -> PlaceLine {
        let account = store.account
        let all = Faction.all.map { f -> (Faction, VenueState) in
            let next = min(Trial.stages, (account.trials[f.id] ?? 0) + 1)
            return (f, play.state("trial.\(f.id)", venue: .trial(f.id, stage: next)))
        }
        var state = all.map(\.1).min { PlaceWords.rank($0) < PlaceWords.rank($1) } ?? .locked
        if state != .locked, state != .held, !account.programme.trials { state = .waiting }
        let started = Faction.all.filter { (account.trials[$0.id] ?? 0) > 0 }.count
        let ready = Faction.all.filter { f in account.heroes.filter { $0.data.faction == f.id }.count >= 3 }.count
        let line: String
        var head: String?
        switch state {
        case .held:
            let walls = all.filter { $0.1 == .held }.compactMap { account.walls["trial.\($0.0.id)"] }.sorted { ($0.since, $0.key) < ($1.since, $1.key) }
            line = walls.count == 1 ? PlaceWords.held(walls[0], now: store.now) : PlaceWords.walls(walls, held: ("held", "bloquées"))
            head = walls.count == 1 ? PlaceWords.since(walls[0], now: store.now) : PlaceWords.walls(walls, held: ("walls", "murs"))
        case .climbing:
            let last = Faction.all.max { (account.climbed["trial.\($0.id)"] ?? .distantPast) < (account.climbed["trial.\($1.id)"] ?? .distantPast) }
            line = last.map { f in tr("\(f.name.en): stage \(account.trials[f.id] ?? 0) won", "\(f.name.fr)\u{00A0}: étape \(account.trials[f.id] ?? 0) gagnée") } ?? tr("on the move", "en route")
        case .replaying: line = tr("\(ready) factions have 3 heroes", "\(ready) factions ont 3 héros")
        case .waiting: line = PlaceWords.keys(store, .trial)
        case .locked: line = ModeGate.opens(ModeGate.trials, store)
        }
        // The painting of the furthest faction whose place is not the campaign's nor the arena's: every row its own.
        let taken = Set([Place.of(chapter: account.frontier.number).scene, VenuePlace.colossus(account).scene, VenuePlace.tower.scene, VenuePlace.arena(account).scene]
                        + Dungeon.allCases.map { VenuePlace.of($0, account).scene })
        let lead = Faction.all.sorted { (account.trials[$0.id] ?? 0, $1.id) > (account.trials[$1.id] ?? 0, $0.id) }.first { !taken.contains(Place.of(faction: $0.id).scene) } ?? Faction.all[0]
        return PlaceLine(id: "trials", place: Painting(Place.of(faction: lead.id)), name: tr("Faction trials", "Épreuves"), state: state, line: line,
                         value: "\(started)/\(Faction.all.count)", unit: tr("started", "entamées"), page: .trials, head: head)
    }

    @MainActor static func arena(_ store: AccountStore, _ play: Play) -> PlaceLine {
        let account = store.account, arena = account.arena, league = Arena.League.of(arena.rating)
        let isOpen = account.campaign.count >= ModeGate.arena
        let state: VenueState = !isOpen ? .locked : (account.wallet[.key(.arena)] < 1 || !account.programme.arena) ? .waiting : .replaying
        let line: String = switch state {
        case .locked: ModeGate.opens(ModeGate.arena, store)
        case .waiting: PlaceWords.keys(store, .arena)
        default: tr("\(league.name.en) league · \(arena.wins) won · \(arena.losses) lost", "ligue \(league.name.fr) · \(arena.wins) gagnés · \(arena.losses) perdus")
        }
        return PlaceLine(id: "arena", place: VenuePlace.arena(account), name: PlaceWords.arena, state: state, line: line,
                         value: Numbers.full(arena.rating), unit: tr("rating", "cote"), page: .arena)
    }
}
