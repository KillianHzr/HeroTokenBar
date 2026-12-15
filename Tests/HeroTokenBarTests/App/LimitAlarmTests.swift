import XCTest
@testable import HeroTokenBar

final class LimitAlarmTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_790_000_000)

    private func group(_ used: Double, week: Double = 10, problem: LimitProblem? = nil, account: String? = nil) -> LimitGroup {
        LimitGroup(id: "claude", tool: "claude_code", account: account, windows: [LimitWindow(id: "5h", kind: .session, used: used, reset: now.addingTimeInterval(5400), span: 18000), LimitWindow(id: "7d", kind: .week, used: week, reset: nil, span: 604_800)], updated: now, problem: problem)
    }

    /// Once nearly full, once about to close, and again only after it started over.
    func testEachStepIsToldOnce() {
        var alarm = LimitAlarm()
        XCTAssertTrue(alarm.look(at: [group(79)]).isEmpty)
        XCTAssertEqual(alarm.look(at: [group(81)]).map(\.isLast), [false])
        XCTAssertTrue(alarm.look(at: [group(88)]).isEmpty)
        XCTAssertEqual(alarm.look(at: [group(96)]).map(\.isLast), [true])
        XCTAssertTrue(alarm.look(at: [group(85)]).isEmpty, "a step back is not news")
        XCTAssertTrue(alarm.look(at: [group(2)]).isEmpty)
        XCTAssertEqual(alarm.look(at: [group(97)]).map(\.isLast), [true], "straight to the last one")
    }

    func testTheFullestSpeaksFirstAndOldValuesKeepQuiet() {
        var alarm = LimitAlarm()
        XCTAssertTrue(alarm.look(at: [group(99, problem: .unreachable)]).isEmpty)
        XCTAssertEqual(alarm.look(at: [group(83, week: 97)]).map(\.window.id), ["7d", "5h"])
    }

    func testItIsRememberedBetweenTwoLaunches() throws {
        var alarm = LimitAlarm()
        _ = alarm.look(at: [group(90)])
        var later = try JSONDecoder().decode(LimitAlarm.self, from: JSONEncoder().encode(alarm))
        XCTAssertTrue(later.look(at: [group(91)]).isEmpty)
    }

    @MainActor func testTheNewsSayWhoseAndWhen() {
        let before = Lang.current
        defer { Lang.current = before }
        Lang.current = .en
        let alert = LimitAlarm.Alert(group: group(82, account: "Corp"), window: group(82).windows[0], isLast: false), news = Messenger.news(alert, tool: "Claude Code", now: now)
        XCTAssertEqual(news.title, "Claude Code, Corp: 82% used")
        XCTAssertEqual(news.body, "5 hours at 82%. It starts again in 1h 30m.")
    }

    /// A folder added by hand comes first, next to what the shell exports; nothing at all stays nothing.
    func testFoldersAddedByHandCount() throws {
        let name = "herotokenbar.tests.folders", defaults = try XCTUnwrap(UserDefaults(suiteName: name)), folder = FileManager.default.temporaryDirectory.appendingPathComponent("claude-\(UUID().uuidString)", isDirectory: true)
        defaults.removePersistentDomain(forName: name)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: folder)
        }
        XCTAssertNil(ClaudeAccountRoots.configured(shell: nil, defaults: defaults))
        XCTAssertEqual(ClaudeAccountRoots.configured(shell: "/elsewhere", defaults: defaults), "/elsewhere")
        defaults.set(folder.path, forKey: ClaudeAccountRoots.addedKey)
        XCTAssertEqual(ClaudeAccountRoots.configured(shell: "/elsewhere", defaults: defaults), folder.path + "\n/elsewhere")
        XCTAssertEqual(ClaudeAccountRoots.added(defaults: defaults).map(\.lastPathComponent), [folder.lastPathComponent])
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("nobody-\(UUID().uuidString)")
        XCTAssertEqual(ClaudeAccountRoots.signedIn(home: home, configDirValue: ClaudeAccountRoots.configured(shell: nil, defaults: defaults)).map(\.lastPathComponent), [folder.lastPathComponent])
    }
}

/// The account the first page and the menu bar follow.
final class TrackedAccountTests: XCTestCase {
    private func group(_ id: String, _ used: Double) -> LimitGroup {
        LimitGroup(id: id, tool: "claude_code", account: id, windows: [LimitWindow(id: "5h", kind: .session, used: used)], updated: Date(), problem: nil)
    }

    @MainActor func testTheLastUsedWinsThenTheFullest() {
        let groups = [group("claude_code", 20), group("claude_code.work", 70)]
        XCTAssertEqual(LimitCard.tracked(groups, ClaudeShares())?.id, "claude_code.work", "nothing known: the fullest")
        let now = Date()
        XCTAssertEqual(LimitCard.tracked(groups, ClaudeShares(lastPrompt: ["claude_code": now, "claude_code.work": now.addingTimeInterval(-60)]))?.id, "claude_code")
        XCTAssertEqual(LimitCard.tracked(groups, ClaudeShares(lastPrompt: ["claude_code.gone": now]))?.id, "claude_code.work", "an account without limits is not followed")
        XCTAssertNil(LimitCard.tracked([], ClaudeShares()))
    }
}

/// Spans as each language writes them: French "1 h 30" with spaces that never break, English "1h 30m".
final class DurationWordsTests: XCTestCase {
    @MainActor func testDurations() {
        let before = Lang.current
        defer { Lang.current = before }
        Lang.current = .fr
        XCTAssertEqual(Numbers.duration(5400), "1\u{00A0}h\u{00A0}30")
        XCTAssertEqual(Numbers.duration(97_200), "1\u{00A0}j\u{00A0}3\u{00A0}h")
        XCTAssertEqual(Numbers.percent(81), "81\u{00A0}%")
        Lang.current = .en
        XCTAssertEqual(Numbers.duration(5400), "1h 30m")
        XCTAssertEqual(Numbers.duration(97_200), "1d 3h")
        XCTAssertEqual(Numbers.duration(1800), "30m")
    }
}
