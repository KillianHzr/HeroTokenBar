import XCTest
@testable import HeroTokenBar

// MARK: Tools that answer what they are told

/// Scripted answers, the last one repeated, for the tools without a prompt.
private final class Scripted<Answer: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var results: [Result<Answer?, LimitsError>]
    private var count = 0
    var reads: Int { lock.withLock { count } }

    init(_ results: Result<Answer?, LimitsError>...) { self.results = results }

    func next() throws -> Answer? {
        try lock.withLock {
            count += 1
            return results.count > 1 ? results.removeFirst() : results[0]
        }.get()
    }
}

extension Scripted: CodexLimitsProviding where Answer == CodexRateLimitStatus { func fetch() async throws -> CodexRateLimitStatus? { try next() } }
extension Scripted: CursorLimitsProviding where Answer == CursorRateLimitStatus { func fetch() async throws -> CursorRateLimitStatus? { try next() } }
extension Scripted: GrokLimitsProviding where Answer == GrokCreditStatus { func fetch() async throws -> GrokCreditStatus? { try next() } }
extension Scripted: OpenCodeGoLimitsProviding where Answer == OpenCodeGoRateLimitStatus { func fetch() async throws -> OpenCodeGoRateLimitStatus? { try next() } }

private final class FakeAntigravity: AntigravityLimitsProviding, @unchecked Sendable {
    private let lock = NSLock()
    private var results: [Result<AntigravityRateLimitStatus, LimitsError>]
    private var flags: [Bool] = []
    let isHere: Bool
    var promptFlags: [Bool] { lock.withLock { flags } }

    init(isHere: Bool = true, _ results: Result<AntigravityRateLimitStatus, LimitsError>...) {
        self.isHere = isHere
        self.results = results
    }

    func isPresent() async -> Bool { isHere }

    func fetch(allowKeychainPrompt: Bool) async throws -> AntigravityRateLimitStatus {
        try lock.withLock {
            flags.append(allowKeychainPrompt)
            return results.count > 1 ? results.removeFirst() : results[0]
        }.get()
    }
}

/// Answers when the test says so.
private actor SlowClaude: ClaudeLimitsProviding {
    private var waiting: [CheckedContinuation<ClaudeLimitStatus, Never>] = []
    private(set) var calls = 0

    func fetch(allowKeychainPrompt: Bool) async throws -> ClaudeLimitStatus {
        calls += 1
        return await withCheckedContinuation { waiting.append($0) }
    }

    func answer(_ status: ClaudeLimitStatus) { if !waiting.isEmpty { waiting.removeFirst().resume(returning: status) } }

    func wait(calls count: Int) async throws {
        for _ in 0..<400 where calls < count { try await Task.sleep(for: .milliseconds(5)) }
        XCTAssertEqual(calls, count)
    }
}

private final class FakeKeys: SessionKeyManaging, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: SessionKeyCredential?
    private let listed: Result<[SessionKeyOrganization], LimitsError>

    init(_ stored: SessionKeyCredential? = nil, organizations: Result<[SessionKeyOrganization], LimitsError> = .success([])) {
        self.stored = stored
        listed = organizations
    }

    func credential() -> SessionKeyCredential? { lock.withLock { stored } }
    func organizations(sessionKey: String) async throws -> [SessionKeyOrganization] { try listed.get() }
    func save(key: String, organizationID: String?) throws { lock.withLock { stored = SessionKeyCredential(key: key, organizationID: organizationID) } }
    func clear() { lock.withLock { stored = nil } }
}

private let pastedKey = "sk-ant-sid01-" + String(repeating: "k", count: 40)
private let work = URL(fileURLWithPath: "/Users/example/.claude-work"), home = URL(fileURLWithPath: "/Users/example/.claude-home")

private func login(_ email: String, _ organization: String? = nil, id: String? = nil) -> SavedClaudeLogin {
    SavedClaudeLogin(identity: AccountIdentity(email: email, organizationName: organization, organizationID: id))
}

private func codex(_ used: Int) -> CodexRateLimitStatus {
    CodexRateLimitStatus(rateLimits: CodexRateLimitSnapshot(limitId: "codex", primary: CodexRateLimitWindow(usedPercent: used, windowDurationMins: 300)))
}

