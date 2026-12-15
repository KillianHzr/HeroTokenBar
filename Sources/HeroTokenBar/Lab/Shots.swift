import AppKit
import HeroRules
import SwiftUI

/// Pictures of every page without opening the app: `HeroTokenBar --shots <folder> [days] [language]`.
@MainActor
enum Shots {
    /// An account some days old, played as a player who looks twice a day and lets the steward do the rest.
    static func account(days: Int, seed: UInt64 = 4242) -> (AccountStore, Date) {
        // It ends today: its days are those of the tokens.
        var now = Calendar.current.startOfDay(for: Date()).addingTimeInterval(8 * 3600 - Double(max(0, days)) * 86400)
        var account = Play.found(name: tr("The Night Shift", "L'Équipe de nuit"), starter: Play.starters[1], seed: seed, now: now)
        let pace = 300e6
        var look: Look?
        for day in 0..<days {
            for step in 0..<144 {
                // The player last looked a day ago: the return report tells the last day.
                if day == days - 1, step == 0 { look = Look(account, at: now) }
                now += 600
                var play = Play(account, now: now)
                if step < 48 { play.burn(tokens: pace / 48, pace: pace) }
                play.tend(Moment.of(now))
                // The player opens the shards twice a day; the steward does the rest.
                if step == 47 || step == 100 {
                    for kind in ShardKind.allCases { play.summon(kind, times: Int(play.account.wallet[.shard(kind)])) }
                    play.fuse()
                }
                account = play.account
            }
        }
        // A few things left for the player: shards to open, a fight to watch.
        account.wallet.add(.shard(.ancient), 3)
        account.wallet.add(.shard(.sacred), 1)
        let at = now
        let store = AccountStore(file: nil, clock: { at })
        var save = Save()
        save.account = account
        save.ledger = TokenLedger(since: TokenLedger.day(LocalUsageReader.todayKey(), offset: -max(1, days)))
        store.load(save)
        var play = Play(account, now: now)
        play.account.energy += 40
        let venue = Venue.campaign(account.frontier)
        _ = play.fight(venue)
        store.load(Save(account: play.account, ledger: save.ledger, look: look), battles: play.battles)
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

    /// An account some days old, as a save: `HeroTokenBar --save <folder> [days]`.
    static func save(_ arguments: [String]) {
        let (store, _) = account(days: Int(arguments.dropFirst().first ?? "3") ?? 3)
        try? SaveFile(folder: URL(fileURLWithPath: arguments.first ?? ".", isDirectory: true)).write(store.save)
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
        let empty = AccountStore(file: nil)
        shoot("00-founding", PanelView(store: empty, meter: meter, stage: StageModel(), navigator: Navigator(), settings: settings, frozen: Date()), folder)
        // An account some days old, or a save: what a player has before their eyes.
        let store: AccountStore
        if let file = arguments.dropFirst().first, file.hasSuffix(".json"), let data = FileManager.default.contents(atPath: file) {
            store = AccountStore(file: nil)
            do { store.load(try SaveFile.decode(data)) } catch { return print("unreadable: \(error)") }
        } else {
            store = account(days: days).0
        }
        let stage = StageModel()
        stage.isMoving = true
        settings.knowsTheRopes = true
        settings.newsRead = Changelog.all[0].version
        func page(_ name: String, _ tab: Tab, _ path: Page? = nil) {
            let navigator = Navigator()
            navigator.go(tab, path)
            shoot(name, PanelView(store: store, meter: meter, limits: limits, stage: stage, navigator: navigator, settings: settings, frozen: Date()), folder)
        }
        let only = Tour.shotsOnly
        let account = store.account, hero = account.team(.campaign(.first)).first?.id ?? account.heroes.first?.id ?? ""
        let pages: [(String, Tab, Page?)] = [
            ("01-home", .home, nil), ("02-quests", .home, .quests), ("02-missions", .home, .missions), ("02-event", .home, .event), ("02-journal", .home, .journal),
            ("03-heroes", .heroes, nil), ("03-hero", .heroes, .hero(hero)), ("03-index", .heroes, .indexAll), ("03-index-hero", .heroes, .index(Roster.of(.mythic).first?.id ?? "")),
            ("03-team", .heroes, .team("campaign")), ("03-training", .heroes, .team("training")),
            ("04-battles", .places, nil), ("04-campaign", .places, .campaign), ("04-chapter", .places, .chapter(account.frontier.number)), ("04-dungeon", .places, .dungeon(.wyrm)),
            ("04-keep", .places, .dungeon(.tideKeep)), ("04-colossus", .places, .colossus), ("04-tower", .places, .tower), ("04-trials", .places, .trials),
            ("04-trial", .places, .trial("sunguard")), ("04-arena", .places, .arena), ("04-battle", .places, .battle(0)), ("04-programme", .places, .programme),
            ("05-summon", .summon, nil), ("05-odds", .summon, .odds(.ancient)), ("05-fusion", .summon, .fusion),
            ("06-citadel", .citadel, nil), ("06-hall", .citadel, .hall), ("06-market", .citadel, .market), ("06-gear", .citadel, .gear),
            ("06-piece", .citadel, .piece(account.pieces.first { $0.wornBy != nil }?.id ?? account.pieces.first?.id ?? "")),
            ("07-tokens", .home, .tokens), ("07-settings", .home, .settings), ("07-help", .home, .help),
        ]
        for (name, tab, path) in pages where only.map({ name.hasPrefix($0) }) ?? true { page(name, tab, path) }
        // A battle, moment by moment.
        if let fought = store.battles.last, only.map({ "08".hasPrefix($0) || $0.hasPrefix("08") }) ?? true {
            let film = StageModel()
            film.watch(fought)
            if case .battle(let made, _, _) = film.scene {
                for (k, share) in [0.15, 0.35, 0.55, 0.75, 0.99].enumerated() {
                    shoot("08-battle\(k)", StageView(store: store, model: film, frozen: film.start.addingTimeInterval(made.length * share)), folder, size: StageView.size)
                }
            }
        }
        if only == nil || only == "09" {
            let navigator = Navigator()
            store.debugArrivals(Array(account.heroes.sorted { $0.data.rarity > $1.data.rarity }.prefix(1)))
            shoot("09-ceremony", PanelView(store: store, meter: meter, limits: limits, stage: stage, navigator: navigator, settings: settings, frozen: Date().addingTimeInterval(4)), folder)
            store.greetAll()
            updates(store, meter, stage, settings, navigator, folder)
        }
    }

    private static func updates(_ store: AccountStore, _ meter: TokenMeter, _ stage: StageModel, _ settings: AppSettings, _ navigator: Navigator, _ folder: URL) {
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
