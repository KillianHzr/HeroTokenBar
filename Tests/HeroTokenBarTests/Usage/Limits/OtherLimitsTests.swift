import SQLite3
import XCTest
@testable import HeroTokenBar

/// Codex, asked through a script that plays its part.
final class CodexLimitsTests: LimitTestCase {
    private func script(_ body: String) throws -> CodexRateLimitsProvider {
        let url = folder.appendingPathComponent("codex")
        try Data("#!/bin/sh\n\(body)\n".utf8).write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        return CodexRateLimitsProvider(binaryCandidates: [url.path])
    }

    private func ask(_ provider: CodexRateLimitsProvider, timeout: TimeInterval = 20) async throws -> Data {
        try await JSONRPCProcess.ask(binary: provider.binaryCandidates[0], arguments: ["app-server", "--stdio"], lines: CodexRateLimitsProvider.requestLines(), responseID: 1, timeout: timeout)
    }

    func testARealInstallationWinsOverTheCopyInChatGPT() throws {
        let candidates = CodexRateLimitsProvider().binaryCandidates
        let copies = ["/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex", "/Applications/ChatGPT.app/Contents/Resources/codex"]
        XCTAssertEqual(Array(candidates.suffix(2)), copies)
        XCTAssertEqual(candidates.first, "/Applications/Codex.app/Contents/Resources/codex")
        XCTAssertEqual(candidates.count, 6)
    }

    func testItIntroducesItselfByItsOwnName() throws {
        let lines = try CodexRateLimitsProvider.requestLines()
        let messages = try lines.map { try XCTUnwrap(JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any]) }
        XCTAssertEqual(messages.map { $0["method"] as? String }, ["initialize", "initialized", "account/rateLimits/read"])
        XCTAssertEqual(messages.map { $0["id"] as? Int }, [0, nil, 1])
        let client = (messages[0]["params"] as? [String: Any])?["clientInfo"] as? [String: Any]
        XCTAssertEqual(client?["title"] as? String, "HeroTokenBar")
        XCTAssertEqual(client?["name"] as? String, "hero_token_bar")
    }

    func testTheAnswerIsFoundAmongTheNoise() async throws {
        AppEnv.allowLiveFetchForTesting = true
        let provider = try script("""
        [ "$1 $2" = "app-server --stdio" ] || exit 3
        read first; read second; read third
        echo 'starting up'
        echo '{"id":0,"result":{"userAgent":"x"}}'
        echo '{"method":"notice","params":{}}'
        case "$third" in *rateLimits*) echo '{"id":1,"result":{"rateLimits":{"primary":{"usedPercent":12,"windowDurationMins":300}}}}';; esac
        exec sleep 10
        """)
        let status = try await provider.fetch()
        XCTAssertEqual(status?.rateLimits.primary?.usedPercent, 12)
    }

    func testARefusalAnExitAndASilenceAreFailures() async throws {
        func failure(_ body: String, timeout: TimeInterval = 20) async throws -> String {
            do {
                _ = try await ask(script(body), timeout: timeout)
                return "answered"
            } catch let error as JSONRPCProcess.Failure { return error.description }
        }
        let refused = try await failure(#"echo '{"id":1,"error":{"code":-1,"message":"authentication required"}}'; exec sleep 10"#)
        XCTAssertEqual(refused, "refused: authentication required")
        let left = try await failure("exit 7")
        XCTAssertEqual(left, "exit 7: codex")
        let nothing = try await failure("exit 0")
        XCTAssertEqual(nothing, "no answer: codex")
        let silent = try await failure("exec sleep 10", timeout: 0.5)
        XCTAssertEqual(silent, "timeout: codex")
    }

    /// More than a pipe holds, and nobody to read it: a failure, not the signal that would kill the app.
    func testAToolThatLeavesBeforeReadingDoesNotTakeTheAppWithIt() async throws {
        let binary = try script("exit 7").binaryCandidates[0]
        do {
            _ = try await JSONRPCProcess.ask(binary: binary, arguments: [], lines: [String(repeating: "x", count: 300_000)], responseID: 1)
            XCTFail("expected a failure")
        } catch let error as JSONRPCProcess.Failure { XCTAssertEqual(error.description, "exit 7: codex") }
    }

    func testOutsideTheAppCodexIsNotStarted() async throws {
        let trace = folder.appendingPathComponent("started"), provider = try script("touch '\(trace.path)'")
        await assertThrows(.liveFetchNotPermitted) { try await provider.fetch() }
        XCTAssertFalse(FileManager.default.fileExists(atPath: trace.path))
    }
}

