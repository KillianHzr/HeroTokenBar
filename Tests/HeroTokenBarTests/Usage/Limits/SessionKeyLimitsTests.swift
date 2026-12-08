import XCTest
@testable import HeroTokenBar

private let key = "sk-ant-sid02-" + String(repeating: "a", count: 60)

/// claude.ai's shapes, with invented names.
private let organizations = """
[{"uuid":"org-personal","name":"user@example.com's Organization","capabilities":["chat"],"rate_limit_tier":"default_claude_ai"},
 {"uuid":"org-api","name":"Individual Org","capabilities":["api","api_individual"],"rate_limit_tier":"auto_api_evaluation"},
 {"uuid":"org-team","name":"Team Plan","capabilities":["raven","chat"],"rate_limit_tier":"default_raven"}]
"""
/// Signed in to and never used: it often comes first.
private let idle = #"{"five_hour":{"utilization":0,"resets_at":null},"seven_day":{"utilization":0,"resets_at":null},"limits":[{"kind":"session","percent":0,"resets_at":null}]}"#
private let active = #"{"five_hour":{"utilization":7,"resets_at":"2026-08-21T17:20:00.186770+00:00"},"seven_day":{"utilization":30,"resets_at":"2026-08-25T23:00:00.186790+00:00"}}"#

private let list = "/api/organizations"
private func usage(_ id: String) -> String { "/api/organizations/\(id)/usage" }

private actor FakeClaudeAI: SessionKeyHTTPClient {
    private let answers: [String: (Int, String)]
    private let retryAfter: TimeInterval?
    private var asked: [String] = []
    var paths: [String] { asked }

    init(_ answers: [String: (Int, String)], retryAfter: TimeInterval? = nil) {
        self.answers = answers
        self.retryAfter = retryAfter
    }

    func get(_ url: URL, sessionKey: String) async throws -> SessionKeyHTTPResponse {
        asked.append(url.path)
        let (status, body) = answers[url.path] ?? (404, "{}")
        return SessionKeyHTTPResponse(status: status, data: Data(body.utf8), retryAfter: retryAfter)
    }
}

private final class Clock: @unchecked Sendable {
    var date = Date(timeIntervalSince1970: 1_790_000_000)
}

final class SessionKeyLimitsTests: LimitTestCase {
    private var store: SessionKeyStore { SessionKeyStore(fileURL: folder.appendingPathComponent("session-key.json")) }

    private func seed(_ organization: String? = nil, plan: SessionKeyPlan? = nil) throws {
        try store.save(SessionKeyCredential(key: key, organizationID: organization, plan: plan))
    }

    // MARK: The file

    func testOnlyItsOwnerReadsTheKey() throws {
        try seed("org-team")
        try seed("org-team")
        XCTAssertEqual(store.load()?.organizationID, "org-team")
        XCTAssertEqual((try FileManager.default.attributesOfItem(atPath: store.fileURL.path)[.posixPermissions] as? NSNumber)?.int16Value, 0o600)
        store.clear()
        XCTAssertNil(store.load())
    }

    func testAPastedKeyIsTrimmedAndChecked() throws {
        XCTAssertEqual(try SessionKeyStore.normalize("  \(key)\n"), key)
        for bad in ["", "   ", "abc", "not-a-key-but-long-enough-to-pass-length-checks-only", "sk-ant-short", "sk-ant-\u{0}\(String(repeating: "x", count: 50))"] {
            XCTAssertThrowsError(try SessionKeyStore.normalize(bad)) { XCTAssertEqual($0 as? LimitsError, .sessionKeyMalformed) }
        }
    }

    func testTheKeysLiveInTheGamesOwnFolder() {
        setenv("DELVE_STATE_DIR", folder.path, 1)
        defer { unsetenv("DELVE_STATE_DIR") }
        XCTAssertEqual(SessionKeyStore().fileURL.path, folder.appendingPathComponent("session-key.json").path)
        let work = URL(fileURLWithPath: "/Users/example/.claude-work")
        XCTAssertEqual(SessionKeyStore.forConfigRoot(work).fileURL.path, folder.appendingPathComponent("session-key-dd1118a7.json").path)
    }

