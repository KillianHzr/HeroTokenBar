import AppKit
import SwiftUI

/// Pictures of every page without opening the app: `HeroTokenBar --shots <folder> [days] [language]`.
@MainActor
enum Shots {
    static func guild(days: Int, founders: Int = 0, seed: UInt64 = 4242) -> (GameStore, Date) {
        // It ends today: its days are those of the tokens.
        var now = Calendar.current.startOfDay(for: Date()).addingTimeInterval(8 * 3600 - Double(max(0, days - 1)) * 86400)
        let store = GameStore(file: nil, clock: { now })
        store.found(name: tr("The Night Shift", "L'Équipe de nuit"), founders: Founders.all[founders], seed: seed)
        store.setSteward { $0.patience = 0 }
        for day in 0..<days {
            for _ in 0..<100 {
                now += 280
                _ = store.step(max(1, store.guild.delve.cost - store.guild.delve.tokens), rooms: 1)
            }
            now += 86400 - 28000
            if day < days - 1 {
                store.invest()
                store.callAll()
                store.greetAll()
            }
        }
        return (store, now)
    }

    /// Half a year of work that never was: weekdays, three tools, a holiday in the middle.
    static func book(withToday: Bool = true) -> TokenBook {
        var book = TokenBook(), dice = Dice(77)
        let today = LocalUsageReader.todayKey()
        for back in (withToday ? 0 : 1)..<180 {
            let day = TokenLedger.day(today, offset: -back), isWeekend = [0, 6].contains(DayText.date(day).map { (Calendar.current.component(.weekday, from: $0) + 6) % 7 } ?? 1)
            guard !(90..<104).contains(back), dice.chance(isWeekend ? 0.25 : 0.94) else { continue }
            let size = dice.range(0.35, 1.5) * (isWeekend ? 0.4 : 1) * (back == 0 ? 0.8 : 1) * (0.5 + Double(180 - back) / 240)
            for (tool, share, models) in [("claude_code", 46e6, ["claude-opus-5-5": 0.7, "claude-sonnet-5-5": 0.3]), ("codex", 17e6, ["gpt-5.5-codex": 1.0]), ("cursor", 6e6, ["composer-2": 1.0])] where dice.chance(tool == "claude_code" ? 1 : 0.6) {
                let total = Int(share * size * dice.range(0.6, 1.3))
                book.note(TokenBook.Use(total: total, input: total * 3 / 100, output: total * 2 / 100, cacheWrite: total * 7 / 100, cacheRead: total - total * 12 / 100, cost: Double(total) * 1.1e-6, models: models.mapValues { Int(Double(total) * $0) }), tool: tool, day: day)
            }
        }
        return book
    }

    /// A guild some days old, as a save: `HeroTokenBar --save <folder> [days]`.
    static func save(_ arguments: [String]) {
        let (store, _) = guild(days: Int(arguments.dropFirst().first ?? "3") ?? 3)
        var save = store.save
        save.ledger = TokenLedger(since: TokenLedger.day(LocalUsageReader.todayKey(), offset: -1))
        save.guild.board.day = ""
        try? SaveFile(folder: URL(fileURLWithPath: arguments.first ?? ".", isDirectory: true)).write(save)
    }

