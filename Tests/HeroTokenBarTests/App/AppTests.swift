import XCTest
@testable import HeroTokenBar

final class TokenLedgerTests: XCTestCase {
    private func opened(_ observed: [String: [String: Int]]) -> TokenLedger {
        var ledger = TokenLedger()
        ledger.open(observed, today: "2026-12-07")
        return ledger
    }

    func testWhatWasBurntBeforeTheGuildBelongsToNoOne() {
        var ledger = opened(["claude": ["2026-12-06": 900, "2026-12-07": 100]])
        XCTAssertEqual(ledger.credit(["claude": ["2026-12-06": 900, "2026-12-07": 100]], today: "2026-12-07"), 0)
        XCTAssertEqual(ledger.credit(["claude": ["2026-12-07": 160]], today: "2026-12-07"), 60)
        XCTAssertEqual(ledger.credit(["claude": ["2026-12-07": 160]], today: "2026-12-07"), 0)
    }

    func testADipAndItsRecoveryPayOnce() {
        var ledger = opened(["cursor": ["2026-12-07": 0]])
        XCTAssertEqual(ledger.credit(["cursor": ["2026-12-07": 500]], today: "2026-12-07"), 500)
        XCTAssertEqual(ledger.credit(["cursor": ["2026-12-07": 200]], today: "2026-12-07"), 0)
        XCTAssertEqual(ledger.credit(["cursor": ["2026-12-07": 520]], today: "2026-12-07"), 20)
    }

    func testAnEveningTheAppSleptThroughIsNotLost() {
        var ledger = opened(["claude": ["2026-12-07": 100]])
        let fresh = ledger.credit(["claude": ["2026-12-07": 700, "2026-12-08": 50]], today: "2026-12-08")
        XCTAssertEqual(fresh, 650)
    }

    func testAToolSeenForTheFirstTime() {
        var ledger = opened(["claude": ["2026-12-07": 100]])
        // On the founding day it may have worked all morning; later, its tokens are all new.
        XCTAssertEqual(ledger.credit(["codex": ["2026-12-07": 400]], today: "2026-12-07"), 0)
        XCTAssertEqual(ledger.credit(["codex": ["2026-12-07": 450]], today: "2026-12-07"), 50)
        XCTAssertEqual(ledger.credit(["gemini": ["2026-12-09": 300]], today: "2026-12-09"), 300)
    }

    func testAClockSetBackPaysNothingTwice() {
        var ledger = opened(["claude": [:]])
        XCTAssertEqual(ledger.credit(["claude": ["2026-12-08": 100]], today: "2026-12-08"), 100)
        XCTAssertEqual(ledger.credit(["claude": ["2026-12-08": 100]], today: "2026-12-07"), 0)
        XCTAssertEqual(ledger.credit(["claude": ["2026-12-08": 100]], today: "2026-12-08"), 0)
    }

    func testThePaceIsThatOfWorkingDays() {
        var ledger = TokenLedger(since: "2026-11-01")
        XCTAssertNil(ledger.pace(today: "2026-12-07"))
        ledger.days = ["2026-12-01": 400, "2026-12-02": 600, "2026-12-05": 3, "2026-12-07": 9000, "2026-10-01": 1_000_000]
        XCTAssertEqual(ledger.pace(today: "2026-12-07"), 500)
        XCTAssertEqual(TokenLedger.day("2026-03-01", offset: -1), "2026-02-28")
        XCTAssertEqual(TokenLedger.day("2026-12-31", offset: 1), "2027-01-01")
    }
}

final class SaveFileTests: XCTestCase {
    private var folder: URL!

    override func setUp() { folder = FileManager.default.temporaryDirectory.appendingPathComponent("delve-\(UUID().uuidString)", isDirectory: true) }
    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    private var save: Save {
        var save = Save()
        save.guild = Sample.walk(Sample.guild(), rooms: 150)
        save.ledger = TokenLedger(since: "2026-12-07")
        save.savedAt = Sample.now
        return save
    }

    func testASaveComesBackWhole() throws {
        let save = save, file = SaveFile(folder: folder)
        XCTAssertNil(try file.load())
        try file.write(save)
        let back = try XCTUnwrap(file.load())
        XCTAssertEqual(back, save)
        // And the descent goes on from it exactly as it would have.
        XCTAssertEqual(Sample.walk(back.guild, rooms: 20).delve, Sample.walk(save.guild, rooms: 20).delve)
    }