private func gemini(_ remaining: Double) -> AntigravityRateLimitStatus {
    AntigravityRateLimitStatus(groups: [AntigravityQuotaGroup(displayName: "Gemini Models", buckets: [AntigravityQuotaBucket(bucketId: "gemini-5h", remainingFraction: remaining)])])
}

private final class LoginBox: @unchecked Sendable { var logins = ClaudeLogins() }

/// What one Mac has: nothing, but for what a test puts there.
@MainActor
private final class Bench {
    var claude: any ClaudeLimitsProviding = ScriptedClaude(.failure(.keychainInteractionNotAllowed))
    var folders: [URL: any ClaudeLimitsProviding] = [:]
    private let box = LoginBox()
    var logins: ClaudeLogins { get { box.logins } set { box.logins = newValue } }
    var keys: [URL?: FakeKeys] = [:]
    var codex = Scripted<CodexRateLimitStatus>(.success(nil))
    var antigravity = FakeAntigravity(isHere: false, .failure(.keychainInteractionNotAllowed))
    var cursor = Scripted<CursorRateLimitStatus>(.success(nil))
    var openCodeGo = Scripted<OpenCodeGoRateLimitStatus>(.success(nil))
    var grok = Scripted<GrokCreditStatus>(.success(nil))
    var now = Date(timeIntervalSince1970: 1_790_000_000)
    var isAsleep = false
    var isWanted = true
    var timesAsked = 0
    private(set) var isTouched = false

    private var sources: LimitSources {
        isTouched = true
        let folders = folders, keys = keys, box = box, none = FakeKeys()
        return LimitSources(claude: claude, claudeFolder: { folders[$0] ?? ScriptedClaude(.failure(.keychainInteractionNotAllowed)) }, logins: { box.logins }, keys: { keys[$0] ?? none },
                            codex: codex, antigravity: antigravity, cursor: cursor, openCodeGo: openCodeGo, grok: grok)
    }

    func keeper() -> LimitKeeper { LimitKeeper(sources: self.sources, clock: { self.now }, displaysAsleep: { self.isAsleep }) }
}

@MainActor
final class LimitKeeperTests: XCTestCase {
    // MARK: Only when it is wanted

    func testNothingHappensWhenItIsNotWanted() async throws {
        let bench = Bench(), keeper = bench.keeper()
        keeper.start { bench.timesAsked += 1; return false }
        defer { keeper.stop() }
        for _ in 0..<400 where bench.timesAsked == 0 { try await Task.sleep(for: .milliseconds(5)) }
        await keeper.poll()
        await keeper.refresh(byHand: false)
        await keeper.refresh(byHand: true)
        XCTAssertGreaterThan(bench.timesAsked, 3)
        XCTAssertFalse(bench.isTouched, "the sources are not even made")
        XCTAssertEqual(keeper.groups, [])
        XCTAssertFalse(keeper.isReading)
    }

    func testStartingReadsAtOnce() async throws {
        let bench = Bench()
        bench.codex = Scripted(.success(codex(12)))
        let keeper = bench.keeper()
        keeper.start { true }
        defer { keeper.stop() }
        for _ in 0..<400 where keeper.groups.isEmpty { try await Task.sleep(for: .milliseconds(5)) }
        XCTAssertEqual(keeper.groups.map(\.tool), ["codex"])
    }

    func testAKeeperForPicturesNeverReads() async {
        let group = LimitGroup(id: "codex", tool: "codex", windows: [LimitWindow(id: "a", kind: .week, used: 3)], updated: .now)
        let keeper = LimitKeeper.showing([group], isReading: true)
        XCTAssertTrue(keeper.isReading)
        await keeper.refresh(byHand: true)
        await keeper.poll()
        XCTAssertEqual(keeper.groups, [group])
    }

    /// Turned off while a read waits on the network: what comes back is not shown.
    func testAnAnswerThatComesTooLateIsDropped() async throws {
        for forgets in [true, false] {
            let bench = Bench(), slow = SlowClaude()
            bench.claude = slow
            bench.codex = Scripted(.success(codex(12)))
            let keeper = bench.keeper()
            keeper.start { bench.isWanted }
            keeper.stop()
            try await slow.wait(calls: 1)
            XCTAssertTrue(keeper.isReading)
            if forgets { keeper.forget() } else { bench.isWanted = false }
            await slow.answer(claudeStatus(10))
            for _ in 0..<400 where keeper.isReading { try await Task.sleep(for: .milliseconds(5)) }
            XCTAssertEqual(keeper.groups, [])
            XCTAssertEqual(bench.codex.reads, 0, "and the next tools are not asked")
        }
    }

