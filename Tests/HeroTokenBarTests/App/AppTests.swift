import HeroRules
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
        save.account = Play.found(name: "Test", starter: Play.starters[0], seed: 7, now: Date(timeIntervalSince1970: 1_796_600_000))
        save.ledger = TokenLedger(since: "2026-12-07")
        save.savedAt = Date(timeIntervalSince1970: 1_796_600_000)
        return save
    }

    func testASaveComesBackWhole() throws {
        let file = SaveFile(folder: folder)
        try file.write(save)
        XCTAssertEqual(try file.load(), save)
    }

    /// A field a newer build added takes its starting value: an older save still opens.
    func testAnOlderSaveStillOpens() throws {
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: SaveFile.encode(save)) as? [String: Any])
        var account = try XCTUnwrap(json["account"] as? [String: Any])
        account["market"] = nil
        account["programme"] = nil
        json["account"] = account
        let decoded = try SaveFile.decode(JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(decoded.account.heroes, save.account.heroes)
        XCTAssertEqual(decoded.account.programme, Programme())
    }

    func testRubbishIsRefused() {
        XCTAssertThrowsError(try SaveFile.decode(Data("nonsense".utf8)))
        XCTAssertThrowsError(try SaveFile.decode(Data("{\"guild\": {}}".utf8)), "a 2.x guild is not an account")
    }

    func testOneCopyADayAndOnlyTheLastOnes() throws {
        let file = SaveFile(folder: folder)
        try file.write(save)
        for day in 1...14 { file.backUp(day: String(format: "2026-12-%02d", day)) }
        file.backUp(day: "2026-12-14")
        XCTAssertEqual(file.copies().count, SaveFile.backupsKept)
        XCTAssertEqual(file.copies().first?.lastPathComponent, "account-2026-12-14.json")
    }

    @MainActor
    func testAnUnreadableSaveIsSetAside() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("broken".utf8).write(to: SaveFile(folder: folder).url)
        let store = AccountStore(file: SaveFile(folder: folder))
        XCTAssertTrue(store.loadFailed)
        XCTAssertFalse(store.isFounded)
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        XCTAssertTrue(names.contains { $0.hasPrefix("account-unreadable-") })
    }

    /// The 2.x guild stays as it was; the new game starts from nothing.
    @MainActor
    func testTheGameBeforeIsLeftAlone() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let former = #"{"guild": {"heroes": [{"cast": "pell"}, {"cast": "odwin"}]}}"#
        try Data(former.utf8).write(to: SaveFile(folder: folder).former)
        let store = AccountStore(file: SaveFile(folder: folder))
        XCTAssertFalse(store.isFounded)
        store.found(name: "Again", starter: Play.starters[1])
        XCTAssertEqual(store.account.heroes.count, 4, "the starter and three companions, nothing more")
        XCTAssertEqual(try Data(contentsOf: SaveFile(folder: folder).former), Data(former.utf8), "the old guild is never touched")
    }
}

@MainActor
final class AccountStoreTests: XCTestCase {
    func testFounding() {
        let store = AccountStore(file: nil)
        XCTAssertFalse(store.isFounded)
        store.found(name: "  ", starter: Play.starters[2])
        XCTAssertTrue(store.isFounded)
        XCTAssertFalse(store.account.name.isEmpty)
        XCTAssertTrue(store.account.heroes.contains { $0.kind == Play.starters[2] })
        XCTAssertEqual(store.account.team(.campaign(.first)).count, 4)
    }

    /// Tokens become energy, and the steward spends it on battles at once.
    func testTokensBecomeBattles() {
        var now = Date(timeIntervalSince1970: 1_796_600_000)
        let store = AccountStore(file: nil, clock: { now })
        store.found(name: "Burn", starter: Play.starters[0])
        let day = LocalUsageReader.todayKey(), before = store.account.tally["battles.campaign"] ?? 0
        store.take(["codex": [day: 1_000]])
        now += 60
        let fresh = store.take(["codex": [day: 60_000_000]])
        XCTAssertEqual(fresh["codex"], 59_999_000)
        XCTAssertNotNil(store.lastBurn)
        XCTAssertGreaterThan(store.account.tally["battles.campaign"] ?? 0, before)
        XCTAssertFalse(store.battles.isEmpty)
        XCTAssertFalse(store.save.deeds.isEmpty, "what the tokens did is kept by day")
    }

    func testSummonsAreGreeted() {
        let store = AccountStore(file: nil)
        store.found(name: "Call", starter: Play.starters[0])
        let shards = Int(store.account.wallet[.shard(.ancient)])
        let called = store.summon(.ancient, times: shards)
        XCTAssertEqual(called.count, shards)
        XCTAssertEqual(store.arrivals.count, shards)
        store.greet()
        XCTAssertEqual(store.arrivals.count, shards - 1)
        store.greetAll()
        XCTAssertTrue(store.arrivals.isEmpty)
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
            }
        }
    }

    func testNewsSayWhatHappenedOrNothing() {
        let legend = Roster.of(.legendary)[0].id
        each { _ in
            XCTAssertNotNil(Messenger.news(Entry(id: 0, date: Date(), kind: .summoned(legend, .ancient))))
            XCTAssertNotNil(Messenger.news(Entry(id: 1, date: Date(), kind: .ranked(legend, stars: 5))))
            XCTAssertNil(Messenger.news(Entry(id: 2, date: Date(), kind: .battle(venue: "campaign", won: true, stars: 3))), "battles come every minute: the panel is enough")
        }
    }

    /// Under its new name, the game takes over what it had under the old one, once, and leaves the old folder as it was.
    func testTheFormerNameIsTakenOver() throws {
        let files = FileManager.default, root = files.temporaryDirectory.appendingPathComponent("former-\(UUID().uuidString)", isDirectory: true)
        defer { try? files.removeItem(at: root) }
        let old = root.appendingPathComponent("old"), new = root.appendingPathComponent("new"), agents = root.appendingPathComponent("agents")
        XCTAssertFalse(try FormerName.inherit(from: old, to: new), "nothing to take over")
        try files.createDirectory(at: old.appendingPathComponent("Backups"), withIntermediateDirectories: true)
        let game = Data(#"{"guild": {"heroes": []}}"#.utf8)
        try game.write(to: old.appendingPathComponent("guild.json"))
        try Data("{}".utf8).write(to: old.appendingPathComponent("usage-cache.json"))
        try Data("copy".utf8).write(to: old.appendingPathComponent("Backups/guild-1.json"))
        XCTAssertTrue(try FormerName.inherit(from: old, to: new))
        XCTAssertEqual(try Data(contentsOf: new.appendingPathComponent("guild.json")), game)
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
        XCTAssertNil(LoginItem.agent(executable: "/x")["KeepAlive"], "a quit or a crash never brings it back")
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
