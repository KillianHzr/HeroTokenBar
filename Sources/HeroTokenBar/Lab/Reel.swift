import AppKit
import SwiftUI

/// The game filmed picture by picture, for the README: `HeroTokenBar --reel <folder> [home | battles | battle <n> | citadel |
/// summon <hero> [prismatic]]`. `art/readme/make.sh` turns the pictures into films.
@MainActor
enum Reel {
    static let rate = 15.0
    /// Those who play in it: one of each role, and nobody plain.
    static let troupe = ["thessarak", "orphiel", "solenne", "azhurane"]

    static func run(_ arguments: [String]) {
        NSApplication.shared.setActivationPolicy(.prohibited)
        Lang.current = .en
        let folder = URL(fileURLWithPath: arguments.first ?? "reel", isDirectory: true), rest = Array(arguments.dropFirst())
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        switch rest.first {
        case "home": home(folder, rooms: Int(rest.dropFirst().first ?? "") ?? 420)
        case "battles": for (i, record) in bosses().1.enumerated() { tell(i, record) }
        case "battle": battle(Int(rest.dropFirst().first ?? "0") ?? 0, folder)
        case "citadel": citadel(folder)
        case "summon": summon(rest.dropFirst().first ?? troupe[0], isPrismatic: rest.contains("prismatic"), folder)
        default: print("home, battles, battle <n>, citadel or summon <hero>")
        }
    }