    /// A save written before a field existed reads with that field's starting value, at every level.
    func testAnOlderSaveStillOpens() throws {
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: SaveFile.encode(save)) as? [String: Any])
        var guild = json["guild"] as! [String: Any]
        for key in ["hunt", "embers", "sky", "steward", "rift", "board"] { guild[key] = nil }
        guild["heroes"] = (guild["heroes"] as! [[String: Any]]).map { hero in hero.filter { !["stars", "isPrismatic", "masteries", "vitality"].contains($0.key) } }
        var delve = guild["delve"] as! [String: Any]
        delve["setbacks"] = nil
        guild["delve"] = delve
        guild["somethingFromTheFuture"] = 12
        json["guild"] = guild
        json["seen"] = nil
        let back = try SaveFile.decode(JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(back.guild.heroes.count, save.guild.heroes.count)
        XCTAssertEqual(back.guild.heroes[0].vitality, 1)
        XCTAssertEqual(back.guild.steward, Steward())
        XCTAssertEqual(back.guild.delve.floor, save.guild.delve.floor)
    }

    /// Until 2.1 the gold gained since the last camp was kept apart: nothing of it is lost on the way.
    func testGoldOnItsWayIsKeptFromTheFirstSaves() throws {
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: SaveFile.encode(save)) as? [String: Any]), guild = json["guild"] as! [String: Any], delve = guild["delve"] as! [String: Any]
        delve["haul"] = ["gold": 763.0, "essence": 11.0]
        guild["delve"] = delve
        guild["gold"] = 68.0
        guild["essence"] = 5.0
        guild["version"] = 2
        json["guild"] = guild
        let back = try SaveFile.decode(JSONSerialization.data(withJSONObject: json)).guild
        XCTAssertEqual(back.gold, 831)
        XCTAssertEqual(back.essence, 16)
        // Once, not at every launch.
        var save = Save()
        save.guild = back
        XCTAssertEqual(try SaveFile.decode(SaveFile.encode(save)).guild.gold, 831)
    }

    func testRubbishIsRefused() {
        XCTAssertThrowsError(try SaveFile.decode(Data("{}".utf8)))
        XCTAssertThrowsError(try SaveFile.decode(Data("hello".utf8)))
    }

    func testOneCopyADayAndOnlyTheLastOnes() throws {
        let file = SaveFile(folder: folder)
        try file.write(save)
        for day in 1...15 { file.backUp(day: String(format: "2026-12-%02d", day)); file.backUp(day: String(format: "2026-12-%02d", day)) }
        XCTAssertEqual(file.copies().count, SaveFile.backupsKept)
        XCTAssertEqual(file.copies().first?.lastPathComponent, "guild-2026-12-15.json")
    }

    /// The first versions had other heroes: their guilds are kept aside, and the player is told why.
    @MainActor
    func testAGuildFromBeforeIsSetAside() throws {
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: SaveFile.encode(save)) as? [String: Any]), guild = json["guild"] as! [String: Any]
        guild["version"] = 1
        json["guild"] = guild
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = SaveFile(folder: folder), old = try JSONSerialization.data(withJSONObject: json)
        try old.write(to: file.url)
        let store = GameStore(file: file)
        XCTAssertFalse(store.isFounded)
        XCTAssertTrue(store.isFromBefore)
        let aside = try XCTUnwrap(FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).first { $0.lastPathComponent.hasPrefix("guild-unreadable") })
        XCTAssertEqual(try Data(contentsOf: aside), old)
    }

    @MainActor
    func testAnUnreadableSaveIsSetAside() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = SaveFile(folder: folder)
        try Data("broken".utf8).write(to: file.url)
        let store = GameStore(file: file)
        XCTAssertTrue(store.loadFailed)
        XCTAssertFalse(store.isFounded)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: folder.path).contains { $0.hasPrefix("guild-unreadable") })
    }
}

@MainActor
final class GameStoreTests: XCTestCase {
    private func store() -> GameStore {
        let store = GameStore(file: nil, clock: { Sample.now })
        store.found(name: "  Night Owls  ", founders: Founders.all[0], seed: 3)
        return store
    }

    private func settle(_ store: GameStore, _ condition: @escaping () -> Bool) async {
        for _ in 0..<400 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
    }

    func testFounding() {
        let store = store()
        XCTAssertTrue(store.isFounded)
        XCTAssertEqual(store.guild.name, "Night Owls")
        XCTAssertEqual(store.guild.company.count, 2)
        XCTAssertEqual(store.guild.flameTotal, 2)
        XCTAssertNotNil(store.guild.delve.fork)
    }

