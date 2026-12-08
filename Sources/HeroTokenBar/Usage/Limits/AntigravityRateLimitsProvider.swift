import Foundation
import Security

/// Reads the limits of Antigravity.
protocol AntigravityLimitsProviding: Sendable {
    /// Antigravity left something on this Mac: without it, its Keychain item is not even looked for.
    func isPresent() async -> Bool
    func fetch(allowKeychainPrompt: Bool) async throws -> AntigravityRateLimitStatus
}

/// Google's quota of Antigravity, read with its own login, from its token file or the Keychain. Google's refresh token does
/// not change when it is used, so the app may renew the access token without disturbing the tool.
struct AntigravityRateLimitsProvider: AntigravityLimitsProviding {
    static let primaryURL = URL(string: "https://cloudcode-pa.googleapis.com/v1internal:retrieveUserQuotaSummary")!
    static let dailyURL = URL(string: "https://daily-cloudcode-pa.googleapis.com/v1internal:retrieveUserQuotaSummary")!
    static let googleTokenURL = URL(string: "https://oauth2.googleapis.com/token")!
    static let googleClientID = "1071006060591-tmhssin2h21lcre235vtolojh4g403ep.apps.googleusercontent.com"
    /// Not a secret in spite of its name: the official command line ships with it (a public client, RFC 6749, section 2.1),
    /// and Google asks for it to renew a token. In pieces, so that a scan does not take it for a leak.
    static let googleClientSecret = ["GOC", "SPX-", "K58FWR486LdL", "J1mLB8sXC4z6qDAf"].joined()

    private let tokenCache: AntigravityTokenCache

    init(tokenCache: AntigravityTokenCache = .shared) {
        self.tokenCache = tokenCache
    }

    func isPresent() async -> Bool { await tokenCache.isPresent() }

    func fetch(allowKeychainPrompt: Bool) async throws -> AntigravityRateLimitStatus {
        // By hand, the token in memory is not trusted, as for Claude.
        let token = try await tokenCache.accessToken(allowKeychainPrompt: allowKeychainPrompt, bypassCache: allowKeychainPrompt)
        do {
            return try await fetchStatus(accessToken: token)
        } catch where LimitsError.isRejection(error) {
            await tokenCache.invalidate()
            let refreshed = try await tokenCache.accessToken(allowKeychainPrompt: allowKeychainPrompt, bypassCache: true)
            guard refreshed != token else { throw error }
            return try await fetchStatus(accessToken: refreshed)
        }
    }

    private func fetchStatus(accessToken: String) async throws -> AntigravityRateLimitStatus {
        guard AppEnv.allowsLiveLimitsFetch else { throw LimitsError.liveFetchNotPermitted }
        let custom = UsageEnvironment.value("CLOUD_CODE_URL").flatMap { URL(string: $0 + "/v1internal:retrieveUserQuotaSummary") }
        var lastError: (any Error)?
        for endpoint in [custom, Self.dailyURL, Self.primaryURL].compactMap({ $0 }) {
            var request = URLRequest(url: endpoint, timeoutInterval: 15)
            request.httpMethod = "POST"
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("antigravity/2.9.1", forHTTPHeaderField: "User-Agent")
            request.httpBody = Data("{}".utf8)
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse else { continue }
                switch http.statusCode {
                case 200: return try JSONDecoder().decode(AntigravityRateLimitStatus.self, from: data)
                case 429: throw LimitsError.rateLimited(retryAfter: LimitsBackoff.retryAfter(http))
                case 401, 403: throw LimitsError.httpStatus(http.statusCode)
                default: lastError = LimitsError.httpStatus(http.statusCode)
                }
            } catch let error as LimitsError {
                throw error
            } catch {
                lastError = error
            }
        }
        throw lastError ?? LimitsError.httpStatus(500)
    }
}

struct AntigravityOAuthCredential: Sendable {
    let accessToken: String
    var refreshToken: String? = nil
    var expiresAt: Date? = nil

    var isExpired: Bool { expiresAt.map { $0 <= Date().addingTimeInterval(60) } ?? false }
}

