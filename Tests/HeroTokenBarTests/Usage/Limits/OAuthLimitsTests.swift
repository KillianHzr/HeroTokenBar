import XCTest
@testable import HeroTokenBar

/// Claude Code's own login: where it is read, in what order, and when the Keychain may be opened.
final class OAuthLimitsTests: LimitTestCase {
    private var file: URL { folder.appendingPathComponent(".credentials.json") }

    private func credentials(_ token: String, plan: String = "max", expiresIn: TimeInterval = 3600) -> String {
        #"{"claudeAiOauth":{"accessToken":"\#(token)","expiresAt":\#(Int(Date().addingTimeInterval(expiresIn).timeIntervalSince1970)),"subscriptionType":"\#(plan)"}}"#
    }

    private func write(_ text: String) throws { try Data(text.utf8).write(to: file, options: .atomic) }

    /// Items by service then account.
    private func fillKeychain(_ items: [String: [(account: String, data: String)]], needsPrompt: Bool = false) {
        KeychainReader.copyMatchingForTesting = { query, result in
            guard let found = items[query[kSecAttrService as String] as? String ?? ""] else { return errSecItemNotFound }
            if query[kSecReturnAttributes as String] as? Bool == true {
                result = found.map { [kSecAttrAccount as String: $0.account] } as CFArray
                return errSecSuccess
            }
            if needsPrompt, query[kSecUseAuthenticationContext as String] != nil { return errSecInteractionNotAllowed }
            let account = query[kSecAttrAccount as String] as? String
            guard let item = found.first(where: { account == nil || $0.account == account }) else { return errSecItemNotFound }
            result = Data(item.data.utf8) as CFData
            return errSecSuccess
        }
    }

    // MARK: The token

    /// `/login` to another account rewrites the file while the former token is still valid.
    func testAnAutomaticReadFollowsTheFileToAnotherAccount() async throws {
        let cache = OAuthAccessTokenCache(credentialsFileURL: file)
        try write(credentials("token-a"))
        let first = try await cache.accessToken(allowKeychainPrompt: false)
        try write(credentials("token-b", plan: "team"))
        let second = try await cache.accessToken(allowKeychainPrompt: false), plan = await cache.planInfo()
        XCTAssertEqual([first, second], ["token-a", "token-b"])
        XCTAssertEqual(plan.subscriptionType, "team")
        XCTAssertEqual(KeychainReader.queryCount, 0)
    }

    func testTheTokenInMemoryOutlivesTheFile() async throws {
        for after in [nil, #"{"claudeAiOauth":null}"#] {
            let cache = OAuthAccessTokenCache(credentialsFileURL: file)
            try write(credentials("token-a"))
            _ = try await cache.accessToken(allowKeychainPrompt: false)
            if let after { try write(after) } else { try FileManager.default.removeItem(at: file) }
            let token = try await cache.accessToken(allowKeychainPrompt: false)
            XCTAssertEqual(token, "token-a")
        }
        XCTAssertEqual(KeychainReader.queryCount, 0)
    }

    func testWithoutAFileTheAutomaticReadWaitsForThePlayer() async throws {
        fillKeychain(["Claude Code-credentials": [("me", credentials("token"))]])
        let cache = OAuthAccessTokenCache(credentialsFileURL: file)
        await assertThrows(.keychainInteractionNotAllowed) { try await cache.accessToken(allowKeychainPrompt: false) }
        try write(credentials("old", expiresIn: -60))
        await assertThrows(.keychainInteractionNotAllowed) { try await cache.accessToken(allowKeychainPrompt: false) }
        XCTAssertEqual(KeychainReader.queryCount, 0, "not even quietly: a locked keychain would prompt all the same")
    }