    static func run(_ arguments: [String]) {
        let folder = URL(fileURLWithPath: arguments.first ?? "shots", isDirectory: true)
        let days = Int(arguments.dropFirst().first ?? "6") ?? 6
        Lang.current = arguments.dropFirst(2).first == "en" ? .en : .fr
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSApplication.shared.setActivationPolicy(.prohibited)
        let defaults = UserDefaults(suiteName: "herotokenbar.shots")!
        defaults.removePersistentDomain(forName: "herotokenbar.shots")
        let settings = AppSettings(defaults: defaults)
        settings.language = arguments.dropFirst(2).first == "en" ? .en : .fr
        // Someone's tokens: a folder with `tokens.json`, or half a year of invented ones.
        let real = arguments.dropFirst().first.map { URL(fileURLWithPath: $0).deletingLastPathComponent() }.flatMap { TokenBookFile(folder: $0).load() }
        let meter = TokenMeter(book: real ?? Shots.book(), shares: ClaudeShares(byAccount: ["claude_code": ClaudeAccountUsage(todayTokens: 31_400_000, todayCost: UsageCost(amount: 34.2, coverage: .estimate), monthTokens: 288_000_000, monthCost: UsageCost(amount: 316, coverage: .estimate)), "claude_code.work": ClaudeAccountUsage(todayTokens: 12_100_000, todayCost: UsageCost(amount: 13.4, coverage: .estimate), monthTokens: 104_000_000, monthCost: UsageCost(amount: 117, coverage: .estimate))], lastPrompt: ["claude_code": Date(), "claude_code.work": Date().addingTimeInterval(-3600)]))
        let moment = Date(), limits = LimitKeeper.showing([
            LimitGroup(id: "claude_code", tool: "claude_code", account: "me@example.com", windows: [
                LimitWindow(id: "5h", kind: .session, used: 62, reset: moment.addingTimeInterval(6480), span: 18000), LimitWindow(id: "7d", kind: .week, used: 48, reset: moment.addingTimeInterval(273_600), span: 604_800),
                LimitWindow(id: "opus", kind: .named("Opus"), used: 91, reset: moment.addingTimeInterval(273_600), span: 604_800)], updated: moment, problem: nil, plan: "Ultra"),
            LimitGroup(id: "claude_code.work", tool: "claude_code", account: "Night Shift Ltd", windows: [
                LimitWindow(id: "5h", kind: .session, used: 18, reset: moment.addingTimeInterval(14000), span: 18000), LimitWindow(id: "7d", kind: .week, used: 71, reset: moment.addingTimeInterval(97_000), span: 604_800)], updated: moment, problem: nil, plan: "Team"),
            LimitGroup(id: "codex", tool: "codex", account: nil, windows: [LimitWindow(id: "c5h", kind: .session, used: 0, reset: nil, span: 18000), LimitWindow(id: "c7d", kind: .week, used: 22, reset: moment.addingTimeInterval(400_000), span: 604_800)], updated: moment, problem: .expired),
        ], seats: [
            ClaudeSeat(id: "claude_code", folder: nil, title: "me@example.com", place: "~/.claude", key: .saved, organization: "a"),
            ClaudeSeat(id: "claude_code.work", folder: URL(fileURLWithPath: "/Users/example/.claude-work"), title: "Night Shift Ltd", place: "~/.claude-work", key: .none, organization: nil),
            ClaudeSeat(id: "claude_code.old", folder: URL(fileURLWithPath: "/Users/example/.claude-old"), title: "old@example.com", place: "~/.claude-old", key: .refused, organization: nil),
        ])
        let empty = GameStore(file: nil)
        shoot("00-founding", PanelView(store: empty, meter: meter, stage: StageModel(), navigator: Navigator(), settings: settings, frozen: Date()), folder)
        // A guild some days old, or a save: what a player has before their eyes.
        let store: GameStore
        if let file = arguments.dropFirst().first, file.hasSuffix(".json"), let data = FileManager.default.contents(atPath: file) {
            store = GameStore(file: nil)
            do { try store.restore(data) } catch { return print("unreadable: \(error)") }
        } else {
            store = guild(days: days).0
            // Something left to choose.
            store.setSteward { $0.patience = 12 }
            for _ in 0..<60 where store.guild.delve.boonOffer.isEmpty { _ = store.step(max(1, store.guild.delve.cost), rooms: 1) }
        }
        // The odds take a moment.
        RunLoop.main.run(until: Date().addingTimeInterval(2.5))
        let stage = StageModel()
        stage.isMoving = true
        func page(_ name: String, _ tab: Tab, _ path: Page? = nil, height: CGFloat = PanelView.size.height) {
            let navigator = Navigator()
            navigator.go(tab, path)
            shoot(name, PanelView(store: store, meter: meter, stage: stage, navigator: navigator, settings: settings, frozen: Date()), folder)
        }
        store.honor()
        page("01-ropes", .descent)
        settings.knowsTheRopes = true
        settings.newsRead = Changelog.all[0].version
        page("01-descent", .descent)
        let fights = store.battles.filter { $0.report.kind.isBattle }
        for (i, record) in fights.suffix(3).enumerated() {
            let film = StageModel()
            film.watch(record, store)
            if case .battle(let made) = film.scene {
                for (k, share) in [0.25, 0.5, 0.8].enumerated() {
                    let view = ZStack(alignment: .top) { StageView(store: store, model: film, frozen: film.start.addingTimeInterval(made.length * share)); StageHUD(store: store, stage: film) }.environment(Navigator())
                    shoot("02-battle\(i)\(k)", view.foregroundStyle(Ink.bone).font(Letters.body), folder, size: StageView.size)
                }
            }
        }
        // One blow, moment by moment.
        for record in fights.suffix(1) {
            let film = StageModel()
            film.watch(record, store)
            guard case .battle(let made) = film.scene, let blow = made.moves.first(where: { $0.actor < made.heroCount && $0.isHostile && !$0.isRanged && $0.time > 0.5 }) else { continue }
            let gesture = BattleFilm.Gesture(made.actors[blow.actor].unit, landing: blow.time + BattleFilm.reach)
            for k in 0..<8 { shoot("02-blow\(k)", StageView(store: store, model: film, frozen: film.start.addingTimeInterval(gesture.start + (gesture.end - gesture.start) * Double(k) / 7)), folder, size: StageView.size) }
            shoot("02-end", StageView(store: store, model: film, frozen: film.start.addingTimeInterval(made.length - 0.1)), folder, size: StageView.size)
        }
        // Where the place meets its mirror image.
        for k in 0..<3 { shoot("02-walk\(k)", StageView(store: store, model: stage, frozen: stage.start.addingTimeInterval((110 + Double(k) * 18))), folder, size: StageView.size) }
        page("03-team", .team)
        page("03-items", .team, .items)
        page("03-relics", .team, .relics)
        page("02-path", .descent, .path)
        page("02-blessing", .descent, .blessing)
        page("02-effects", .descent, .effects)
        let navigator = Navigator()
        let best = store.guild.heroes.max { $0.rarity < $1.rarity }!, stranger = Cast.of(.mythic).first { figure in !store.guild.heroes.contains { $0.cast == figure.id } } ?? Cast.all[0]
        page("04-hero", .team, .hero(best.cast))
        page("04-stranger", .collection, .hero(stranger.id))
        for (name, part) in [("04-summary", Navigator.HeroPart.summary), ("04-gear", .gear), ("04-skills", .skills), ("04-talents", .talents)] {
            navigator.heroPart = part
            tall(name, 1300, HeroPage(store: store, id: store.guild.marching[0].cast), navigator, folder)
        }
        if let item = (store.guild.heroes.flatMap { Array($0.gear.values) } + store.guild.stash).max(by: { $0.rarity < $1.rarity }) { page("06-item", .team, .item(item.id)) }
        page("08-call", .call)
        for (name, flames) in [("none", [:]), ("one", ["plain": 1]), ("many", ["plain": 3, "silver": 1, "gold": 2])] as [(String, [String: Int])] {
            let other = GameStore(file: nil)
            var save = store.save
            save.guild.flames = flames
            save.guild.calls.unseen = []
            guard let data = try? SaveFile.encode(save), (try? other.restore(data)) != nil else { continue }
            let navigator = Navigator()
            navigator.go(.call)
            shoot("08-call-\(name)", PanelView(store: other, meter: meter, stage: stage, navigator: navigator, settings: settings, frozen: Date()), folder)
        }
        page("08-odds", .call, .odds)
        page("08-wish", .call, .wish)
        page("09-guild", .guild)
        page("09-help", .guild, .help)
        page("10-sky", .guild, .sky)
        page("11-age", .guild, .newAge)
        for (name, part) in [("12-heroes", Navigator.CollectionPart.heroes), ("12-creatures", .bestiary), ("12-relics", .relics), ("12-feats", .feats)] {
            navigator.collectionPart = part
            tall(name, 1300, CollectionPage(store: store), navigator, folder)
        }
        page("13-bestiary", .collection, .bestiary(.cellars))
        if let known = store.guild.tally.kills.max(by: { ($0.value, $0.key) < ($1.value, $1.key) })?.key { page("14-creature", .collection, .creature(known)) }
        page("16-tokens", .descent, .tokens)
        // With the limits on.
        settings.readsLimits = true
        let asked = Navigator()
        shoot("16-limits-home", PanelView(store: store, meter: meter, limits: limits, stage: stage, navigator: asked, settings: settings, frozen: moment), folder)
        tall("16-limits", 1900, TokensPage(store: store, meter: meter, limits: limits, settings: settings), navigator, folder)
        tall("16-accounts", 1100, AccountsPage(limits: limits, settings: settings, meter: meter), navigator, folder)
        let locked = LimitKeeper.showing([LimitGroup(id: "claude", tool: "claude_code", account: nil, windows: [], updated: moment, problem: .needsPermission)])
        shoot("16-locked", PanelView(store: store, meter: meter, limits: locked, stage: stage, navigator: Navigator(), settings: settings, frozen: moment), folder)
        settings.readsLimits = false
        for span in TokenReport.Span.allCases { tall("16-tokens-\(span.rawValue)", 1640, TokensPage(store: store, meter: meter, limits: limits, settings: settings, span: span), navigator, folder) }
        // Tokens falling on the team.
        for (k, age) in [0.5, 1.0, 1.6].enumerated() {
            let gift = StageModel(), moment = Date()
            gift.offer(2_480_000, from: "Claude Code", at: moment)
            shoot("16-offering\(k)", ZStack(alignment: .top) { StageView(store: store, model: gift, frozen: moment.addingTimeInterval(age)); StageHUD(store: store, stage: gift) }.environment(Navigator()).foregroundStyle(Ink.bone).font(Letters.body), folder, size: StageView.size)
        }
        // The fire, from a first prompt to a day unlike any other.
        for share in [0.02, 0.25, 0.6, 1.0, 1.6] { shoot("16-fire-\(Int(share * 100))", Bonfire(strength: share).background(Ink.pit).environment(\.frozen, Date()), folder, size: CGSize(width: 408, height: 122)) }
        page("18-journal", .guild, .journal)
        for topic in [Topic.gold, .teamBonus, .flame] {
            let asked = Navigator()
            asked.topic = topic
            shoot("19-\(topic.rawValue)", PanelView(store: store, meter: meter, stage: stage, navigator: asked, settings: settings, frozen: Date()), folder)
        }
        tall("30-descent", 1500, DescentPage(store: store, stage: stage, settings: settings, meter: meter, limits: limits), navigator, folder)
        tall("30-team", 1300, TeamPage(store: store), navigator, folder)
        page("33-map-page", .descent, .map)
        updates(store, meter, stage, settings, navigator, folder)
        tall("33-map", WorldMap.height, WorldMap(store: store), navigator, folder)
        shoot("34-conquest", ConquestView(store: store, count: max(1, Campaign.conquests(bestEver: store.guild.bestEver)), frozen: Date()) { _ in }.foregroundStyle(Ink.bone).font(Letters.body), folder)
        // The citadel: each card, then every age of it.
        func citadel(_ name: String, _ view: some View) { tall(name, PanelView.size.height, view, navigator, folder) }
        for (name, spot) in [("31-guild-forge", GuildPage.Spot.building(.forge)), ("31-guild-library", .building(.library)), ("31-guild-rebirth", .rebirth)] { citadel(name, GuildPage(store: store, chosen: spot)) }
        for look in 0...3 {
            let looks = Dictionary(uniqueKeysWithValues: Building.allCases.map { ($0, look) })
            citadel("35-town\(look)-dim", CitadelView(looks: looks, bright: [], frozen: Date()))
            citadel("35-town\(look)-bright", CitadelView(looks: looks, bright: Set(Building.allCases), frozen: Date()))
        }
        tall("32-settings", 1400, SettingsPage(store: store, settings: settings), navigator, folder)
        for (i, figure) in [Cast.of(.mythic)[0], Cast.of(.legendary)[3], Cast.of(.rare)[5]].enumerated() {
            let called = Called(id: 40 + i, figure: figure.id, grade: .gold, isNew: i != 1, stars: i == 1 ? 2 : 0, isPrismatic: i == 2, date: Date())
            for moment in i == 0 ? [0.7, 1.9, 3.4, 4.2, 5, 9] : i == 1 ? [4.5, 8] : [2.6, 3.4, 7] {
                shoot("20-ceremony\(i)-\(Int(moment * 10))", Ceremony(called: called, left: i, moment: moment, frozen: Date(), next: {}, skip: {}).foregroundStyle(Ink.bone).font(Letters.body), folder)
            }
        }
        store.hunt(.warrens)
        page("21-hunt", .descent)
    }