    func testBurntTokensCrossRooms() async {
        let store = store()
        await settle(store) { store.guild.tally["rooms"] >= 1 && !store.isCatchingUp }
        let first = store.guild.tally["tokens"], rooms = store.guild.tally["rooms"]
        XCTAssertGreaterThanOrEqual(rooms, 2, "the first drop of oil sets them off")
        store.burn(6_000_000)
        await settle(store) { store.guild.tally["tokens"] >= first + 6_000_000 && !store.isCatchingUp }
        XCTAssertGreaterThanOrEqual(store.guild.tally["rooms"], rooms + 5)
        XCTAssertEqual(store.guild.tally["tokens"], first + 6_000_000)
    }

    func testChoicesReachTheGuild() {
        let store = store()
        let option = store.guild.delve.fork!.options[0]
        XCTAssertGreaterThan(store.choices, 0)
        store.chooseRoute(option)
        XCTAssertEqual(store.guild.delve.fork?.choice, option)
        store.chooseRoute(option)
        XCTAssertNil(store.guild.delve.fork?.choice, "pressed again, the choice is taken back")
        store.chooseRoute("nowhere")
        XCTAssertNil(store.guild.delve.fork?.choice)
    }

    /// A conquest is shown once, the latest alone when several came while nobody looked.
    func testAConquestIsShownOnce() {
        let store = store()
        XCTAssertNil(store.conquest)
        for _ in 0..<900 where store.guild.bestEver <= 10 { _ = store.step(max(1, store.guild.delve.cost), rooms: 1) }
        XCTAssertEqual(store.conquest, 1)
        store.honor()
        XCTAssertNil(store.conquest)
        XCTAssertEqual(store.guild.position, store.guild.waypoint.text)
        store.hunt(.cellars)
        XCTAssertEqual(store.guild.position, "1/\(Hunt.length)", "a hunt shows its rooms, not a place on the map")
    }

    /// Each one called has their moment, one after the other, even when they came while nobody looked.
    func testEveryoneIsGreeted() {
        let store = store()
        XCTAssertNil(store.greeting)
        store.callAll()
        XCTAssertEqual(store.guild.calls.unseen.count, 2)
        let first = store.greeting
        XCTAssertEqual(first, store.guild.calls.unseen.first)
        store.greet()
        XCTAssertNotNil(store.greeting)
        XCTAssertNotEqual(store.greeting, first)
        store.greet()
        XCTAssertNil(store.greeting)
        XCTAssertTrue(store.guild.calls.unseen.isEmpty)
        // An arrival can be seen again: nobody joins twice, and those still waiting keep waiting.
        let heroes = store.guild.heroes
        store.replay(heroes[0])
        XCTAssertTrue(store.isReplaying)
        XCTAssertEqual(store.greeting?.figure, heroes[0].cast)
        store.greet()
        XCTAssertNil(store.greeting)
        XCTAssertEqual(store.guild.heroes, heroes)
        store.wish("pell")
        XCTAssertEqual(store.guild.calls.wish, "pell")
        store.wish(nil)
        XCTAssertNil(store.guild.calls.wish)
    }

    func testPickingTheCompanyByHandKeepsIt() {
        let store = store()
        store.callAll()
        XCTAssertEqual(store.guild.company.count, 4)
        XCTAssertTrue(store.guild.steward.composes)
        store.rest("pell")
        XCTAssertFalse(store.guild.company.contains("pell"))
        XCTAssertFalse(store.guild.steward.composes)
        store.composeForMe()
        XCTAssertEqual(store.guild.company.count, 4)
        XCTAssertTrue(store.guild.steward.composes)
    }

    func testReforgingOffersTwoAndKeepsTheOther() {
        let store = store()
        for _ in 0..<400 where !store.guild.heroes.contains(where: { $0.gear.values.contains { $0.affixes.count >= 2 } }) { _ = store.step(max(1, store.guild.delve.cost), rooms: 1) }
        let item = store.guild.heroes.flatMap { $0.gear.values }.first { $0.affixes.count >= 2 }!
        guard store.guild.essence >= Forge.reforgeCost(item) else { return }
        let essence = store.guild.essence
        let options = store.reforge(item.id, affix: 0)
        XCTAssertEqual(options.count, 2)
        XCTAssertFalse(options.contains { $0.kind == item.affixes[1].kind }, "no property twice")
        XCTAssertLessThan(store.guild.essence, essence)
        store.settle(options[0], at: 0, of: item.id)
        XCTAssertEqual(store.guild.heroes.flatMap { $0.gear.values }.first { $0.id == item.id }?.affixes[0], options[0])
    }

