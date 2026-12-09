import XCTest
@testable import HeroTokenBar

/// The split of Claude Code's tokens between accounts, as Tokedex tests it.
private func entry(_ id: String, session: String?, at date: Date, tokens: Int, day: String,
                   model: String = "claude-sonnet-4-6") -> LocalUsageReader.Entry {
    var e = LocalUsageReader.Entry(id: id, date: date, localDay: day, model: model,
                                   input: tokens, output: 0, cacheWrite: 0, cacheRead: 0)
    e.sessionID = session
    return e
}

final class ClaudePromptHistoryTests: XCTestCase {
    func testPromptsAreGroupedBySessionAndSorted() {
        let text = """
        {"display":"b","timestamp":1790000060000,"sessionId":"s1","project":"/p"}
        {"display":"a","timestamp":1790000000000,"sessionId":"s1","project":"/p"}
        {"display":"c","timestamp":"2026-09-16T10:00:00Z","sessionId":"s2"}
        {"display":"old line without a session","timestamp":1790000000000}
        {"display":"bad timestamp","timestamp":0,"sessionId":"s3"}
        not json
        """
        let prompts = ClaudePromptHistory.parse(text)
        XCTAssertEqual(Set(prompts.keys), ["s1", "s2"])
        XCTAssertEqual(prompts["s1"], [Date(timeIntervalSince1970: 1_790_000_000), Date(timeIntervalSince1970: 1_790_000_060)])
        XCTAssertEqual(prompts["s2"]?.count, 1)
    }