    func testAnotherFolderHasItsOwnFileAndItsOwnHint() async throws {
        try write(credentials("token-work", plan: "team"))
        let token = try await OAuthAccessTokenCache.forConfigRoot(folder).accessToken(allowKeychainPrompt: false)
        XCTAssertEqual(token, "token-work")
        try write(#"{"mcpOAuth":{}}"#)
        let folder = folder!
        await assertThrows(.credentialMissingAccountOAuth) { try await OAuthAccessTokenCache.forConfigRoot(folder).accessToken(allowKeychainPrompt: false) }
        XCTAssertEqual(KeychainReader.queryCount, 0)
    }

    /// By hand, quietly first; the prompt only when that is not enough.
    func testByHandTheKeychainIsReadQuietlyFirst() async throws {
        fillKeychain(["Claude Code-credentials": [("unknown", #"{"mcpOAuth":{}}"#), (NSUserName(), credentials("token"))]])
        let quiet = try await OAuthAccessTokenCache(credentialsFileURL: file).accessToken(allowKeychainPrompt: true)
        XCTAssertEqual(quiet, "token")
        XCTAssertEqual(KeychainReader.queryCount, 2, "the list, then the likeliest item")

        fillKeychain(["Claude Code-credentials": [("me", credentials("token"))]], needsPrompt: true)
        KeychainReader.resetQueryCountForTesting()
        let asked = try await OAuthAccessTokenCache(credentialsFileURL: file).accessToken(allowKeychainPrompt: true)
        XCTAssertEqual(asked, "token")
        XCTAssertEqual(KeychainReader.queryCount, 4)
    }

    func testAnMCPOnlyItemAsksToSignInAgain() async {
        fillKeychain(["Claude Code-credentials": [("unknown", #"{"mcpOAuth":{}}"#)]])
        let file = file
        await assertThrows(.credentialMissingAccountOAuth) { try await OAuthAccessTokenCache(credentialsFileURL: file).accessToken(allowKeychainPrompt: true) }
    }

    /// Closing the password dialog is an answer: the next account must not open another.
    func testAPromptClosedStopsThere() async {
        nonisolated(unsafe) var reads = 0
        KeychainReader.copyMatchingForTesting = { query, result in
            if query[kSecReturnAttributes as String] as? Bool == true {
                result = ["a", "b"].map { [kSecAttrAccount as String: $0] } as CFArray
                return errSecSuccess
            }
            if query[kSecUseAuthenticationContext as String] != nil { return errSecInteractionNotAllowed }
            reads += 1
            return errSecUserCanceled
        }
        let folder = folder!
        await assertThrows(.keychainUnavailable(errSecUserCanceled)) { try await OAuthAccessTokenCache.forConfigRoot(folder).accessToken(allowKeychainPrompt: true) }
        XCTAssertEqual(reads, 1)
    }

    // MARK: The request

    /// The former account's token is still valid, so no refusal ever comes: by hand, the Keychain must be read again.
    func testByHandAValidTokenInMemoryDoesNotHideTheKeychain() async throws {
        let cache = OAuthAccessTokenCache(credentialsFileURL: file)
        try write(credentials("token-a"))
        _ = try await cache.accessToken(allowKeychainPrompt: false)
        try FileManager.default.removeItem(at: file)
        fillKeychain(["Claude Code-credentials": [("me@example.com", credentials("token-b", plan: "team"))]])
        FakeNetwork.install { request in
            request.url?.path == "/api/oauth/usage" ? (200, [:], #"{"five_hour":{"utilization":11},"seven_day":{"utilization":22}}"#)
                : (200, [:], #"{"account":{"email":"b@example.com"},"organization":{"name":"Corp","plan_display_name":"Team"}}"#)
        }
        let status = try await OAuthLimitsProvider(accessTokenCache: cache).fetch(allowKeychainPrompt: true)
        XCTAssertEqual(status.fiveHour?.utilization, 11)
        XCTAssertEqual(status.accountEmail, "b@example.com")
        XCTAssertEqual(status.accountOrganizationName, "Corp")
        XCTAssertEqual(status.planDisplayName, "Team")
        XCTAssertEqual(status.subscriptionType, "team")
        XCTAssertEqual(FakeNetwork.requests.map { $0.url?.absoluteString }, ["https://api.anthropic.com/api/oauth/usage", "https://api.anthropic.com/api/oauth/profile"])
        for request in FakeNetwork.requests {
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token-b")
            XCTAssertEqual(request.value(forHTTPHeaderField: "anthropic-beta"), "oauth-2025-04-20")
        }
        KeychainReader.resetQueryCountForTesting()
        let next = try await cache.accessToken(allowKeychainPrompt: false)
        XCTAssertEqual(next, "token-b", "kept for the automatic reads")
        XCTAssertEqual(KeychainReader.queryCount, 0)
    }

    func testARefusedTokenIsLookedForOnceMore() async throws {
        try write(credentials("old-token"))
        let file = file, fresh = credentials("new-token")
        FakeNetwork.install { request in
            guard request.value(forHTTPHeaderField: "Authorization") == "Bearer old-token" else { return (200, [:], #"{"five_hour":{"utilization":5}}"#) }
            try Data(fresh.utf8).write(to: file, options: .atomic)
            return (401, [:], "")
        }
        let provider = OAuthLimitsProvider(accessTokenCache: OAuthAccessTokenCache(credentialsFileURL: file))
        let status = try await provider.fetch(allowKeychainPrompt: false)
        XCTAssertEqual(status.fiveHour?.utilization, 5, "Claude Code renewed it meanwhile")

        FakeNetwork.install { _ in (401, [:], "") }
        await assertThrows(.httpStatus(401)) { try await provider.fetch(allowKeychainPrompt: false) }
        XCTAssertEqual(FakeNetwork.requests.count, 1, "the same token is not sent twice")
        XCTAssertEqual(KeychainReader.queryCount, 0)
    }

    func testARateLimitCarriesItsWait() async throws {
        try write(credentials("token"))
        FakeNetwork.install { _ in (429, ["Retry-After": "120"], "") }
        let provider = OAuthLimitsProvider(accessTokenCache: OAuthAccessTokenCache(credentialsFileURL: file))
        await assertThrows(.rateLimited(retryAfter: 120)) { try await provider.fetch(allowKeychainPrompt: false) }
    }

    func testRetryAfterIsInSecondsAndAnHourAtMost() {
        func wait(_ value: String?) -> TimeInterval? {
            LimitsBackoff.retryAfter(HTTPURLResponse(url: URL(string: "https://example.com")!, statusCode: 429, httpVersion: nil, headerFields: value.map { ["Retry-After": $0] })!)
        }
        XCTAssertEqual(["120", " 60 ", "999999", "0", "Wed, 21 Oct 2026 07:28:00 GMT", nil].map(wait), [120, 60, 3600, nil, nil, nil])
        XCTAssertEqual([0, 300, 1800, 3600].map(LimitsBackoff.next), [300, 600, 3600, 3600])
    }

    // MARK: Several names for one login

    private func credential(_ token: String, expired: Bool = false) -> OAuthCredentialData.Credential {
        .init(accessToken: token, expiresAt: Date().addingTimeInterval(expired ? -60 : 3600), subscriptionType: nil, rateLimitTier: nil)
    }

    private func firstUsable(_ a: Result<OAuthCredentialData.Credential, LimitsError>, _ b: Result<OAuthCredentialData.Credential, LimitsError>) -> (Result<String, LimitsError>, [String]) {
        var read: [String] = []
        let result = Result { try OAuthAccessTokenCache.firstUsableCredential(services: ["a", "b"]) { read.append($0); return try ($0 == "a" ? a : b).get() } }
        return (result.map(\.accessToken).mapError { $0 as! LimitsError }, read)
    }

    func testTheFirstLiveCredentialWins() {
        let missing = LimitsError.keychainUnavailable(errSecItemNotFound)
        XCTAssertEqual(firstUsable(.success(credential("A")), .success(credential("B"))).1, ["a"])
        XCTAssertEqual(firstUsable(.failure(missing), .success(credential("B"))).0, .success("B"))
        XCTAssertEqual(firstUsable(.success(credential("A", expired: true)), .success(credential("B"))).0, .success("B"))
        XCTAssertEqual(firstUsable(.success(credential("A", expired: true)), .failure(missing)).0, .success("A"), "better than nothing: it can be said expired")
        XCTAssertEqual(firstUsable(.failure(.keychainInteractionNotAllowed), .failure(missing)).0, .failure(.keychainInteractionNotAllowed))
        XCTAssertEqual(firstUsable(.failure(missing), .failure(.credentialMissingAccountOAuth)).0, .failure(.credentialMissingAccountOAuth))
        XCTAssertEqual(firstUsable(.failure(missing), .failure(missing)).0, .failure(missing))
        for status in [errSecUserCanceled, errSecAuthFailed] {
            let (result, read) = firstUsable(.failure(.keychainUnavailable(status)), .success(credential("B")))
            XCTAssertEqual(result, .failure(.keychainUnavailable(status)))
            XCTAssertEqual(read, ["a"])
        }
    }

    // MARK: What is in an item

    func testExpiryComesInSecondsMillisecondsOrText() {
        func isExpired(_ value: String) -> Bool? { OAuthCredentialData.credential(from: Data(#"{"claudeAiOauth":{"accessToken":"t","expiresAt":\#(value)}}"#.utf8))?.isExpired }
        let later = Int(Date().addingTimeInterval(3600).timeIntervalSince1970), before = later - 7200
        XCTAssertEqual(["\(later)", "\(later * 1000)", "\"\(later)\"", "\(before)", "\(before * 1000)"].map(isExpired), [false, false, false, true, true])
        XCTAssertEqual(OAuthCredentialData.credential(from: Data("{\"claudeAiOauth\":{\"accessToken\":\"t\"}}\n".utf8))?.isExpired, false)
        XCTAssertNil(OAuthCredentialData.credential(from: Data(#"{"claudeAiOauth":{"accessToken":""}}"#.utf8)))
    }

    func testSignedOutIsNotABrokenItem() {
        let missing = [#"{"mcpOAuth":{}}"#, #"{"claudeAiOauth":null}"#, #"{"claudeAiOauth":{}}"#, "{broken"]
        XCTAssertEqual(missing.map { OAuthCredentialData.isAccountOAuthMissing(Data($0.utf8)) }, [true, true, false, false])
    }

    /// macOS refuses to give the data of several items at once, whatever is in the Keychain.
    func testTheListNeverAsksForData() {
        let service = "Claude Code-credentials-dd1118a7"
        let list = OAuthCredentialData.claudeKeychainAccountsQuery(service: service, allowKeychainPrompt: true)
        XCTAssertEqual(list[kSecMatchLimit as String] as? String, kSecMatchLimitAll as String)
        XCTAssertNil(list[kSecReturnData as String])
        let item = OAuthCredentialData.claudeKeychainDataQuery(account: "me", service: service, allowKeychainPrompt: true)
        XCTAssertEqual(item[kSecMatchLimit as String] as? String, kSecMatchLimitOne as String)
        XCTAssertEqual(item[kSecAttrAccount as String] as? String, "me")
        XCTAssertEqual([list, item].map { $0[kSecAttrService as String] as? String }, [service, service])
        XCTAssertNil(item[kSecUseAuthenticationContext as String])
        let quiet = OAuthCredentialData.claudeKeychainDataQuery(account: nil, allowKeychainPrompt: false)
        XCTAssertEqual(quiet[kSecAttrService as String] as? String, "Claude Code-credentials")
        XCTAssertNotNil(quiet[kSecUseAuthenticationContext as String])
        XCTAssertEqual(quiet[kSecUseAuthenticationUI as String] as? String, KeychainNoUIQuery.uiFailPolicy)
    }

    func testTheLikeliestAccountIsReadFirst() {
        func order(_ names: [String], user: String) -> [String] {
            OAuthCredentialData.prioritizedAccountNames(from: names.map { [kSecAttrAccount as String: $0] }, currentUserName: user)
        }
        XCTAssertEqual(order(["unknown", "guest", "dev@company.com", "macuser"], user: "macuser"), ["macuser", "dev@company.com", "guest", "unknown"])
        XCTAssertEqual(order(["UNKNOWN", "MacUser  "], user: "macuser"), ["MacUser", "UNKNOWN"])
        XCTAssertEqual(order(["beta", "alpha", "unknown", "beta", " "], user: "nobody"), ["beta", "alpha", "unknown"])
        XCTAssertEqual(order(["unknown", "@bot", "team@company.com"], user: "unknown"), ["team@company.com", "@bot", "unknown"])
        XCTAssertEqual(OAuthCredentialData.prioritizedAccountNames(from: [kSecAttrAccount as String: "solo"]), ["solo"])
        XCTAssertEqual(OAuthCredentialData.prioritizedAccountNames(from: nil), [])
    }

    // MARK: Whose token it is

    func testAProfileWithoutAnEmailIsDropped() {
        func identity(_ json: String) -> AccountIdentity? { OAuthProfileData.identity(from: Data(json.utf8)) }
        XCTAssertEqual(identity(#"{"account":{"email":"dev@example.com"},"organization":{"name":"Acme","plan_display_name":"  Max  "}}"#),
                       AccountIdentity(email: "dev@example.com", organizationName: "Acme", planDisplayName: "Max"))
        XCTAssertEqual(identity(#"{"account":{"email":"dev@example.com"},"organization":null}"#), AccountIdentity(email: "dev@example.com", organizationName: nil))
        XCTAssertNil(identity(#"{"account":{"email":""},"organization":{"name":"Acme"}}"#))
        XCTAssertNil(identity(#"{"organization":{"name":"Acme"}}"#))
    }

    private actor Calls {
        var tokens: [String] = []
        func add(_ token: String) -> Int { tokens.append(token); return tokens.count }
    }

    func testAProfileIsAskedOncePerToken() async {
        let calls = Calls()
        let cache = OAuthProfileCache { token in _ = await calls.add(token); return AccountIdentity(email: token, organizationName: nil) }
        for token in ["a", "b", "a", "b"] { _ = await cache.identity(accessToken: token) }
        let alternating = await calls.tokens
        XCTAssertEqual(alternating, ["a", "b"])
        for index in 0..<OAuthProfileCache.maxEntries { _ = await cache.identity(accessToken: "t\(index)") }
        _ = await cache.identity(accessToken: "a")
        let all = await calls.tokens
        XCTAssertEqual(all.filter { $0 == "a" }.count, 2, "full, it starts again")
    }

    func testAFailedProfileIsAskedAgain() async {
        let calls = Calls()
        let cache = OAuthProfileCache { token in await calls.add(token) == 1 ? nil : AccountIdentity(email: "late@example.com", organizationName: nil) }
        let first = await cache.identity(accessToken: "t"), second = await cache.identity(accessToken: "t")
        XCTAssertNil(first)
        XCTAssertEqual(second?.email, "late@example.com")
    }
}

/// The folders people sign in from.
final class ClaudeLoginsTests: LimitTestCase {
    private func sign(_ name: String, _ json: String?) throws {
        let url = folder.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        if let json { try Data(json.utf8).write(to: url.appendingPathComponent(".claude.json")) }
    }

    func testExportedFoldersThenTheOnesSomebodyIsSignedInTo() throws {
        let login = #"{"oauthAccount":{"emailAddress":"me@example.com","organizationName":"","organizationUuid":"org"},"projects":{}}"#
        try sign(".claude-work", login)
        try sign(".claude_team", login)
        try sign("configs/claude", nil)
        try sign(".claude", login)
        try sign(".claude-old", #"{"oauthAccount":null}"#)
        try sign(".claude-broken", "{not json")
        try sign(".claude-empty", nil)
        try sign(".claudex", login)
        try Data(#"{"oauthAccount":{"emailAddress":"main@example.com","organizationName":"Corp"}}"#.utf8).write(to: folder.appendingPathComponent(".claude.json"))

        let found = ClaudeLogins.installed(isBundledApp: true, home: folder, configDirValue: { "\(folder.path)/configs/claude, ~/.claude, ~/.claude-work" })
        XCTAssertEqual(found.main?.identity, AccountIdentity(email: "main@example.com", organizationName: "Corp"))
        XCTAssertEqual(found.folders.map { $0.root.path.replacingOccurrences(of: folder.path + "/", with: "") }, ["configs/claude", ".claude-work", ".claude_team"])
        XCTAssertEqual(found.folders.map { $0.login?.identity }, [nil] + Array(repeating: AccountIdentity(email: "me@example.com", organizationName: nil, organizationID: "org"), count: 2))
    }

    func testNothingIsLookedForOutsideTheApp() throws {
        try sign(".claude-work", #"{"oauthAccount":{"emailAddress":"me@example.com"}}"#)
        let found = ClaudeLogins.installed(isBundledApp: false, home: folder, configDirValue: { XCTFail("no shell either"); return nil })
        XCTAssertNil(found.main)
        XCTAssertTrue(found.folders.isEmpty)
    }

    func testTheSavedLoginIsReadAgainOnlyWhenItsFileChanges() throws {
        let file = folder.appendingPathComponent(".claude.json"), stamp = Date(timeIntervalSince1970: 1_790_000_000), folder = folder!
        func save(_ email: String) throws -> String? {
            try Data(#"{"oauthAccount":{"emailAddress":"\#(email)"}}"#.utf8).write(to: file)
            try FileManager.default.setAttributes([.modificationDate: stamp], ofItemAtPath: file.path)
            return ClaudeAccountRoots.savedLogin(in: folder)?.identity?.email
        }
        XCTAssertEqual(try save("aa@example.com"), "aa@example.com")
        XCTAssertEqual(try save("bb@example.com"), "aa@example.com", "same size and date")
        XCTAssertEqual(try save("ccc@example.com"), "ccc@example.com")
        try FileManager.default.removeItem(at: file)
        XCTAssertNil(ClaudeAccountRoots.savedLogin(in: folder))
    }

    /// Claude Code hashes the variable as it was written: with a slash at the end it is another item.
    func testKeychainItemsAreNamedAfterTheFolder() {
        for path in ["/Users/example/.claude-work", "/Users/example/.claude-work/"] {
            XCTAssertEqual(ClaudeAccountRoots.keychainServices(for: URL(fileURLWithPath: path)), ["Claude Code-credentials-dd1118a7", "Claude Code-credentials-16c171f6"])
            XCTAssertEqual(ClaudeAccountRoots.pathKey(for: URL(fileURLWithPath: path)), "dd1118a7")
        }
    }
}