    func testForgettingClearsAndStartsAgain() async {
        let bench = Bench()
        bench.claude = ScriptedClaude(.success(claudeStatus(10)), .failure(.rateLimited(retryAfter: 600)))
        bench.codex = Scripted(.success(codex(0)))
        let keeper = bench.keeper()
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.groups.map(\.tool), ["claude_code", "codex"])
        await keeper.refresh(byHand: false)
        keeper.forget()
        XCTAssertEqual(keeper.groups, [])
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.groups.map(\.tool), ["codex"], "an idle Codex is read at once")
        XCTAssertEqual((bench.claude as? ScriptedClaude)?.promptFlags.count, 2, "what a server asked still holds")
    }

    // MARK: What is shown

    func testEveryToolInItsOrder() async {
        let bench = Bench()
        bench.claude = ScriptedClaude(.success(claudeStatus(10, email: "me@example.com")))
        bench.codex = Scripted(.success(codex(20)))
        bench.antigravity = FakeAntigravity(.success(gemini(0.7)))
        bench.cursor = Scripted(.success(CursorRateLimitStatus(planUsage: CursorPlanUsage(totalPercentUsed: 40))))
        bench.openCodeGo = Scripted(.success(OpenCodeGoRateLimitStatus(rolling: .init(percent: 50))))
        bench.grok = Scripted(.success(GrokCreditStatus(creditUsagePercent: 60)))
        let keeper = bench.keeper()
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.groups.map(\.tool), ["claude_code", "codex", "antigravity", "cursor", "opencode", "grok"])
        XCTAssertEqual(keeper.groups.map { $0.windows[0].used.rounded() }, [10, 20, 30, 40, 50, 60])
        XCTAssertTrue(Set(keeper.groups.map(\.tool)).isSubset(of: TokenMeter.allProviders.map(\.id)), "the same names as the tokens")
        XCTAssertTrue(keeper.groups.allSatisfy { $0.account == nil && $0.problem == nil && $0.updated == bench.now })
        XCTAssertFalse(keeper.isReading)
    }

    /// A tool that is not there, or that nobody is signed in to, is not a problem.
    func testNobodySignedInShowsNothing() async {
        let bench = Bench()
        bench.antigravity = FakeAntigravity(isHere: false, .success(gemini(0.5)))
        for tool in [LimitsError.httpStatus(0), .httpStatus(500)] {
            bench.codex = Scripted(.failure(tool))
            bench.cursor = Scripted(.failure(tool))
            let keeper = bench.keeper()
            await keeper.refresh(byHand: false)
            await keeper.refresh(byHand: true)
            XCTAssertEqual(keeper.groups, [])
        }
        XCTAssertEqual(bench.antigravity.promptFlags, [], "absent, its Keychain item is not looked for")
    }

    func testASignedInAccountSaysWhatItNeedsBeforeItsFirstAnswer() async {
        for (error, problem) in [(LimitsError.keychainInteractionNotAllowed, LimitProblem.needsPermission), (.keychainUnavailable(errSecUserCanceled), .needsPermission),
                                 (.credentialMissingAccountOAuth, .expired), (.keychainUnavailable(errSecItemNotFound), .expired), (.httpStatus(401), .expired),
                                 (.httpStatus(500), .unreachable)] {
            let bench = Bench()
            bench.logins.main = login("me@example.com")
            bench.claude = ScriptedClaude(.failure(error))
            let keeper = bench.keeper()
            await keeper.refresh(byHand: false)
            XCTAssertEqual(keeper.groups, [LimitGroup(id: "claude_code", tool: "claude_code", windows: [], updated: bench.now, problem: problem)], "\(error)")
        }
    }

    func testALoginRefusedIsShownEvenWithoutValues() async {
        let bench = Bench()
        bench.grok = Scripted(.failure(.httpStatus(401)), .failure(.httpStatus(0)), .success(nil))
        let keeper = bench.keeper()
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.groups.map(\.problem), [.expired])
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.groups.map(\.problem), [.expired], "still refused, whatever else goes wrong")
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.groups, [], "signed out")
    }

    func testTheLastValuesStayThroughAFailure() async {
        let bench = Bench(), read = bench.now
        bench.claude = ScriptedClaude(.success(claudeStatus(10)), .failure(.keychainInteractionNotAllowed), .success(claudeStatus(15)))
        bench.codex = Scripted(.success(codex(20)), .failure(.httpStatus(0)), .success(codex(25)))
        let keeper = bench.keeper()
        await keeper.refresh(byHand: false)
        bench.now += LimitKeeper.interval
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.groups.map { $0.windows[0].used }, [10, 20])
        XCTAssertEqual(keeper.groups.map(\.problem), [.needsPermission, .unreachable])
        XCTAssertEqual(keeper.groups.map(\.updated), [read, read], "dated from the last answer")
        bench.now += LimitKeeper.interval
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.groups.map { $0.windows[0].used }, [15, 25])
        XCTAssertEqual(keeper.groups.map(\.problem), [nil, nil])
    }

    /// Some servers keep telling of a window already over: the values kept follow the clock.
    func testAKeptWindowEnds() async {
        let bench = Bench()
        let reset = ISO8601DateFormatter().string(from: bench.now.addingTimeInterval(60))
        bench.openCodeGo = Scripted(.success(OpenCodeGoRateLimitStatus(rolling: .init(percent: 80, resetsAt: reset))), .failure(.httpStatus(0)))
        let keeper = bench.keeper()
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.groups.first?.windows.first?.used, 80)
        bench.now += 120
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.groups.first?.windows.first?.used, 0)
    }

    // MARK: The Keychain

    func testOnlyThePlayerRaisesAPrompt() async {
        let bench = Bench(), main = ScriptedClaude(.success(claudeStatus(10, email: "main@example.com"))), other = ScriptedClaude(.success(claudeStatus(20, email: "work@example.com")))
        bench.claude = main
        bench.folders = [work: other]
        bench.logins.folders = [.init(root: work)]
        bench.antigravity = FakeAntigravity(.success(gemini(0.5)))
        let keeper = bench.keeper()
        await keeper.poll()
        await keeper.refresh(byHand: false)
        XCTAssertEqual([main.promptFlags, other.promptFlags, bench.antigravity.promptFlags], Array(repeating: [false, false], count: 3))
        await keeper.refresh(byHand: true)
        XCTAssertEqual([main.promptFlags, other.promptFlags, bench.antigravity.promptFlags], Array(repeating: [false, false, true], count: 3))
        await keeper.refresh(byHand: true, tool: "antigravity")
        XCTAssertEqual(main.promptFlags.count, 3, "one tool only")
        XCTAssertEqual(bench.antigravity.promptFlags.count, 4)
    }

    /// Closing a prompt is an answer: nothing else asks after it.
    func testADeclinedPromptIsTheLast() async {
        for status in [errSecUserCanceled, errSecAuthFailed] {
            for isMain in [true, false] {
                let bench = Bench(), declined = ScriptedClaude(.failure(.keychainUnavailable(status))), next = ScriptedClaude(.failure(.keychainInteractionNotAllowed))
                bench.claude = isMain ? declined : ScriptedClaude(.success(claudeStatus(1)))
                bench.folders = isMain ? [work: next] : [work: declined, home: next]
                bench.logins.folders = isMain ? [.init(root: work)] : [.init(root: work), .init(root: home)]
                bench.antigravity = FakeAntigravity(.failure(.keychainInteractionNotAllowed))
                await bench.keeper().refresh(byHand: true)
                XCTAssertEqual(declined.promptFlags, [true])
                XCTAssertEqual(next.promptFlags, [false])
                XCTAssertEqual(bench.antigravity.promptFlags, [false])
            }
        }
    }

    /// Antigravity is here but nobody is signed in to it: once the Keychain said so, it is not asked for again.
    func testAnAntigravitySignedOutIsNotShown() async {
        let bench = Bench()
        bench.antigravity = FakeAntigravity(.failure(.keychainInteractionNotAllowed), .failure(.keychainUnavailable(errSecItemNotFound)),
                                            .failure(.keychainInteractionNotAllowed), .success(gemini(0.5)))
        let keeper = bench.keeper()
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.groups.map(\.problem), [.needsPermission])
        await keeper.refresh(byHand: true)
        XCTAssertEqual(keeper.groups, [])
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.groups, [])
        await keeper.refresh(byHand: true)
        XCTAssertEqual(keeper.groups.map(\.problem), [nil])
    }

    // MARK: Several Claude accounts

    func testEachAccountHasItsNameAndItsValues() async {
        let bench = Bench()
        bench.claude = ScriptedClaude(.success(claudeStatus(10)))
        bench.folders = [work: ScriptedClaude(.success(claudeStatus(20, email: "me@example.com", organization: "me@example.com's Organization"))), home: ScriptedClaude(.success(claudeStatus(30)))]
        bench.logins = ClaudeLogins(main: login("me@corp.example", "Corp"), folders: [.init(root: work, login: login("old@example.com")), .init(root: home)])
        let keeper = bench.keeper()
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.groups.map(\.account), ["Corp", "me@example.com", "/Users/example/.claude-home"], "the saved login names an answer without a name, never one that has its own")
        XCTAssertEqual(keeper.groups.map { $0.windows[0].used }, [10, 20, 30])
        XCTAssertEqual(keeper.groups.map(\.id), ["claude_code", "claude_code.dd1118a7", "claude_code.\(ClaudeAccountRoots.pathKey(for: home))"])
        XCTAssertEqual(Set(keeper.groups.map(\.tool)), ["claude_code"])
    }

    func testTheSameAccountIsShownOnce() async {
        let bench = Bench()
        bench.claude = ScriptedClaude(.failure(.keychainInteractionNotAllowed), .success(claudeStatus(10, email: "me@example.com", organization: "Corp")))
        bench.folders = [work: ScriptedClaude(.success(claudeStatus(11, email: "me@example.com", organization: "Corp"))), home: ScriptedClaude(.success(claudeStatus(30, email: "me@example.com")))]
        bench.logins = ClaudeLogins(main: login("me@example.com", "Corp"), folders: [.init(root: work), .init(root: home)])
        let keeper = bench.keeper()
        for _ in 0..<2 {
            await keeper.refresh(byHand: false)
            XCTAssertEqual(keeper.groups.map(\.id), ["claude_code", "claude_code.\(ClaudeAccountRoots.pathKey(for: home))"], "another organization is another account")
        }
        XCTAssertEqual(keeper.groups.map(\.account), ["Corp", "me@example.com"])
    }

    func testAloneAnAccountNeedsNoName() async {
        let bench = Bench()
        bench.folders = [work: ScriptedClaude(.success(claudeStatus(20, email: "me@example.com")))]
        bench.logins.folders = [.init(root: work, login: login("me@example.com"))]
        let keeper = bench.keeper()
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.groups.map(\.id), ["claude_code.dd1118a7"], "nobody is signed in to the main folder")
        XCTAssertEqual(keeper.groups.map(\.account), [nil])
    }

    func testAFolderGoneIsForgotten() async {
        let bench = Bench()
        bench.folders = [work: ScriptedClaude(.success(claudeStatus(20)))]
        bench.logins.folders = [.init(root: work)]
        let keeper = bench.keeper()
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.groups.count, 1)
        XCTAssertEqual(keeper.seats.map(\.folder), [work])
        bench.logins = ClaudeLogins()
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.groups, [])
    }

    func testARefusedLoginStaysExpiredUntilItAnswers() async {
        let bench = Bench()
        bench.claude = ScriptedClaude(.success(claudeStatus(10, email: "main@example.com")))
        bench.folders = [work: ScriptedClaude(.success(claudeStatus(20, email: "work@example.com")), .failure(.httpStatus(401)),
                                              .failure(.keychainInteractionNotAllowed), .success(claudeStatus(25, email: "work@example.com")))]
        bench.logins.folders = [.init(root: work)]
        let keeper = bench.keeper()
        var problems: [LimitProblem?] = [], used: [Double?] = []
        for byHand in [false, true, false, false] {
            await keeper.refresh(byHand: byHand)
            problems.append(keeper.groups.last?.problem)
            used.append(keeper.groups.last?.windows.first?.used)
        }
        XCTAssertEqual(problems, [nil, .expired, .expired, nil])
        XCTAssertEqual(used, [20, 20, 20, 25])
        XCTAssertNil(keeper.groups.first?.problem)
    }

    // MARK: Asked too often

    func testARateLimitPausesItsAccountOnly() async {
        let bench = Bench(), start = bench.now
        let main = ScriptedClaude(.success(claudeStatus(10, email: "main@example.com")))
        let limited = ScriptedClaude(.success(claudeStatus(20, email: "work@example.com")), .failure(.rateLimited(retryAfter: 600)), .success(claudeStatus(21, email: "work@example.com")))
        (bench.claude, bench.folders, bench.logins.folders) = (main, [work: limited], [.init(root: work)])
        let keeper = bench.keeper()
        for _ in 0..<3 { await keeper.refresh(byHand: false) }
        XCTAssertEqual([main.promptFlags.count, limited.promptFlags.count], [3, 2])
        XCTAssertEqual(keeper.groups.map(\.problem), [nil, .rateLimited(until: start.addingTimeInterval(600))])
        XCTAssertEqual(keeper.groups.last?.windows.first?.used, 20)
        await keeper.refresh(byHand: true)
        XCTAssertEqual(limited.promptFlags, [false, false, true], "by hand, the wait is cut short")
        XCTAssertEqual(keeper.groups.map(\.problem), [nil, nil])
        await keeper.refresh(byHand: false)
        XCTAssertEqual(limited.promptFlags.count, 4, "and it is over")
    }

    func testTheMainAccountsWaitDoublesAndLeavesTheOthersAlone() async {
        let bench = Bench(), main = ScriptedClaude(.failure(.rateLimited(retryAfter: nil))), other = ScriptedClaude(.success(claudeStatus(20)))
        (bench.claude, bench.folders, bench.logins) = (main, [work: other], ClaudeLogins(main: login("me@example.com"), folders: [.init(root: work)]))
        let keeper = bench.keeper()
        var asked: [TimeInterval] = []
        let start = bench.now
        for _ in 0..<60 {
            let before = main.promptFlags.count
            await keeper.refresh(byHand: false)
            if main.promptFlags.count > before { asked.append(bench.now.timeIntervalSince(start) / 60) }
            bench.now += 60
        }
        XCTAssertEqual(asked, [0, 5, 15, 35], "5 minutes, then 10, then 20")
        XCTAssertEqual(other.promptFlags.count, 60)
    }

    // MARK: The rhythm

    func testAnIdleCodexIsNotStartedAtEveryRead() async {
        let bench = Bench()
        bench.codex = Scripted(.success(codex(0)))
        let keeper = bench.keeper()
        for _ in 0..<3 { await keeper.refresh(byHand: false) }
        XCTAssertEqual(bench.codex.reads, 1)
        await keeper.refresh(byHand: true)
        XCTAssertEqual(bench.codex.reads, 2)
        bench.now += LimitKeeper.slowInterval
        await keeper.refresh(byHand: false)
        XCTAssertEqual(bench.codex.reads, 3)
        keeper.isUsed = { $0 == "codex" }
        await keeper.refresh(byHand: false)
        XCTAssertEqual(bench.codex.reads, 4, "used on this Mac")

        let elsewhere = Bench()
        elsewhere.codex = Scripted(.success(codex(3)))
        let other = elsewhere.keeper()
        for _ in 0..<3 { await other.refresh(byHand: false) }
        XCTAssertEqual(elsewhere.codex.reads, 3, "its limits move: used somewhere")
    }

    func testWhileTheScreensSleepOneReadEveryHalfHour() async {
        let bench = Bench()
        bench.codex = Scripted(.success(codex(3)))
        bench.isAsleep = true
        let keeper = bench.keeper()
        // Thirty-five minutes of polls, whatever their pace: the first read, and the one half an hour later.
        for _ in stride(from: 0, through: 35 * 60, by: LimitKeeper.interval) {
            await keeper.poll()
            bench.now += LimitKeeper.interval
        }
        XCTAssertEqual(bench.codex.reads, 2)
        XCTAssertEqual(bench.cursor.reads, 0)
        bench.isAsleep = false
        await keeper.poll()
        XCTAssertEqual(bench.codex.reads, 3, "awake, at once")
        XCTAssertEqual(bench.cursor.reads, 1)
    }

    /// The player signed in to another account while a read of the former one waited on the network.
    func testAnOlderReadNeverLandsOnANewerOne() async throws {
        let bench = Bench(), slow = SlowClaude()
        bench.claude = slow
        let keeper = bench.keeper()
        let poll = Task { await keeper.refresh(byHand: false) }
        try await slow.wait(calls: 1)
        let byHand = Task { await keeper.refresh(byHand: true) }
        await keeper.refresh(byHand: false)
        try await Task.sleep(for: .milliseconds(50))
        let calls = await slow.calls
        XCTAssertEqual(calls, 1, "one at a time, and an automatic read on top of another is left out")
        await slow.answer(claudeStatus(10))
        try await slow.wait(calls: 2)
        await slow.answer(claudeStatus(20))
        await poll.value
        await byHand.value
        XCTAssertEqual(keeper.groups.first?.windows.first?.used, 20)
        XCTAssertFalse(keeper.isReading)
    }

    // MARK: Session keys

    private func organization(_ id: String, isUsed: Bool) -> SessionKeyOrganization { SessionKeyOrganization(id: id, name: id, hasUsageData: isUsed, limits: ClaudeLimitStatus()) }

    func testSavingAKeyPicksItsOrganizationAndReadsAtOnce() async throws {
        let listed: Result<[SessionKeyOrganization], LimitsError> = .success([organization("idle", isUsed: false), organization("mine", isUsed: false), organization("busy", isUsed: true)])
        let bench = Bench(), main = ScriptedClaude(.failure(.rateLimited(retryAfter: 600)), .success(claudeStatus(10, email: "a@example.com")))
        let other = ScriptedClaude(.success(claudeStatus(20, email: "b@example.com")))
        (bench.claude, bench.folders) = (main, [work: other])
        bench.logins.folders = [.init(root: work, login: login("b@example.com", id: "mine"))]
        bench.keys = [nil: FakeKeys(organizations: listed), work: FakeKeys(organizations: listed)]
        let keeper = bench.keeper()
        await keeper.refresh(byHand: false)
        XCTAssertEqual(keeper.sessionKeyState(), .none)
        let found = try await keeper.checkSessionKey(pastedKey)
        XCTAssertEqual(found.map(\.id), ["idle", "mine", "busy"])
        XCTAssertNil(bench.keys[nil]?.credential(), "checked, not saved")

        try await keeper.saveSessionKey(pastedKey)
        XCTAssertEqual(bench.keys[nil]?.credential(), SessionKeyCredential(key: pastedKey, organizationID: "busy"))
        XCTAssertEqual(keeper.sessionKeyState(), .saved)
        XCTAssertEqual(main.promptFlags, [false, false], "the former wait is over")
        XCTAssertEqual(main.keyChanges, 1)
        XCTAssertEqual(keeper.groups.first?.windows.first?.used, 10)

        try await keeper.saveSessionKey(pastedKey, folder: work)
        XCTAssertEqual(bench.keys[work]?.credential()?.organizationID, "mine", "the one the folder is signed in to")
        try await keeper.saveSessionKey(pastedKey, organization: "idle", folder: work)
        XCTAssertEqual(bench.keys[work]?.credential()?.organizationID, "idle")
    }

    func testAKeyThatDoesNotWorkIsNotSaved() async {
        for (raw, listed, expected) in [("not-a-key", Result<[SessionKeyOrganization], LimitsError>.success([organization("a", isUsed: true)]), LimitsError.sessionKeyMalformed),
                                        (pastedKey, .failure(.sessionKeyInvalid), .sessionKeyInvalid), (pastedKey, .failure(.httpStatus(403)), .sessionKeyInvalid),
                                        (pastedKey, .success([]), .sessionKeyNoOrganization)] {
            let bench = Bench()
            bench.keys = [nil: FakeKeys(organizations: listed)]
            do {
                try await bench.keeper().saveSessionKey(raw)
                XCTFail("expected \(expected)")
            } catch { XCTAssertEqual(error as? LimitsError, expected) }
            XCTAssertNil(bench.keys[nil]?.credential())
        }
    }

    /// What was held against a key goes with it; a refused login of Claude Code stays refused.
    func testClearingAKeyDropsItsOwnExpiryOnly() async {
        for (error, state, after) in [(LimitsError.sessionKeyInvalid, LimitKeeper.SessionKeyState.refused, LimitProblem.needsPermission), (.httpStatus(401), .saved, .expired)] {
            let bench = Bench()
            bench.claude = ScriptedClaude(.success(claudeStatus(10)), .failure(error), .failure(.keychainInteractionNotAllowed))
            bench.keys = [nil: FakeKeys(SessionKeyCredential(key: pastedKey))]
            let keeper = bench.keeper()
            for _ in 0..<2 { await keeper.refresh(byHand: false) }
            XCTAssertEqual(keeper.groups.map(\.problem), [.expired])
            XCTAssertEqual(keeper.sessionKeyState(), state)
            await keeper.clearSessionKey()
            XCTAssertEqual(keeper.sessionKeyState(), .none)
            XCTAssertEqual(keeper.groups.map(\.problem), [after])
        }
    }

    /// A key for the main account was chosen to avoid the prompts: a folder found on the way never raises one, nor asks for it.
    func testWithAKeyTheOtherFoldersNeverPrompt() async {
        let bench = Bench(), other = ScriptedClaude(.failure(.keychainInteractionNotAllowed))
        (bench.claude, bench.folders) = (ScriptedClaude(.success(claudeStatus(10))), [work: other])
        bench.logins.folders = [.init(root: work, login: login("work@example.com"))]
        bench.keys = [nil: FakeKeys(SessionKeyCredential(key: pastedKey))]
        let keeper = bench.keeper()
        await keeper.refresh(byHand: true)
        XCTAssertEqual(other.promptFlags, [false])
        XCTAssertEqual(keeper.groups.map(\.id), ["claude_code"])
    }

    // MARK: The accounts, as their page shows them

    /// Every account is there with its name, its folder and its key, without the keychain nor the network.
    func testEveryAccountHasItsSeat() async throws {
        let bench = Bench(), main = ScriptedClaude(.failure(.keychainInteractionNotAllowed))
        bench.claude = main
        bench.logins = ClaudeLogins(main: login("me@example.com"), folders: [.init(root: work, login: login("me@corp.example", "Corp", id: "corp")), .init(root: home, login: nil)])
        bench.keys = [work: FakeKeys(SessionKeyCredential(key: pastedKey, organizationID: "corp"))]
        let keeper = bench.keeper()
        XCTAssertTrue(keeper.seats.isEmpty)
        await keeper.findSeats()
        XCTAssertEqual(keeper.seats.map(\.title), ["me@example.com", "Corp", "/Users/example/.claude-home"])
        XCTAssertEqual(keeper.seats.map(\.folder), [nil, work, home])
        XCTAssertEqual(keeper.seats.map(\.key), [.none, .saved, .none])
        XCTAssertEqual(keeper.seats.map(\.organization), [nil, "corp", nil])
        XCTAssertEqual(main.promptFlags, [], "nothing was asked")
    }

    func testAMacWithoutClaudeHasNoSeat() async throws {
        let keeper = Bench().keeper()
        await keeper.findSeats()
        XCTAssertTrue(keeper.seats.isEmpty)
    }

    /// A key saved or taken away shows at once, and another organization can be read with the same key.
    func testASeatFollowsItsKey() async throws {
        let bench = Bench(), keys = FakeKeys(organizations: .success([SessionKeyOrganization(id: "a", name: "A", hasUsageData: false, limits: ClaudeLimitStatus()), SessionKeyOrganization(id: "b", name: "B", hasUsageData: true, limits: ClaudeLimitStatus())]))
        bench.logins = ClaudeLogins(main: login("me@example.com"), folders: [])
        bench.keys = [nil: keys]
        let keeper = bench.keeper()
        await keeper.findSeats()
        XCTAssertEqual(keeper.seats.map(\.key), [.none])
        try await keeper.saveSessionKey(pastedKey)
        XCTAssertEqual(keeper.seats.map(\.key), [.saved])
        XCTAssertEqual(keeper.seats.first?.organization, "b", "the one in use")
        let found = try await keeper.organizations()
        XCTAssertEqual(found.map(\.id), ["a", "b"])
        try await keeper.choose(organization: "a")
        XCTAssertEqual(keeper.seats.first?.organization, "a")
        XCTAssertEqual(keys.credential()?.key, pastedKey)
        await keeper.clearSessionKey()
        XCTAssertEqual(keeper.seats.map(\.key), [.none])
        do {
            _ = try await keeper.organizations()
            XCTFail("no key, nothing to read")
        } catch { XCTAssertEqual(error as? LimitsError, .sessionKeyMissing) }
    }

    /// The pictures never read this Mac.
    func testAPictureReadsNothing() async throws {
        let seat = ClaudeSeat(id: "a", folder: nil, title: "A", place: "~/.claude", key: .saved, organization: nil), keeper = LimitKeeper.showing([], seats: [seat])
        await keeper.findSeats()
        XCTAssertEqual(keeper.seats, [seat])
        do {
            _ = try await keeper.organizations()
            XCTFail("read something")
        } catch { XCTAssertEqual(error as? LimitsError, .sessionKeyMissing) }
    }
}