    func testTheHistoryIsReadAgainOnlyForItsNewLines() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("herotokenbar-prompts-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("history.jsonl")
        let stamp = Date(timeIntervalSince1970: 1_790_000_000)
        func line(_ session: String, _ seconds: Int = 1_790_000_000) -> String {
            #"{"timestamp":"# + "\(seconds)000" + #","sessionId":""# + session + #""}"# + "\n"
        }
        func write(_ text: String) throws {
            try Data(text.utf8).write(to: file)
            try FileManager.default.setAttributes([.modificationDate: stamp], ofItemAtPath: file.path)
        }
        func sessions() -> [String] { ClaudePromptHistory.prompts(configDir: folder).keys.sorted() }

        XCTAssertEqual(sessions(), [], "no history, no prompts")
        try write(line("s1"))
        XCTAssertEqual(sessions(), ["s1"])
        try write(line("s9"))
        XCTAssertEqual(sessions(), ["s1"])
        try write(line("s9") + line("s22") + line("s1", 1_789_999_000))
        XCTAssertEqual(sessions(), ["s1", "s22"])
        XCTAssertEqual(ClaudePromptHistory.prompts(configDir: folder)["s1"],
                       [Date(timeIntervalSince1970: 1_789_999_000), stamp], "merged prompts stay sorted")
        let complete = line("s9") + line("s22") + line("s1", 1_789_999_000)
        let partial = line("s3")
        try write(complete + partial.dropLast(5))
        XCTAssertEqual(sessions(), ["s1", "s22"])
        try write(complete + partial)
        XCTAssertEqual(sessions(), ["s1", "s22", "s3"])
        try write(line("s4"))
        XCTAssertEqual(sessions(), ["s4"])
        try write(#"{"display":"a longer first prompt","timestamp":1790000000000,"sessionId":"s5"}"# + "\n")
        XCTAssertEqual(sessions(), ["s5"])
    }

    func testNoHistoryIsReadOutsideTheApp() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("herotokenbar-prompts-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data(#"{"timestamp":1790000000000,"sessionId":"s1"}"#.utf8 + [0x0A])
            .write(to: folder.appendingPathComponent("history.jsonl"))
        XCTAssertEqual(ClaudePromptHistory.installedPrompts(configDir: folder, isBundledApp: false), [:])
        XCTAssertEqual(ClaudePromptHistory.installedPrompts(configDir: folder, isBundledApp: true).keys.sorted(), ["s1"])
    }

}

final class ClaudeAccountUsageAttributionTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_790_000_000)
    private func at(_ minutes: Double) -> Date { t0.addingTimeInterval(minutes * 60) }

    private var accounts: [ClaudeAccountUsageAttribution.Account] {
        [.init(id: "default", prompts: ["work": [at(0)], "resumed": [at(0), at(10)], "tie": [at(5)],
                                        "pingpong": [at(0), at(40)]]),
         .init(id: "personal", prompts: ["mine": [at(0)], "resumed": [at(20), at(30)], "tie": [at(5)],
                                      "pingpong": [at(20)]])]
    }

    private func owner(_ session: String, _ minutes: Double) -> String? {
        ClaudeAccountUsageAttribution.owner(session: session, at: at(minutes), accounts: accounts)
    }

    func testASessionBelongsToItsOnlyLogin() {
        XCTAssertEqual(owner("work", 3), "default")
        XCTAssertEqual(owner("mine", 3), "personal")
        XCTAssertNil(owner("unknown", 3))
    }

    func testAResumedSessionChangesOwnerAtTheFirstPromptOfTheOtherLogin() {
        XCTAssertEqual(owner("resumed", 15), "default")
        XCTAssertEqual(owner("resumed", 20), "personal", "a prompt and its turn share the minute")
        XCTAssertEqual(owner("resumed", 45), "personal")
        XCTAssertEqual(owner("pingpong", 30), "personal")
        XCTAssertEqual(owner("pingpong", 45), "default", "back on the first login: its latest prompt wins")
    }

    func testForkedTurnStaysWithOriginalAccountRegardlessOfScanOrder() {
        let forkAccounts = [
            ClaudeAccountUsageAttribution.Account(id: "original", prompts: ["source-session": [at(0)]]),
            ClaudeAccountUsageAttribution.Account(id: "fork", prompts: ["fork-session": [at(10)]]),
        ]
        let source = entry("same-turn", session: "source-session", at: at(5), tokens: 100,
                           day: "2026-09-17")
        let replay = entry("same-turn", session: "fork-session", at: at(15), tokens: 100,
                           day: "2026-09-17")

        for scanned in [[source, replay], [replay, source]] {
            let deduped = LocalUsageReader.dedupKeepMax(scanned)
            let result = ClaudeAccountUsageAttribution.usage(
                entries: deduped, accounts: forkAccounts, now: at(20),
                todayKey: "2026-09-17", monthStartKey: "2026-09-01")

            XCTAssertEqual(deduped.count, 1, "the replayed turn is counted once")
            XCTAssertEqual(deduped[0].date, at(5), "the original turn time survives a later replay envelope")
            XCTAssertEqual(deduped[0].claudeSessionIDs, ["fork-session", "source-session"])
            XCTAssertEqual(result.byAccount["original"]?.todayTokens, 100,
                           "a future prompt in the fork cannot claim a historical turn")
            XCTAssertNil(result.byAccount["fork"])
            XCTAssertEqual(result.unattributed.todayTokens, 0)
        }
    }

    func testEdgeCasesStayDeterministic() {
        XCTAssertEqual(owner("resumed", -1), "default", "before any prompt: the login that started the session")
        XCTAssertEqual(owner("tie", 6), "default", "equal prompt times: the first account in order")
    }

    func testTotalsPerAccountTodayAndThisMonth() {
        let entries = [
            entry("1", session: "work", at: at(1), tokens: 100, day: "2026-09-17"),
            entry("2", session: "work", at: at(1), tokens: 40, day: "2026-09-02"),
            entry("3", session: "resumed", at: at(25), tokens: 7, day: "2026-09-17"),
            entry("4", session: "unknown", at: at(1), tokens: 5, day: "2026-09-17"),
            entry("5", session: nil, at: at(1), tokens: 3, day: "2026-09-10"),
            entry("6", session: "work", at: at(1), tokens: 1_000, day: "2026-08-31"),
        ]
        let result = ClaudeAccountUsageAttribution.usage(
            entries: entries, accounts: accounts, now: at(30), todayKey: "2026-09-17", monthStartKey: "2026-09-01")

        XCTAssertEqual(result.byAccount["default"]?.todayTokens, 100)
        XCTAssertEqual(result.byAccount["default"]?.monthTokens, 140, "last month's turns are left out")
        XCTAssertEqual(result.byAccount["personal"]?.todayTokens, 7)
        XCTAssertEqual(result.unattributed.todayTokens, 5)
        XCTAssertEqual(result.unattributed.monthTokens, 8)
        XCTAssertEqual(Set(result.byAccount.keys), ["default", "personal"])
        XCTAssertGreaterThan(result.byAccount["default"]?.monthCost.amount ?? 0, 0, "priced like the header totals")
        XCTAssertTrue(result.byAccount["default"]?.monthCost.coverage.estimated ?? false)

        let allKnown = ClaudeAccountUsageAttribution.usage(
            entries: [entries[0]], accounts: accounts, now: at(30), todayKey: "2026-09-17", monthStartKey: "2026-09-01")
        XCTAssertEqual(allKnown.unattributed, ClaudeAccountUsage(), "nothing unattributed: an empty total")
    }

    func testEachAccountGetsItsOwnActiveBlock() {
        let entries = [
            entry("1", session: "work", at: at(1), tokens: 100, day: "2026-09-17"),
            entry("2", session: "work", at: at(-240), tokens: 40, day: "2026-08-31"),
            entry("3", session: "resumed", at: at(25), tokens: 7, day: "2026-09-17"),
            entry("4", session: "unknown", at: at(1), tokens: 5, day: "2026-09-17"),
            entry("5", session: "work", at: at(-400), tokens: 1_000, day: "2026-09-17"),
        ]
        let result = ClaudeAccountUsageAttribution.usage(
            entries: entries, accounts: accounts, now: at(30), todayKey: "2026-09-17", monthStartKey: "2026-09-01")
        XCTAssertEqual(result.activeBlocks["default"]?.totalTokens, 140,
                       "a block started last month still counts; older turns do not")
        XCTAssertEqual(result.activeBlocks["personal"]?.totalTokens, 7)
        XCTAssertEqual(Set(result.activeBlocks.keys), ["default", "personal"], "unattributed turns have no block")

        let later = ClaudeAccountUsageAttribution.usage(
            entries: entries, accounts: accounts, now: at(600), todayKey: "2026-09-17", monthStartKey: "2026-09-01")
        XCTAssertTrue(later.activeBlocks.isEmpty)
    }
    func testABlockFollowsTheAccountsOfficialWindow() throws {
        let entries = [
            entry("1", session: "work", at: at(1), tokens: 100, day: "2026-09-17"),
            entry("2", session: "work", at: at(-240), tokens: 40, day: "2026-08-31"),
            entry("3", session: "resumed", at: at(25), tokens: 7, day: "2026-09-17"),
        ]
        let reset = at(120)
        let result = ClaudeAccountUsageAttribution.usage(
            entries: entries, accounts: accounts, now: at(30), todayKey: "2026-09-17", monthStartKey: "2026-09-01",
            fiveHourWindows: ["default": .running(reset: reset), "personal": .notStarted])
        let block = try XCTUnwrap(result.activeBlocks["default"])
        XCTAssertEqual(block.totalTokens, 100)
        XCTAssertEqual(try XCTUnwrap(block.endDate).timeIntervalSince(reset), 0, accuracy: 1)
        XCTAssertNil(result.activeBlocks["personal"], "no session runs: its turns belong to a finished window")
        XCTAssertEqual(result.byAccount["personal"]?.todayTokens, 7, "the usage totals do not change")

        let ended = ClaudeAccountUsageAttribution.usage(
            entries: entries, accounts: accounts, now: at(30), todayKey: "2026-09-17", monthStartKey: "2026-09-01",
            fiveHourWindows: ["default": .running(reset: at(30))])
        XCTAssertNil(ended.activeBlocks["default"], "a reset already reached ends the window")
        XCTAssertEqual(ended.activeBlocks["personal"]?.totalTokens, 7, "no official window: the rolling block")

        let outside = ClaudeAccountUsageAttribution.usage(
            entries: [entries[1]], accounts: accounts, now: at(30), todayKey: "2026-09-17", monthStartKey: "2026-09-01",
            fiveHourWindows: ["default": .running(reset: reset)])
        XCTAssertNil(outside.activeBlocks["default"], "no turn inside the official window")
    }

    func testTotalsAddUp() {
        var total = ClaudeAccountUsage(todayTokens: 1, todayCost: UsageCost(amount: 0.5, coverage: .source),
                                       monthTokens: 10, monthCost: UsageCost(amount: 2, coverage: .source))
        total.add(ClaudeAccountUsage(todayTokens: 2, todayCost: UsageCost(amount: 0.25, coverage: .source),
                                     monthTokens: 20, monthCost: UsageCost(amount: 1, coverage: .source)))
        XCTAssertEqual(total.todayTokens, 3)
        XCTAssertEqual(total.todayCost.amount, 0.75)
        XCTAssertEqual(total.monthTokens, 30)
        XCTAssertEqual(total.monthCost.amount, 3)
    }
}