    // MARK: The organization

    func testTheOrganizationInUseIsPickedAndRemembered() async throws {
        try seed()
        let http = FakeClaudeAI([list: (200, organizations), usage("org-personal"): (200, idle), usage("org-team"): (200, active)])
        let provider = SessionKeyLimitsProvider(store: store, http: http)
        for prompt in [false, true] {
            let limits = try await provider.fetch(allowKeychainPrompt: prompt)
            XCTAssertEqual(limits.fiveHour?.utilization, 7)
            XCTAssertEqual(limits.organizationID, "org-team")
            XCTAssertEqual(limits.accountOrganizationName, "Team Plan")
            XCTAssertEqual(limits.subscriptionType, "team")
        }
        XCTAssertEqual(store.load()?.organizationID, "org-team")
        let paths = await http.paths
        XCTAssertFalse(paths.contains(usage("org-api")), "an organization for the API only is not asked")
        XCTAssertEqual(paths.filter { $0 == list }.count, 1, "the second read goes straight to it")
        XCTAssertEqual(KeychainReader.queryCount, 0)
    }

    /// Left or shut out of it: the list is read again.
    func testAnOrganizationThatRefusesIsReplaced() async throws {
        try seed("org-api")
        let http = FakeClaudeAI([list: (200, organizations), usage("org-personal"): (200, idle), usage("org-api"): (403, "{}"), usage("org-team"): (200, active)])
        let limits = try await SessionKeyLimitsProvider(store: store, http: http).fetch(allowKeychainPrompt: false)
        XCTAssertEqual(limits.fiveHour?.utilization, 7)
        XCTAssertEqual(store.load()?.organizationID, "org-team")
    }

    func testTheListKeepsItsOrderAndSaysWhoIsInUse() async throws {
        let http = FakeClaudeAI([list: (200, organizations), usage("org-personal"): (200, idle), usage("org-team"): (200, active)])
        let found = try await SessionKeyLimitsProvider(store: store, http: http).organizations(sessionKey: key)
        XCTAssertEqual(found.map(\.id), ["org-personal", "org-team"])
        XCTAssertEqual(found.map(\.hasUsageData), [false, true])
    }