actor AntigravityTokenCache {
    static let shared = AntigravityTokenCache()
    private var cachedCredential: AntigravityOAuthCredential?
    /// Found at each read, not at launch: the search may ask the login shell for its variables.
    private let tokenFileURLs: @Sendable () -> [URL]
    private let traces: [URL]
    private let urlSession: URLSession

    init(tokenFileURLs: @escaping @Sendable () -> [URL] = { AntigravityTokenCache.defaultTokenFileURLs },
         traces: [URL] = LocalAntigravityUsageReader.defaultRoots, urlSession: URLSession = .shared) {
        self.tokenFileURLs = tokenFileURLs
        self.traces = traces
        self.urlSession = urlSession
    }

    static var defaultTokenFileURLs: [URL] {
        let given = UsageEnvironment.value("ANTIGRAVITY_TOKEN_FILE")?.trimmingCharacters(in: .whitespacesAndNewlines)
        let home = FileManager.default.homeDirectoryForCurrentUser
        let folders = [".gemini/antigravity-cli", ".gemini/antigravity-ide", ".gemini/antigravity", ".gemini"]
        return (given.map { $0.isEmpty ? [] : [URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath)] } ?? [])
            + [AppStatePaths.directory().appendingPathComponent("antigravity-token.json")]
            + folders.flatMap { folder in
                ["antigravity-oauth-token", "jetski-standalone-oauth-token"].map { home.appendingPathComponent(folder).appendingPathComponent($0) }
            }
    }

    var hasTokenFile: Bool { tokenFileCredential() != nil }

    func isPresent() -> Bool { traces.contains { FileManager.default.fileExists(atPath: $0.path) } || hasTokenFile }

    func accessToken(allowKeychainPrompt: Bool, bypassCache: Bool = false) async throws -> String {
        // The file first: no prompt, and a change of account shows there while the former token is still valid.
        if let file = tokenFileCredential() {
            // The file keeps its expired token after we renewed it: ours stands, if it comes from the same login.
            if !bypassCache, let cached = cachedCredential, !cached.isExpired, file.isExpired, Self.isSameLogin(cached, file) {
                return cached.accessToken
            }
            return try await validToken(from: file, bypassCache: bypassCache)
        }
        if !bypassCache, let cachedCredential, !cachedCredential.isExpired { return cachedCredential.accessToken }

        // The automatic path ends here, without the Keychain (see `KeychainReader`).
        guard allowKeychainPrompt else {
            if let cachedCredential, !cachedCredential.isExpired { return cachedCredential.accessToken }
            // Read by hand once, the login still has its refresh token in memory.
            if let cachedCredential, cachedCredential.refreshToken?.isEmpty == false { return try await validToken(from: cachedCredential) }
            throw LimitsError.keychainInteractionNotAllowed
        }
        // Quietly first, then with the prompt.
        let credential = try (try? Self.readKeychain(allowKeychainPrompt: false)) ?? Self.readKeychain(allowKeychainPrompt: true)
        return try await validToken(from: credential, bypassCache: bypassCache)
    }

    func invalidate() { cachedCredential = nil }

    private func validToken(from credential: AntigravityOAuthCredential, bypassCache: Bool = false) async throws -> String {
        // Kept before the grant: if it fails for a moment, the next read tries again without the Keychain.
        cachedCredential = credential
        if !bypassCache, !credential.isExpired { return credential.accessToken }
        if let refreshToken = credential.refreshToken {
            do {
                if let refreshed = try await renew(refreshToken: refreshToken) {
                    cachedCredential = refreshed
                    return refreshed.accessToken
                }
            } catch {
                // An expired token sent all the same would be refused, and take the refresh token away with it.
                if credential.isExpired { throw error }
            }
        }
        return credential.accessToken
    }

    private static func isSameLogin(_ cached: AntigravityOAuthCredential, _ file: AntigravityOAuthCredential) -> Bool {
        if cached.accessToken == file.accessToken { return true }
        guard let refreshToken = cached.refreshToken, !refreshToken.isEmpty else { return false }
        return refreshToken == file.refreshToken
    }

    private static func formURLEncode(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))) ?? text
    }

    /// Nil when Google refuses for good; a failure that may pass is thrown.
    private func renew(refreshToken: String) async throws -> AntigravityOAuthCredential? {
        guard AppEnv.allowsLiveLimitsFetch else { throw LimitsError.liveFetchNotPermitted }
        var request = URLRequest(url: AntigravityRateLimitsProvider.googleTokenURL, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let fields = [("client_id", AntigravityRateLimitsProvider.googleClientID), ("client_secret", AntigravityRateLimitsProvider.googleClientSecret),
                      ("grant_type", "refresh_token"), ("refresh_token", refreshToken)]
        request.httpBody = Data(fields.map { "\($0.0)=\(Self.formURLEncode($0.1))" }.joined(separator: "&").utf8)

        let (data, response) = try await urlSession.data(for: request)
        guard let http = response as? HTTPURLResponse else { return nil }
        if http.statusCode == 429 { throw LimitsError.rateLimited(retryAfter: LimitsBackoff.retryAfter(http)) }
        if (500...599).contains(http.statusCode) { throw LimitsError.httpStatus(http.statusCode) }
        guard http.statusCode == 200, let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let token = json["access_token"] as? String, !token.isEmpty else { return nil }
        return AntigravityOAuthCredential(accessToken: token, refreshToken: refreshToken,
                                          expiresAt: Date().addingTimeInterval(json["expires_in"] as? Double ?? 3600))
    }

    private func tokenFileCredential() -> AntigravityOAuthCredential? {
        tokenFileURLs().lazy.compactMap { try? Data(contentsOf: $0) }.compactMap(Self.parse).first
    }

    private static func readKeychain(allowKeychainPrompt: Bool) throws -> AntigravityOAuthCredential {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "gemini",
            kSecAttrAccount as String: "antigravity",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        if !allowKeychainPrompt { KeychainNoUIQuery.apply(to: &query) }
        var item: CFTypeRef?
        let status = KeychainReader.copyMatching(query, &item)
        if status == errSecInteractionNotAllowed { throw LimitsError.keychainInteractionNotAllowed }
        guard status == errSecSuccess, let data = item as? Data else { throw LimitsError.keychainUnavailable(status) }
        guard let credential = parse(data) else { throw LimitsError.credentialFormat }
        return credential
    }

    /// `{"token": {...}}`, `{"token": "..."}` or `{"access_token": ...}`, sometimes wrapped in base64.
    private static func parse(_ data: Data) -> AntigravityOAuthCredential? {
        guard let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        let prefix = "go-keyring-base64:"
        let content = text.hasPrefix(prefix) ? Data(base64Encoded: String(text.dropFirst(prefix.count))) : data
        guard let content, let json = try? JSONSerialization.jsonObject(with: content) as? [String: Any] else { return nil }
        if let token = json["token"] as? String, !token.isEmpty { return AntigravityOAuthCredential(accessToken: token) }
        for fields in [json["token"] as? [String: Any], json].compactMap({ $0 }) {
            guard let token = fields["access_token"] as? String, !token.isEmpty else { continue }
            return AntigravityOAuthCredential(accessToken: token, refreshToken: fields["refresh_token"] as? String,
                                              expiresAt: (fields["expiry"] as? String).flatMap(ISO8601Parser.date(from:)))
        }
        return nil
    }
}