    /// A newer version, from the moment it is told to the news it leaves.
    private static func updates(_ store: GameStore, _ meter: TokenMeter, _ stage: StageModel, _ settings: AppSettings, _ navigator: Navigator, _ folder: URL) {
        let release = Release(version: "9.9.0", notes: Release.parse(Release.notes(of: Changelog.all[0])), digest: "", url: folder)
        let states: [(String, Updater.State)] = [("available", .available(release)), ("installing", .installing(release)), ("failed", .failed(release, .damaged))]
        for (name, state) in states {
            shoot("36-update-\(name)", PanelView(store: store, meter: meter, stage: stage, navigator: Navigator(), settings: settings, updater: .showing(state), frozen: Date()), folder)
        }
        settings.newsRead = "1.0.0"
        shoot("36-news", PanelView(store: store, meter: meter, stage: stage, navigator: Navigator(), settings: settings, frozen: Date()), folder)
        settings.newsRead = Changelog.all[0].version
        tall("36-settings", 1500, SettingsPage(store: store, settings: settings, updater: .showing(.current)), navigator, folder)
    }

    /// A long page whole.
    private static func tall(_ name: String, _ height: CGFloat, _ view: some View, _ navigator: Navigator, _ folder: URL) {
        shoot(name, view.frame(width: PanelView.size.width, height: height).background(Ink.cave).foregroundStyle(Ink.bone).font(Letters.body).environment(navigator).environment(\.frozen, Date()), folder, size: CGSize(width: PanelView.size.width, height: height))
    }