/// Cursor, Grok and OpenCode Go: one request, the tool's own token.
final class BearerLimitsTests: LimitTestCase {
    override func tearDownWithError() throws {
        CursorRateLimitsProvider.transportForTesting = nil
        GrokRateLimitsProvider.transportForTesting = nil
        OpenCodeGoRateLimitsProvider.transportForTesting = nil
        CursorAuthentication.configurationForTesting = nil
        CursorAuthentication.transportForTesting = nil
        CursorAuthentication.resetForTesting()
        try super.tearDownWithError()
    }

    private func database(_ name: String, _ sql: String) throws {
        var database: OpaquePointer?
        let url = folder.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        XCTAssertEqual(sqlite3_open(url.path, &database), SQLITE_OK)
        defer { sqlite3_close(database) }
        XCTAssertEqual(sqlite3_exec(database, sql, nil, nil, nil), SQLITE_OK)
    }

    // MARK: Cursor

    func testCursorAsksItsDashboard() async throws {
        CursorAuthentication.configurationForTesting = .init(environment: ["CURSOR_SESSION_TOKEN": "user::test-jwt"])
        CursorRateLimitsProvider.transportForTesting = { request in
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.url, CursorRateLimitsProvider.usageURL)
            XCTAssertEqual(request.value(forHTTPHeaderField: "Connect-Protocol-Version"), "1")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-jwt")
            return (Data(#"{"planUsage":{"remaining":10000,"limit":40000,"totalPercentUsed":75}}"#.utf8), 200)
        }
        let status = try await CursorRateLimitsProvider().fetch()
        XCTAssertEqual(status?.planUsage?.usedPercent, 75)
    }

    /// Renewed once, for the limits and the usage alike; Cursor's own database is left alone.
    func testCursorRenewsARefusedLogin() async throws {
        let root = folder!
        try database("state.vscdb", """
        CREATE TABLE ItemTable (key TEXT UNIQUE ON CONFLICT REPLACE, value BLOB);
        INSERT INTO ItemTable VALUES ('cursorAuth/accessToken', 'expired'), ('cursorAuth/refreshToken', 'refresh-one');
        """)
        CursorAuthentication.configurationForTesting = .init(roots: [root])
        CursorAuthentication.transportForTesting = { _ in (Data(#"{"access_token":"fresh"}"#.utf8), 200) }
        CursorRateLimitsProvider.transportForTesting = { request in
            request.value(forHTTPHeaderField: "Authorization") == "Bearer fresh" ? (Data(#"{"planUsage":{"totalPercentUsed":25}}"#.utf8), 200) : (Data(), 403)
        }
        let status = try await CursorRateLimitsProvider().fetch()
        XCTAssertEqual(status?.planUsage?.usedPercent, 25)
        XCTAssertEqual(CursorAuthentication.current()?.accessToken, "fresh")
        CursorAuthentication.resetForTesting()
        CursorAuthentication.transportForTesting = { _ in (Data(), 400) }
        await assertThrows(.httpStatus(403)) { try await CursorRateLimitsProvider().fetch() }
    }

    func testCursorIsSilentWhenNobodyIsSignedInOrItIsOff() async throws {
        CursorRateLimitsProvider.transportForTesting = { _ in XCTFail("no request"); return nil }
        for environment in [[:], ["CURSOR_USAGE_API": "0", "CURSOR_SESSION_TOKEN": "token"]] {
            CursorAuthentication.configurationForTesting = .init(environment: environment)
            let status = try await CursorRateLimitsProvider().fetch()
            XCTAssertNil(status)
        }
    }

    // MARK: Grok

    func testGrokAsksWithItsToken() async throws {
        GrokRateLimitsProvider.transportForTesting = { request in
            XCTAssertEqual(request.url, GrokRateLimitsProvider.usageURL)
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token")
            return (Data(#"{"config":{"creditUsagePercent":12.0}}"#.utf8), 200)
        }
        let status = try await GrokRateLimitsProvider(accessToken: { "token" }).fetch(), nobody = try await GrokRateLimitsProvider(accessToken: { nil }).fetch()
        XCTAssertEqual(status?.creditUsagePercent, 12)
        XCTAssertNil(nobody)
    }

    func testGrokUsesTheLoginRenewedLast() throws {
        let file = folder.appendingPathComponent("auth.json")
        XCTAssertNil(GrokRateLimitsProvider.accessToken(authFile: file))
        try Data("""
        {"https://auth.x.ai::a":{"key":"older","expires_at":"2026-10-29T10:00:00.000000Z"},
         "https://auth.x.ai::b":{"key":" newer ","expires_at":"2026-10-29T22:57:09.463749Z"},
         "https://auth.x.ai::c":{"refresh_token":"no-key"}}
        """.utf8).write(to: file)
        XCTAssertEqual(GrokRateLimitsProvider.accessToken(authFile: file), "newer")
        XCTAssertEqual(LocalUsageReader.grokAuthFile.deletingLastPathComponent(), LocalUsageReader.grokSessionsDir.deletingLastPathComponent())
    }

    // MARK: OpenCode Go

    func testOpenCodeGoAsksWithItsKey() async throws {
        OpenCodeGoRateLimitsProvider.transportForTesting = { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.url, OpenCodeGoRateLimitsProvider.usageURL)
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer sk-test")
            return (Data(#"{"usage":{"weekly":{"percent":34}}}"#.utf8), 200)
        }
        let status = try await OpenCodeGoRateLimitsProvider(apiKey: { "sk-test" }).fetch(), nobody = try await OpenCodeGoRateLimitsProvider(apiKey: { nil }).fetch()
        XCTAssertEqual(status?.weekly?.percent, 34)
        XCTAssertNil(nobody)
    }

    func testOpenCodeGoKeyComesFromTheActiveRowThenTheOldFile() throws {
        func key() -> String? { LocalAdditionalUsageReader.openCodeAPIKey(integrationID: "opencode-go", roots: [folder]) }
        XCTAssertNil(key())
        try database("opencode.db", """
        CREATE TABLE credential (id text PRIMARY KEY, integration_id text, value text NOT NULL, active integer, time_updated integer NOT NULL);
        INSERT INTO credential VALUES ('a', 'opencode-go', '{"type":"key","key":"stale"}', 0, 3), ('b', 'opencode-go', '{"type":"oauth","access":"x"}', 1, 2);
        """)
        XCTAssertNil(key(), "a login is not a key")
        try Data(#"{"opencode-go":{"type":"api","key":"legacy"},"x":{"type":"key","key":"other"}}"#.utf8).write(to: folder.appendingPathComponent("auth.json"))
        XCTAssertEqual(key(), "legacy")
        try database("opencode.db", #"INSERT INTO credential VALUES ('c', 'opencode-go', '{"type":"key","key":"  fresh  "}', 1, 1);"#)
        XCTAssertEqual(key(), "fresh")
    }

    // MARK: Both

    func testRefusalsKeepTheirCode() async {
        for (status, expected) in [(401, LimitsError.httpStatus(401)), (500, .httpStatus(500)), (429, .rateLimited(retryAfter: nil))] {
            GrokRateLimitsProvider.transportForTesting = { _ in (Data(), status) }
            OpenCodeGoRateLimitsProvider.transportForTesting = { _ in (Data(), status) }
            await assertThrows(expected) { try await GrokRateLimitsProvider(accessToken: { "token" }).fetch() }
            await assertThrows(expected) { try await OpenCodeGoRateLimitsProvider(apiKey: { "key" }).fetch() }
        }
        GrokRateLimitsProvider.transportForTesting = { _ in nil }
        await assertThrows(.httpStatus(0)) { try await GrokRateLimitsProvider(accessToken: { "token" }).fetch() }
    }
}

/// No test ever opens the real Keychain nor calls a real server with the login of whoever runs it.
final class LimitGateTests: LimitTestCase {
    func testTheGateIsClosedInATest() async throws {
        try XCTSkipIf(AppEnv.isParityRun, "DELVE_PARITY=1 opens the gate on purpose")
        XCTAssertFalse(AppEnv.allowsLiveLimitsFetch)
        let credentials = folder.appendingPathComponent(".credentials.json"), tokens = folder.appendingPathComponent("token")
        try Data(#"{"claudeAiOauth":{"accessToken":"token"}}"#.utf8).write(to: credentials)
        try Data(#"{"token":"token"}"#.utf8).write(to: tokens)
        CursorAuthentication.configurationForTesting = .init(environment: ["CURSOR_SESSION_TOKEN": "token"])
        defer { CursorAuthentication.configurationForTesting = nil }
        await assertThrows(.liveFetchNotPermitted) { try await OAuthLimitsProvider(accessTokenCache: OAuthAccessTokenCache(credentialsFileURL: credentials)).fetch(allowKeychainPrompt: false) }
        await assertThrows(.liveFetchNotPermitted) { try await AntigravityRateLimitsProvider(tokenCache: AntigravityTokenCache(tokenFileURLs: { [tokens] })).fetch(allowKeychainPrompt: false) }
        await assertThrows(.liveFetchNotPermitted) { try await URLSessionSessionKeyClient().get(URL(string: "https://claude.ai/api")!, sessionKey: "key") }
        await assertThrows(.liveFetchNotPermitted) { try await CursorRateLimitsProvider().fetch() }
        await assertThrows(.liveFetchNotPermitted) { try await GrokRateLimitsProvider(accessToken: { "token" }).fetch() }
        await assertThrows(.liveFetchNotPermitted) { try await OpenCodeGoRateLimitsProvider(apiKey: { "key" }).fetch() }
        let identity = await OAuthProfileCache.networkIdentity(accessToken: "token")
        XCTAssertNil(identity)
    }

    func testTheRealKeychainIsClosedInATest() throws {
        try XCTSkipIf(AppEnv.isParityRun, "DELVE_PARITY=1 opens the gate on purpose")
        KeychainReader.copyMatchingForTesting = nil
        var item: CFTypeRef?
        XCTAssertEqual(KeychainReader.copyMatching(OAuthCredentialData.claudeKeychainAccountsQuery(service: "HeroTokenBar-nothing", allowKeychainPrompt: false), &item), errSecNotAvailable)
    }

    /// The next file to call a server or open the Keychain must go through the same doors.
    func testEveryFileGoesThroughTheGates() throws {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let sources = root.appendingPathComponent("Sources/HeroTokenBar/Usage/Limits")
        var networked = 0
        for name in try FileManager.default.contentsOfDirectory(atPath: sources.path) where name.hasSuffix(".swift") {
            let code = try String(contentsOf: sources.appendingPathComponent(name), encoding: .utf8)
                .split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n")
            let calls = code.components(separatedBy: ".data(for:").count - 1
            networked += calls
            XCTAssertGreaterThanOrEqual(code.components(separatedBy: "guard AppEnv.allowsLiveLimitsFetch").count - 1, calls, name)
            if name != "KeychainAccess.swift" { XCTAssertNil(code.range(of: #"\bSecItem"#, options: .regularExpression), name) }
        }
        XCTAssertGreaterThan(networked, 4)
    }

    func testTheLogNeverHoldsASecret() {
        let secret = "sk-ant-" + String(repeating: "x", count: 40)
        XCTAssertEqual(LimitsError.redacted("bad key \(secret), sorry"), "bad key [...], sorry")
        XCTAssertFalse(LimitsError.summary(of: JSONRPCProcess.Failure.refused("token \(secret)")).contains("xxx"))
        XCTAssertEqual(LimitsError.summary(of: URLError(.timedOut, userInfo: [NSURLErrorFailingURLStringErrorKey: "https://example.com/\(secret)"])), "network -1001")
    }
}
