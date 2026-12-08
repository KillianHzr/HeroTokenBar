import XCTest
@testable import HeroTokenBar

final class AntigravityLimitsTests: LimitTestCase {
    private var file: URL { folder.appendingPathComponent("antigravity-oauth-token") }

    private func cache() -> AntigravityTokenCache {
        let file = file
        return AntigravityTokenCache(tokenFileURLs: { [file] }, traces: [folder.appendingPathComponent("conversations")], urlSession: FakeNetwork.session())
    }

    private func token(_ access: String, refresh: String? = nil, expiry: String? = nil) -> String {
        let fields = [#""access_token":"\#(access)""#, refresh.map { #""refresh_token":"\#($0)""# }, expiry.map { #""expiry":"\#($0)""# }].compactMap { $0 }
        return #"{"auth_method":"oauth","token":{\#(fields.joined(separator: ","))}}"#
    }

    private func write(_ text: String) throws { try Data(text.utf8).write(to: file, options: .atomic) }

    private func fillKeychain(_ text: String) {
        KeychainReader.copyMatchingForTesting = { query, result in
            guard query[kSecAttrService as String] as? String == "gemini", query[kSecAttrAccount as String] as? String == "antigravity" else { return errSecItemNotFound }
            result = Data(text.utf8) as CFData
            return errSecSuccess
        }
    }

    // MARK: The token

    func testEveryShapeOfTheFileIsRead() async throws {
        let cache = cache(), nested = token("d", expiry: "2099-01-01T00:00:00Z")
        var read: [String] = []
        for text in [#"{"token":"a"}"#, #"{"access_token":"b","refresh_token":"r","expiry":"2099-01-01T00:00:00Z"}"#, token("c"),
                     "go-keyring-base64:" + Data(nested.utf8).base64EncodedString() + "\n"] {
            try write(text)
            read.append(try await cache.accessToken(allowKeychainPrompt: false))
        }
        XCTAssertEqual(read, ["a", "b", "c", "d"], "and a change of account is followed at once")
        try FileManager.default.removeItem(at: file)
        let kept = try await cache.accessToken(allowKeychainPrompt: false)
        XCTAssertEqual(kept, "d")
        XCTAssertEqual(KeychainReader.queryCount, 0)
    }

    func testAnExpiredFileIsRenewedOnce() async throws {
        FakeNetwork.install { _ in (200, [:], #"{"access_token":"renewed","expires_in":3600,"token_type":"Bearer"}"#) }
        try write(token("old", refresh: "1//refresh", expiry: "2020-01-01T00:00:00Z"))
        let cache = cache()
        for _ in 0..<2 {
            let token = try await cache.accessToken(allowKeychainPrompt: false)
            XCTAssertEqual(token, "renewed")
        }
        XCTAssertEqual(FakeNetwork.requests.count, 1, "the file still holds the old one: ours stands")
        let request = try XCTUnwrap(FakeNetwork.requests.first), body = FakeNetwork.body(of: request)
        XCTAssertEqual(request.url, AntigravityRateLimitsProvider.googleTokenURL)
        XCTAssertEqual(request.httpMethod, "POST")
        for part in ["grant_type=refresh_token", "refresh_token=1%2F%2Frefresh", "client_id=\(AntigravityRateLimitsProvider.googleClientID)", "client_secret="] { XCTAssertTrue(body.contains(part), part) }
    }

    /// The new account's token is about to expire: the former one's, still good, must not answer for it.
    func testAChangeOfAccountNeverFallsBackToTheFormerOne() async throws {
        let formatter = ISO8601DateFormatter(), cache = cache()
        try write(token("a", refresh: "refresh-a", expiry: formatter.string(from: Date().addingTimeInterval(3600))))
        _ = try await cache.accessToken(allowKeychainPrompt: false)
        try write(token("b", expiry: formatter.string(from: Date().addingTimeInterval(30))))
        let second = try await cache.accessToken(allowKeychainPrompt: false)
        XCTAssertEqual(second, "b")
    }

    func testARefusedGrantLeavesTheTokenToTheServer() async throws {
        FakeNetwork.install { _ in (400, [:], #"{"error":"invalid_grant"}"#) }
        try write(token("original", refresh: "r", expiry: "2020-01-01T00:00:00Z"))
        let kept = try await cache().accessToken(allowKeychainPrompt: false)
        XCTAssertEqual(kept, "original")
    }

    /// Read by hand once, the login renews itself without the Keychain, and a failure that passes does not lose it.
    func testAfterThePlayerTheAutomaticReadsNeedNoKeychain() async throws {
        fillKeychain(token("expired", refresh: "refresh", expiry: "2020-01-01T00:00:00Z"))
        nonisolated(unsafe) var grant: (Int, [String: String], String)? = (200, [:], #"{"access_token":"first","expires_in":30}"#)
        FakeNetwork.install { _ in
            guard let grant else { throw URLError(.timedOut) }
            return grant
        }
        let cache = cache()
        await assertThrows(.keychainInteractionNotAllowed) { try await cache.accessToken(allowKeychainPrompt: false) }
        XCTAssertEqual(KeychainReader.queryCount, 0)
        let byHand = try await cache.accessToken(allowKeychainPrompt: true, bypassCache: true)
        XCTAssertEqual(byHand, "first")
        KeychainReader.resetQueryCountForTesting()

        grant = (503, [:], "")
        await assertThrows(.httpStatus(503)) { try await cache.accessToken(allowKeychainPrompt: false) }
        grant = (429, ["Retry-After": "17"], "")
        await assertThrows(.rateLimited(retryAfter: 17)) { try await cache.accessToken(allowKeychainPrompt: false) }
        grant = nil
        do {
            _ = try await cache.accessToken(allowKeychainPrompt: false)
            XCTFail("an expired token must not be sent")
        } catch { XCTAssertEqual((error as? URLError)?.code, .timedOut) }
        grant = (200, [:], #"{"access_token":"second","expires_in":3600}"#)
        let later = try await cache.accessToken(allowKeychainPrompt: false)
        XCTAssertEqual(later, "second")
        XCTAssertEqual(KeychainReader.queryCount, 0)
    }

    func testByHandAValidTokenSurvivesAGrantThatFails() async throws {
        fillKeychain(token("valid", refresh: "refresh", expiry: "2099-01-01T00:00:00Z"))
        FakeNetwork.install { _ in (503, [:], "") }
        let byHand = try await cache().accessToken(allowKeychainPrompt: true, bypassCache: true)
        XCTAssertEqual(byHand, "valid")
        XCTAssertEqual(FakeNetwork.requests.count, 1)
    }

    // MARK: The request

    func testTheDailyAddressThenTheUsualOne() async throws {
        try write(token("access"))
        FakeNetwork.install { $0.url == AntigravityRateLimitsProvider.dailyURL ? (500, [:], "") : (200, [:], #"{"groups":[{"displayName":"Gemini Models","buckets":[]}]}"#) }
        let provider = AntigravityRateLimitsProvider(tokenCache: cache())
        let status = try await provider.fetch(allowKeychainPrompt: false)
        XCTAssertEqual(status.groups.map(\.displayName), ["Gemini Models"])
        XCTAssertEqual(FakeNetwork.requests.map(\.url).suffix(2), [AntigravityRateLimitsProvider.dailyURL, AntigravityRateLimitsProvider.primaryURL])
        let request = try XCTUnwrap(FakeNetwork.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer access")
        XCTAssertEqual(request.value(forHTTPHeaderField: "User-Agent"), "antigravity/2.9.1")

        FakeNetwork.install { _ in (429, ["Retry-After": "60"], "") }
        await assertThrows(.rateLimited(retryAfter: 60)) { try await provider.fetch(allowKeychainPrompt: false) }
        XCTAssertEqual(FakeNetwork.requests.count, 1, "a refusal is not tried elsewhere")
        FakeNetwork.install { _ in (401, [:], "") }
        await assertThrows(.httpStatus(401)) { try await provider.fetch(allowKeychainPrompt: false) }
    }

    // MARK: Is it here

    func testItIsHereWhenItLeftAnything() async throws {
        let cache = cache()
        var isPresent = await cache.isPresent()
        XCTAssertFalse(isPresent)
        try write(token("access"))
        isPresent = await cache.isPresent()
        XCTAssertTrue(isPresent)
        try FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("conversations"), withIntermediateDirectories: true)
        isPresent = await cache.isPresent()
        XCTAssertTrue(isPresent)
        XCTAssertEqual(KeychainReader.queryCount, 0)
    }

    func testTheUsualPlacesOfItsToken() {
        let paths = AntigravityTokenCache.defaultTokenFileURLs.map(\.path)
        for folder in [".gemini/antigravity-cli", ".gemini/antigravity-ide", ".gemini/antigravity", ".gemini"] {
            for name in ["antigravity-oauth-token", "jetski-standalone-oauth-token"] { XCTAssertTrue(paths.contains { $0.hasSuffix("/\(folder)/\(name)") }, "\(folder)/\(name)") }
        }
        XCTAssertEqual(AntigravityRateLimitsProvider.googleClientSecret.count, 35)
    }
}