    /// The film of an arrival, as the button makes it: `HeroTokenBar --film <file.gif> [hero] [prismatic]`.
    static func film(_ arguments: [String]) {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let figure = arguments.dropFirst().first.flatMap { Cast.byID[$0] } ?? Cast.of(.mythic)[3], called = Called(id: 40, figure: figure.id, grade: .gold, isNew: true, stars: 0, isPrismatic: arguments.contains("prismatic"), date: Date())
        var isDone = false
        Task {
            let clock = Date(), data = await Capture.film(called) { _ in }
            try? data?.write(to: URL(fileURLWithPath: arguments.first ?? "film.gif"))
            print(figure.id, Int(Capture.length(called) * Capture.rate), "pictures", (data?.count ?? 0) / 1024, "KB", Date().timeIntervalSince(clock), "s")
            isDone = true
        }
        while !isDone { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
    }

    static func shoot(_ name: String, _ view: some View, _ folder: URL, size: CGSize = PanelView.size, after wait: TimeInterval = 0.25) {
        let host = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        host.frame = CGRect(origin: .zero, size: size)
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(wait))
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2), bitsPerSample: 8, samplesPerPixel: 4,
                                            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        bitmap.size = size
        host.cacheDisplay(in: host.bounds, to: bitmap)
        try? bitmap.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(name + ".png"))
    }
}