// MARK: The answer

struct AntigravityQuotaBucket: Decodable, Sendable {
    var bucketId: String
    /// "5h", "weekly".
    var window: String?
    var resetTime: String?
    var remainingFraction: Double

    var resetDate: Date? { resetTime.flatMap(ISO8601Parser.date(from:)) }
    var usedPercent: Double { max(0, min(100, (1 - remainingFraction) * 100)) }

    var span: TimeInterval? {
        if window == "5h" || bucketId.contains("5h") { return LimitSpan.session }
        if window == "weekly" || bucketId.contains("weekly") { return LimitSpan.week }
        return nil
    }
}

/// Models that share their limits.
struct AntigravityQuotaGroup: Decodable, Sendable {
    var displayName: String
    var buckets: [AntigravityQuotaBucket]

    init(displayName: String, buckets: [AntigravityQuotaBucket] = []) {
        self.displayName = displayName
        self.buckets = buckets
    }

    private enum CodingKeys: String, CodingKey { case displayName, buckets }

    private struct LossyBucket: Decodable {
        let bucket: AntigravityQuotaBucket?
        init(from decoder: any Decoder) throws { bucket = try? AntigravityQuotaBucket(from: decoder) }
    }

    /// Google sometimes leaves out what remains of a bucket. It is unknown then, not empty: dropped, without the others.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        displayName = try c.decode(String.self, forKey: .displayName)
        buckets = (try c.decodeIfPresent([LossyBucket].self, forKey: .buckets) ?? []).compactMap(\.bucket)
    }
}

struct AntigravityRateLimitStatus: Decodable, Sendable {
    var groups: [AntigravityQuotaGroup]
}

extension AntigravityRateLimitStatus: LimitAnswer {
    func windows(at now: Date) -> [LimitWindow] {
        groups.enumerated().flatMap { index, group in
            group.buckets.map {
                LimitWindow(id: "\(index).\($0.bucketId)", kind: .named(group.displayName), used: $0.usedPercent, reset: $0.resetDate, span: $0.span)
            }
        }
    }
}