    /// claude.ai may change its shapes: an organization that says little is tried, not dropped.
    func testOrganizationsOfAnotherShape() async throws {
        func found(_ rows: String, _ answer: String) async throws -> [SessionKeyOrganization] {
            try await SessionKeyLimitsProvider(store: store, http: FakeClaudeAI([list: (200, rows), usage("org"): (200, answer)])).organizations(sessionKey: key)
        }
        let bare = try await found(#"[{"uuid":"org"}]"#, active)
        XCTAssertEqual(bare.map(\.name), ["org"])
        let apiOnly = try await found(#"[{"uuid":"org","name":"API","capabilities":["api"]}]"#, active)
        XCTAssertEqual(apiOnly.count, 1)
        let listOnly = try await found(#"[{"uuid":"org"}]"#, #"{"limits":[{"kind":"session","resets_at":"2026-08-21T17:20:00.186770+00:00"}]}"#)
        XCTAssertEqual(listOnly.map(\.hasUsageData), [true])
        let empty = try await found(#"[{"uuid":"org"}]"#, "{}")
        XCTAssertEqual(empty.map(\.hasUsageData), [false])
    }

    // MARK: The plan

    func testThePlanIsReadOnceADay() async throws {
        try seed("org-max")
        let rows = #"[{"uuid":"org-max","name":"Me","capabilities":["chat","claude_max"],"rate_limit_tier":"default_claude_max_5x"}]"#
        let http = FakeClaudeAI([list: (200, rows), usage("org-max"): (200, active)]), clock = Clock()
        let provider = SessionKeyLimitsProvider(store: store, http: http, now: { clock.date })
        for (pause, reads) in [(0, 1), (SessionKeyLimitsProvider.planMaxAge - 60, 1), (120, 2)] {
            clock.date += pause
            let limits = try await provider.fetch(allowKeychainPrompt: false)
            XCTAssertEqual(limits.rateLimitTier, "default_claude_max_5x")
            XCTAssertEqual(limits.accountOrganizationName, "Me")
            let paths = await http.paths
            XCTAssertEqual(paths.filter { $0 == list }.count, reads)
        }
    }

    func testAPlanThatCannotBeReadWaitsAnHour() async throws {
        try seed("org-max", plan: SessionKeyPlan(subscriptionType: "max", rateLimitTier: "default_claude_max_20x", readAt: Date(timeIntervalSince1970: 1_700_000_000)))
        let http = FakeClaudeAI([list: (429, "{}"), usage("org-max"): (200, active)]), clock = Clock()
        let provider = SessionKeyLimitsProvider(store: store, http: http, now: { clock.date })
        for (pause, reads) in [(0, 1), (SessionKeyLimitsProvider.planRetryDelay - 60, 1), (120, 2)] {
            clock.date += pause
            let limits = try await provider.fetch(allowKeychainPrompt: false)
            XCTAssertEqual(limits.fiveHour?.utilization, 7, "the limits stand without it")
            XCTAssertEqual(limits.rateLimitTier, "default_claude_max_20x", "the one saved")
            let paths = await http.paths
            XCTAssertEqual(paths.filter { $0 == list }.count, reads)
        }
    }

    /// Cleared while a read waited on the network: the read must not write the key back.
    func testAKeyClearedDuringAReadStaysCleared() async throws {
        try seed("org-team")
        let store = store
        struct ClearingHTTP: SessionKeyHTTPClient {
            let store: SessionKeyStore
            func get(_ url: URL, sessionKey: String) async throws -> SessionKeyHTTPResponse {
                if url.path == list { store.clear() }
                return SessionKeyHTTPResponse(status: 200, data: Data((url.path == list ? organizations : active).utf8), retryAfter: nil)
            }
        }
        _ = try await SessionKeyLimitsProvider(store: store, http: ClearingHTTP(store: store)).fetch(allowKeychainPrompt: false)
        XCTAssertNil(store.load())
    }

    // MARK: Failures

    func testFailuresSayWhatToDo() async throws {
        let store = store
        func provider(_ answers: [String: (Int, String)], retryAfter: TimeInterval? = nil) -> SessionKeyLimitsProvider {
            SessionKeyLimitsProvider(store: store, http: FakeClaudeAI(answers, retryAfter: retryAfter))
        }
        await assertThrows(.sessionKeyMissing) { try await provider([:]).fetch(allowKeychainPrompt: false) }
        try seed()
        // The list belongs to no organization: a 403 there is the key's, as a 401.
        await assertThrows(.sessionKeyInvalid) { try await provider([list: (403, "{}")]).fetch(allowKeychainPrompt: false) }
        await assertThrows(.sessionKeyInvalid) { try await provider([list: (401, "{}")]).fetch(allowKeychainPrompt: false) }
        let closed = provider([list: (200, organizations), usage("org-personal"): (403, "{}"), usage("org-team"): (403, "{}")])
        await assertThrows(.sessionKeyNoOrganization) { try await closed.fetch(allowKeychainPrompt: false) }
        try seed("org-team")
        await assertThrows(.rateLimited(retryAfter: 120)) { try await provider([usage("org-team"): (429, "{}")], retryAfter: 120).fetch(allowKeychainPrompt: false) }
        let dead = FakeClaudeAI([list: (200, organizations), usage("org-team"): (401, "{}")])
        await assertThrows(.sessionKeyInvalid) { try await SessionKeyLimitsProvider(store: store, http: dead).fetch(allowKeychainPrompt: false) }
        let paths = await dead.paths
        XCTAssertEqual(paths, [usage("org-team")], "a dead key is not tried on the list")
    }

    // MARK: The key, then Claude Code's login

    private func chain(_ answers: [String: (Int, String)], _ fallback: ScriptedClaude) -> ChainedLimitsProvider {
        ChainedLimitsProvider(primary: SessionKeyLimitsProvider(store: store, http: FakeClaudeAI(answers)), fallback: fallback)
    }

    func testTheKeyGoesFirst() async throws {
        try seed("org-team")
        let login = ScriptedClaude(.success(claudeStatus(99)))
        let limits = try await chain([usage("org-team"): (200, active)], login).fetch(allowKeychainPrompt: true)
        XCTAssertEqual(limits.fiveHour?.utilization, 7)
        XCTAssertEqual(login.promptFlags, [])
    }

    func testWithoutAKeyTheLoginAnswersAndMayPrompt() async throws {
        let login = ScriptedClaude(.success(claudeStatus(42)), .failure(.credentialMissingAccountOAuth)), chain = chain([:], login)
        let limits = try await chain.fetch(allowKeychainPrompt: true)
        XCTAssertEqual(limits.fiveHour?.utilization, 42)
        await assertThrows(.credentialMissingAccountOAuth) { try await chain.fetch(allowKeychainPrompt: false) }
        XCTAssertEqual(login.promptFlags, [true, false])
    }

    /// The key is there to avoid the prompt: dead, it never brings it back, and its own failure is the news.
    func testADeadKeyNeverOpensTheKeychain() async throws {
        try seed()
        let login = ScriptedClaude(.success(claudeStatus(42)), .failure(.keychainInteractionNotAllowed)), chain = chain([list: (401, "{}")], login)
        let limits = try await chain.fetch(allowKeychainPrompt: true)
        XCTAssertEqual(limits.fiveHour?.utilization, 42, "the login still answers")
        await assertThrows(.sessionKeyInvalid) { try await chain.fetch(allowKeychainPrompt: true) }
        XCTAssertEqual(login.promptFlags, [false, false])
    }

    /// The login's answer hid the key's 429, and the key was asked again at every read.
    func testARateLimitedKeyWaitsUntilItIsChanged() async throws {
        let limited = ScriptedClaude(.failure(.rateLimited(retryAfter: nil)), .failure(.sessionKeyMissing)), login = ScriptedClaude(.success(claudeStatus(42)))
        let chain = ChainedLimitsProvider(primary: limited, fallback: login)
        for _ in 0..<3 { _ = try await chain.fetch(allowKeychainPrompt: true) }
        XCTAssertEqual(limited.promptFlags.count, 1)
        XCTAssertTrue(chain.primaryBackoff.isWaiting())
        XCTAssertFalse(chain.primaryBackoff.isWaiting(now: Date().addingTimeInterval(301)))
        chain.sessionKeyChanged()
        _ = try await chain.fetch(allowKeychainPrompt: true)
        XCTAssertEqual(limited.promptFlags.count, 2)
        XCTAssertEqual(login.promptFlags, [false, false, false, true], "no key any more: the Keychain by hand, as before")
    }

    func testAnotherFolderHasItsOwnKey() async throws {
        let root = URL(fileURLWithPath: "/Users/example/.claude-work"), login = ScriptedClaude(.success(claudeStatus(5)))
        let chain = ChainedLimitsProvider.forConfigRoot(root, sessionKeyDirectory: folder, http: FakeClaudeAI([usage("org-team"): (200, active)]), fallback: login)
        let before = try await chain.fetch(allowKeychainPrompt: false)
        try SessionKeyStore.forConfigRoot(root, directory: folder).save(SessionKeyCredential(key: key, organizationID: "org-team"))
        let after = try await chain.fetch(allowKeychainPrompt: false)
        XCTAssertEqual([before, after].map(\.fiveHour?.utilization), [5, 7])
        XCTAssertEqual(login.promptFlags, [false])
    }
}