    func testTheRecapTellsWhatWasMissed() {
        let store = store()
        store.watchOn()
        store.arrive()
        XCTAssertNil(store.recap)
        for _ in 0..<12 { _ = store.step(max(1, store.guild.delve.cost), rooms: 1) }
        store.arrive()
        XCTAssertEqual(store.recap?.rooms, 12)
        store.arrive()
        XCTAssertNil(store.recap, "told once")
    }

    func testARestoredSaveNeverPaysTodayTwice() throws {
        let store = store(), today = LocalUsageReader.todayKey()
        store.take(["claude": [today: 5_000_000]])
        let data = try store.exportData()
        try store.restore(data)
        let before = store.save.ledger
        store.take(["claude": [today: 5_000_000]])
        XCTAssertEqual(store.save.ledger.tools, before.tools)
        XCTAssertThrowsError(try store.restore(Data("{}".utf8)))
        XCTAssertTrue(store.isFounded)
    }

    func testOneRiftADay() {
        let store = store()
        XCTAssertFalse(store.canEnterRift, "too early")
        for _ in 0..<260 where store.guild.bestEver < Rift.opensAt { _ = store.step(max(1, store.guild.delve.cost), rooms: 1) }
        guard store.guild.bestEver >= Rift.opensAt else { return XCTFail("never got there") }
        store.enterRift()
        XCTAssertNotNil(store.guild.rift.run)
        store.leaveRift()
        XCTAssertFalse(store.canEnterRift)
    }
}

@MainActor
final class WordingTests: XCTestCase {
    private func each(_ check: (Language) -> Void) {
        let before = Lang.current
        for language in Language.allCases {
            Lang.current = language
            check(language)
        }
        Lang.current = before
    }

    func testNumbers() {
        each { language in
            XCTAssertEqual(Numbers.short(999), "999")
            XCTAssertEqual(Numbers.short(1250), language == .fr ? "1,25K" : "1.25K")
            XCTAssertEqual(Numbers.short(34_560), language == .fr ? "34,5K" : "34.5K")
            XCTAssertEqual(Numbers.short(2_500_000_000), language == .fr ? "2,5Md" : "2.5B")
            XCTAssertFalse(Numbers.short(1e80).isEmpty)
            XCTAssertEqual(Numbers.short(.infinity), "∞")
        }
        XCTAssertEqual([1, 4, 9, 14, 40].map(Item.roman), ["I", "IV", "IX", "XIV", "XL"])
    }

    /// Every entry says what happened in its title alone, and its details hold no hole.
    func testTheJournalReads() {
        let state = Sample.walk(Sample.guild(2), rooms: 400)
        each { _ in
            for entry in state.journal {
                let title = LogText.title(entry), detail = LogText.detail(entry, guild: state)
                XCTAssertFalse(title.isEmpty)
                XCTAssertLessThan(title.count, 32, title)
                XCTAssertFalse(detail.contains("{hero}") || detail.contains("Optional") || detail.contains("()"), detail)
            }
        }
    }

    /// Every word that can be asked about has an answer, in every language.
    func testEveryWordIsExplained() {
        each { _ in
            for topic in Topic.allCases {
                XCTAssertGreaterThan(topic.what.count, 40, topic.rawValue)
                for text in [topic.title, topic.what] + topic.how {
                    XCTAssertFalse(text.isEmpty)
                    XCTAssertFalse(text.contains("\u{2014}") || text.contains("\u{2013}") || text.contains("«"), text)
                }
                if let picture = topic.picture { XCTAssertNotNil(Art.image(picture), picture) }
            }
            for route in Route.all {
                let facts = route.facts
                XCTAssertFalse(facts.isEmpty, "\(route.id) changes nothing the player can read")
                XCTAssertFalse(facts.contains { $0.text.contains("de a") || $0.text.contains("de é") }, "\(facts)")
                XCTAssertEqual(facts.map(\.isGood), facts.map(\.isGood).sorted { $0 && !$1 }, "what is good comes first")
            }
        }
    }

    func testNewsSayWhatHappenedOrNothing() {
        let guild = Sample.guild()
        each { _ in
            XCTAssertNotNil(Messenger.news(.boss("landlord"), guild: guild))
            XCTAssertNotNil(Messenger.news(.variant("cheeseRat", .gilded), guild: guild))
            XCTAssertNotNil(Messenger.news(.rareMonster("cheeseRat"), guild: guild))
            XCTAssertNil(Messenger.news(.fork, guild: guild), "a fork comes every few floors: the panel is enough")
            XCTAssertNil(Messenger.news(.flame(.plain), guild: guild))
        }
    }