    private static func write(_ view: some View, _ index: Int, _ folder: URL, scale: CGFloat = 2) {
        let renderer = ImageRenderer(content: view.foregroundStyle(Ink.bone).font(Letters.body).environment(\.colorScheme, .dark))
        renderer.scale = scale
        renderer.isOpaque = true
        guard let picture = renderer.cgImage else { return }
        try? NSBitmapImageRep(cgImage: picture).representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(String(format: "%04d.png", index)))
    }

    /// The first page during a good afternoon: three answers come in, the number climbs, the fire with it.
    private static func home(_ folder: URL, rooms: Int) {
        let defaults = UserDefaults(suiteName: "herotokenbar.reel")!
        defaults.removePersistentDomain(forName: "herotokenbar.reel")
        let settings = AppSettings(defaults: defaults)
        (settings.language, settings.knowsTheRopes, settings.newsRead, settings.readsLimits) = (.en, true, Changelog.all[0].version, true)
        let store = bosses(rooms: rooms, pace: 70_000_000).0, start = Date(), stage = StageModel(), gifts = [(0.8, 9_400_000, "Claude Code"), (2.9, 4_100_000, "Codex"), (4.8, 12_600_000, "Claude Code")]
        store.honor()
        stage.setMoving(true)
        // The odds take a moment.
        RunLoop.main.run(until: Date().addingTimeInterval(2.5))
        let limits = LimitKeeper.showing([LimitGroup(id: "claude", tool: "claude_code", account: nil, windows: [
            LimitWindow(id: "5h", kind: .session, used: 41, reset: start.addingTimeInterval(8900), span: 18000), LimitWindow(id: "7d", kind: .week, used: 36, reset: start.addingTimeInterval(273_600), span: 604_800)], updated: start, problem: nil)])
        let before = Shots.book(withToday: false), today = LocalUsageReader.todayKey()
        print(store.guild.waypoint.text, store.guild.biome.name.en, store.forecast.map { Numbers.percent($0.camp * 100) } ?? "?")
        fflush(stdout)
        for i in 0..<Int(7 * rate) {
            let time = Double(i) / rate, moment = start.addingTimeInterval(time)
            var total = 41_300_000.0
            for (at, tokens, tool) in gifts {
                total += Double(tokens) * max(0, min(1, (time - at - 0.6) / 0.9))
                if time >= at, stage.offering?.date != start.addingTimeInterval(at), time < at + 1 / rate { stage.offer(tokens, from: tool, at: start.addingTimeInterval(at)) }
            }
            var book = before
            book.note(TokenBook.Use(total: Int(total * 0.8), cost: total * 0.8 * 1.1e-6), tool: "claude_code", day: today)
            book.note(TokenBook.Use(total: Int(total * 0.2), cost: total * 0.2 * 1.1e-6), tool: "codex", day: today)
            let panel = PanelView(store: store, meter: TokenMeter(book: book), limits: limits, stage: stage, navigator: Navigator(), settings: settings, frozen: moment)
            Shots.shoot(String(format: "%04d", i), panel, folder, after: 0.02)
        }
    }

    /// Every boss the troupe meets, region after region.
    private static func bosses(rooms: Int = 4000, pace: Double? = nil) -> (GameStore, [BattleRecord]) {
        let (first, now) = Shots.guild(days: 2)
        var delver = Delver(first.guild, now: now)
        for id in troupe where delver.state.hero(id) == nil { delver.welcome(Cast.byID[id]!, grade: .gold) }
        delver.state.calls.unseen = []
        delver.state.company = troupe.compactMap { id in delver.state.heroes.first { $0.cast == id }?.id }
        delver.state.steward.composes = false
        delver.equipAll(delver.state.company)
        var records: [BattleRecord] = []
        for _ in 0..<rooms {
            let cost = max(1, delver.state.delve.cost - delver.state.delve.tokens)
            _ = delver.feed(cost, limit: 1)
            records += delver.battles.filter { $0.report.kind == .boss && !records.map(\.id).contains($0.id) }
            delver.battles = []
        }
        let store = GameStore(file: nil)
        var save = first.save
        save.guild = delver.state
        if let pace { (save.guild.pace, save.guild.delve.cost, save.guild.delve.tokens) = (pace, Int(pace / 60), Int(pace / 170)) }
        if let data = try? SaveFile.encode(save) { try? store.restore(data) }
        for hero in store.guild.heroes { BattleFilm.heroes[hero.id] = hero }
        return (store, records)
    }

    private static func tell(_ index: Int, _ record: BattleRecord) {
        let film = BattleFilm(record)
        print(index, Waypoint(floor: record.floor).text, record.report.biome.name.en, film.won ? "won" : "lost", String(format: "%.1f s", film.length), film.actors.count)
    }

    private static func battle(_ index: Int, _ folder: URL) {
        let (store, records) = bosses()
        guard records.indices.contains(index) else { return print("no such battle") }
        tell(index, records[index])
        let model = StageModel()
        model.watch(records[index], store)
        guard case .battle(let film) = model.scene else { return }
        for i in 0..<Int((film.length + 0.6) * rate) {
            write(StageView(store: store, model: model, frozen: model.start.addingTimeInterval(Double(i) / rate)), i, folder, scale: 3)
        }
    }

    /// The citadel from its first stones to its last, a building at a time.
    private static func citadel(_ folder: URL) {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000), beat = 0.3, opening = 0.6, ending = 2.6
        let works = (1...3).flatMap { look in Town.order.reversed().map { ($0, look) } }
        let length = opening + Double(works.count) * beat + ending
        for i in 0..<Int(length * rate) {
            let time = Double(i) / rate, done = max(0, min(works.count, Int((time - opening) / beat) + (time >= opening ? 1 : 0)))
            var looks = Dictionary(uniqueKeysWithValues: Building.allCases.map { ($0, 0) })
            for (building, look) in works.prefix(done) { looks[building] = look }
            let raised = done > 0 ? (works[done - 1].0, start.addingTimeInterval(opening + Double(done - 1) * beat)) : nil
            write(CitadelView(looks: looks, bright: done == works.count ? Set(Building.allCases) : [], raised: raised.map { (building: $0.0, date: $0.1) }, frozen: start.addingTimeInterval(time)), i, folder)
        }
    }

    private static func summon(_ id: String, isPrismatic: Bool, _ folder: URL) {
        guard let figure = Cast.byID[id] else { return print("nobody by that name") }
        let called = Called(id: 40, figure: figure.id, grade: .gold, isNew: true, stars: 0, isPrismatic: isPrismatic, date: Date())
        for i in 0..<Int(Capture.length(called) * rate) { write(Capture.view(called, at: Double(i) / rate), i, folder) }
    }
}