    /// Under its new name, the game takes over what it had under the old one, once, and leaves the old folder as it was.
    func testTheFormerNameIsTakenOver() throws {
        let files = FileManager.default, root = files.temporaryDirectory.appendingPathComponent("former-\(UUID().uuidString)", isDirectory: true)
        defer { try? files.removeItem(at: root) }
        let old = root.appendingPathComponent("old"), new = root.appendingPathComponent("new"), agents = root.appendingPathComponent("agents")
        XCTAssertFalse(try FormerName.inherit(from: old, to: new), "nothing to take over")
        try files.createDirectory(at: old.appendingPathComponent("Backups"), withIntermediateDirectories: true)
        let game = Save(guild: Sample.guild())
        try SaveFile.encode(game).write(to: old.appendingPathComponent("guild.json"))
        try Data("{}".utf8).write(to: old.appendingPathComponent("usage-cache.json"))
        try Data("copy".utf8).write(to: old.appendingPathComponent("Backups/guild-1.json"))
        XCTAssertTrue(try FormerName.inherit(from: old, to: new))
        XCTAssertEqual(try SaveFile.decode(Data(contentsOf: new.appendingPathComponent("guild.json"))).guild, game.guild)
        XCTAssertTrue(files.fileExists(atPath: new.appendingPathComponent("Backups/guild-1.json").path))
        XCTAssertTrue(files.fileExists(atPath: new.appendingPathComponent("usage-cache.json").path))
        XCTAssertTrue(files.fileExists(atPath: old.appendingPathComponent("guild.json").path))
        // From then on the guild lives here: the old one never comes back over it.
        try Data("mine".utf8).write(to: new.appendingPathComponent("guild.json"))
        XCTAssertFalse(try FormerName.inherit(from: old, to: new))
        XCTAssertEqual(try Data(contentsOf: new.appendingPathComponent("guild.json")), Data("mine".utf8))

        let domain = "herotokenbar.former.tests", defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defaults.removePersistentDomain(forName: domain)
        defer { defaults.removePersistentDomain(forName: domain) }
        defaults.set("both", forKey: "menuText")
        FormerName.inherit(["language": "fr", "menuText": "none", "tellsFinds": false], into: defaults, domain: domain)
        XCTAssertEqual(defaults.string(forKey: "language"), "fr")
        XCTAssertEqual(defaults.string(forKey: "menuText"), "both", "what was set here stays")
        XCTAssertFalse(defaults.bool(forKey: "tellsFinds"))
        FormerName.inherit(["tellsFights": false], into: defaults, domain: domain)
        XCTAssertNil(defaults.object(forKey: "tellsFights"), "once only")

        try FormerName.moveAgent(in: agents, executable: "/new")
        XCTAssertFalse(LoginItem.isEnabled(in: agents), "it did not open at login, it still does not")
        try files.createDirectory(at: agents, withIntermediateDirectories: true)
        try Data().write(to: agents.appendingPathComponent(FormerName.agent))
        try FormerName.moveAgent(in: agents, executable: "/new")
        XCTAssertTrue(LoginItem.isEnabled(in: agents))
        XCTAssertFalse(files.fileExists(atPath: agents.appendingPathComponent(FormerName.agent).path))
    }

    func testTheLoginAgent() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("agents-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        XCTAssertFalse(LoginItem.isEnabled(in: folder))
        try LoginItem.setEnabled(true, in: folder, executable: "/Applications/HeroTokenBar.app/Contents/MacOS/HeroTokenBar")
        XCTAssertTrue(LoginItem.isEnabled(in: folder))
        try LoginItem.setEnabled(false, in: folder)
        XCTAssertFalse(LoginItem.isEnabled(in: folder))
    }
}

final class ChangelogTests: XCTestCase {
    func testTheLatestVersionIsToldInEveryLanguage() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let version = try String(contentsOf: root.appendingPathComponent("VERSION"), encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
        XCTAssertEqual(Changelog.all.first?.version, version, "VERSION and the changelog go together")
        for entry in Changelog.all.flatMap(\.entries) {
            for language in Language.allCases {
                let text = entry.text.in(language)
                XCTAssertFalse(text.isEmpty)
                XCTAssertFalse(text.contains("\u{2014}") || text.contains("\u{2013}"), text)
            }
        }
        XCTAssertEqual(Changelog.all.map(\.date), Changelog.all.map(\.date).sorted(by: >))
    }
}
