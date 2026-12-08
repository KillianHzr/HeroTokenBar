import Foundation
import Security

/// Reads the limits of one Claude account.
protocol ClaudeLimitsProviding: Sendable {
    func fetch(allowKeychainPrompt: Bool) async throws -> ClaudeLimitStatus
    /// The session key was saved or cleared: the wait a 429 of the former one set is over.
    func sessionKeyChanged()
}

extension ClaudeLimitsProviding {
    func sessionKeyChanged() {}
}

/// The limits read with Claude Code's own login, from its credentials file or the Keychain. The app never renews that
/// token: Claude Code does, when it runs.
struct OAuthLimitsProvider: ClaudeLimitsProviding {
    private static let usageURL = URL(string: "https://api.anthropic.com/api/oauth/usage")!
    private let accessTokenCache: OAuthAccessTokenCache

    /// The `~/.claude` login; the others give `OAuthAccessTokenCache.forConfigRoot(_:)`.
    init(accessTokenCache: OAuthAccessTokenCache = .shared) {
        self.accessTokenCache = accessTokenCache
    }

    func fetch(allowKeychainPrompt: Bool) async throws -> ClaudeLimitStatus {
        // By hand, the token kept in memory is not trusted: still valid, that of the former account would hide forever the
        // one now in the Keychain.
        let token = try await accessTokenCache.accessToken(allowKeychainPrompt: allowKeychainPrompt, bypassCache: allowKeychainPrompt)
        var activeToken = token
        var status: ClaudeLimitStatus
        do {
            status = try await fetchStatus(accessToken: token)
        } catch where LimitsError.isRejection(error) {
            await accessTokenCache.invalidate()
            let refreshed = try await accessTokenCache.accessToken(allowKeychainPrompt: allowKeychainPrompt, bypassCache: true)
            guard refreshed != token else { throw error }
            status = try await fetchStatus(accessToken: refreshed)
            activeToken = refreshed
        }
        // The plan is in the credentials just read, not in the answer.
        let plan = await accessTokenCache.planInfo()
        status.subscriptionType = plan.subscriptionType
        status.rateLimitTier = plan.rateLimitTier
        // Nor is the account. Without it the limits are shown all the same, unnamed.
        if let identity = await OAuthProfileCache.shared.identity(accessToken: activeToken) {
            status.accountEmail = identity.email
            status.accountOrganizationName = identity.organizationName
            status.planDisplayName = identity.planDisplayName
        }
        return status
    }

    private func fetchStatus(accessToken: String) async throws -> ClaudeLimitStatus {
        guard AppEnv.allowsLiveLimitsFetch else { throw LimitsError.liveFetchNotPermitted }
        var request = URLRequest(url: Self.usageURL, timeoutInterval: 15)
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            if http.statusCode == 429 { throw LimitsError.rateLimited(retryAfter: LimitsBackoff.retryAfter(http)) }
            throw LimitsError.httpStatus(http.statusCode)
        }
        return try JSONDecoder().decode(ClaudeLimitStatus.self, from: data)
    }
}

/// Who a token belongs to, asked once per token. A failure is not kept: right after a change of account, the former name
/// would be worse than none.
actor OAuthProfileCache {
    static let shared = OAuthProfileCache()
    static let maxEntries = 8
    private static let profileURL = URL(string: "https://api.anthropic.com/api/oauth/profile")!

    /// By token: several accounts are read in turn. Bounded, since tokens change.
    private var identities: [String: AccountIdentity] = [:]
    private let fetchIdentity: @Sendable (String) async -> AccountIdentity?

    init(fetchIdentity: @escaping @Sendable (String) async -> AccountIdentity? = { await OAuthProfileCache.networkIdentity(accessToken: $0) }) {
        self.fetchIdentity = fetchIdentity
    }

    func identity(accessToken: String) async -> AccountIdentity? {
        if let cached = identities[accessToken] { return cached }
        guard let identity = await fetchIdentity(accessToken) else { return nil }
        if identities.count >= Self.maxEntries { identities.removeAll() }
        identities[accessToken] = identity
        return identity
    }

    static func networkIdentity(accessToken: String) async -> AccountIdentity? {
        guard AppEnv.allowsLiveLimitsFetch else { return nil }
        var request = URLRequest(url: profileURL, timeoutInterval: 15)
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return OAuthProfileData.identity(from: data)
    }
}

enum OAuthProfileData {
    /// Without an email the whole answer is dropped: half a name would mislead.
    static func identity(from data: Data) -> AccountIdentity? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let account = json["account"] as? [String: Any],
              let email = account["email"] as? String, !email.isEmpty else { return nil }
        let organization = json["organization"] as? [String: Any]
        return AccountIdentity(email: email, organizationName: nonEmpty(organization?["name"]),
                               planDisplayName: nonEmpty(organization?["plan_display_name"]))
    }

    private static func nonEmpty(_ value: Any?) -> String? {
        guard let trimmed = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}

/// The token of one Claude login. It stays in memory: an item of our own in the Keychain would prompt again at each new
/// version of the app, whose signature changes.
actor OAuthAccessTokenCache {
    static let shared = OAuthAccessTokenCache()
    private var cachedCredential: OAuthCredentialData.Credential?
    private let credentialsFileURL: URL
    private let keychainServices: [String]
    private let isDefaultRoot: Bool

    init(credentialsFileURL: URL? = nil, keychainServices: [String] = [OAuthCredentialData.claudeKeychainService]) {
        self.credentialsFileURL = credentialsFileURL
            ?? ClaudeAccountRoots.credentialsFileURL(for: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude"))
        self.keychainServices = keychainServices
        isDefaultRoot = keychainServices == [OAuthCredentialData.claudeKeychainService]
    }

    static func forConfigRoot(_ root: URL) -> OAuthAccessTokenCache {
        OAuthAccessTokenCache(credentialsFileURL: ClaudeAccountRoots.credentialsFileURL(for: root),
                              keychainServices: ClaudeAccountRoots.keychainServices(for: root))
    }

    func accessToken(allowKeychainPrompt: Bool, bypassCache: Bool = false) throws -> String {
        // The file before the memory: `/login` to another account rewrites it while the former token is still valid.
        if let credential = Self.readCredentialsFile(credentialsFileURL) {
            cachedCredential = credential
            return credential.accessToken
        }
        if !bypassCache, let cachedCredential, !cachedCredential.isExpired { return cachedCredential.accessToken }

        // The automatic path ends here: the Keychain is opened by hand only (see `KeychainReader`).
        guard allowKeychainPrompt else {
            throw isAccountMissingFromFile ? LimitsError.credentialMissingAccountOAuth : .keychainInteractionNotAllowed
        }
        // Quietly first: it works if "Always Allow" was chosen once. Then with the prompt that offers it.
        if let credential = readKeychainSilently() {
            cachedCredential = credential
            return credential.accessToken
        }
        let credential = try Self.firstUsableCredential(services: keychainServices) {
            try Self.readKeychain(service: $0, allowKeychainPrompt: true)
        }
        cachedCredential = credential
        return credential.accessToken
    }

    /// Nil when it is not allowed yet, and for an expired token too: another service name may hold a live one behind a prompt.
    private func readKeychainSilently() -> OAuthCredentialData.Credential? {
        do {
            let credential = try Self.firstUsableCredential(services: keychainServices) {
                try Self.readKeychain(service: $0, allowKeychainPrompt: false)
            }
            return credential.isExpired ? nil : credential
        } catch LimitsError.keychainInteractionNotAllowed {
            return nil
        } catch {
            AppLog.write("claude keychain, quietly: \(LimitsError.summary(of: error))")
            return nil
        }
    }

    /// A folder's login may sit under several service names: the first live credential wins, an expired one is better than
    /// none, any other failure moves on. A prompt closed or failed stops there, so that it never opens the next one.
    static func firstUsableCredential(services: [String],
                                      read: (String) throws -> OAuthCredentialData.Credential) throws -> OAuthCredentialData.Credential {
        var expired: OAuthCredentialData.Credential?
        var failure: (any Error)?
        for service in services {
            do {
                let credential = try read(service)
                if !credential.isExpired { return credential }
                if expired == nil { expired = credential }
            } catch where LimitsError.isPromptDeclined(error) {
                throw error
            } catch {
                // A missing item is the least telling failure: any other one is kept instead.
                if failure == nil || failure as? LimitsError == .keychainUnavailable(errSecItemNotFound) { failure = error }
            }
        }
        if let expired { return expired }
        throw failure ?? LimitsError.keychainUnavailable(errSecItemNotFound)
    }

    /// The plan of the credential last used.
    func planInfo() -> (subscriptionType: String?, rateLimitTier: String?) {
        (cachedCredential?.subscriptionType, cachedCredential?.rateLimitTier)
    }

    func invalidate() { cachedCredential = nil }

    /// The file is there without the account's login: signing in again is the answer. Not judged for the default file when
    /// `CLAUDE_CONFIG_DIR` is set, since an old one left behind says nothing of the real login.
    private var isAccountMissingFromFile: Bool {
        guard let data = try? Data(contentsOf: credentialsFileURL), OAuthCredentialData.isAccountOAuthMissing(data) else { return false }
        return !isDefaultRoot || LocalUsageReader.shellAwareClaudeConfigDir() == nil
    }

    private static func readCredentialsFile(_ url: URL) -> OAuthCredentialData.Credential? {
        guard let data = try? Data(contentsOf: url),
              let credential = OAuthCredentialData.credential(from: data), !credential.isExpired else { return nil }
        return credential
    }

    /// In two steps, the names of the accounts then their data one by one: macOS refuses to give the data of several items
    /// at once.
    private static func readKeychain(service: String, allowKeychainPrompt: Bool) throws -> OAuthCredentialData.Credential {
        var item: CFTypeRef?
        let listed = KeychainReader.copyMatching(
            OAuthCredentialData.claudeKeychainAccountsQuery(service: service, allowKeychainPrompt: allowKeychainPrompt), &item)
        if listed == errSecInteractionNotAllowed { throw LimitsError.keychainInteractionNotAllowed }
        if listed == errSecItemNotFound { throw LimitsError.keychainUnavailable(listed) }
        let accounts = listed == errSecSuccess ? OAuthCredentialData.prioritizedAccountNames(from: item) : []

        // No name to be had: one read without an account still finds the usual single item.
        var isAccountMissing = false
        var lastStatus = listed
        for account in accounts.isEmpty ? [nil] : accounts.map(Optional.some) {
            var item: CFTypeRef?
            let status = KeychainReader.copyMatching(
                OAuthCredentialData.claudeKeychainDataQuery(account: account, service: service, allowKeychainPrompt: allowKeychainPrompt), &item)
            if status == errSecInteractionNotAllowed { throw LimitsError.keychainInteractionNotAllowed }
            // Closed or failed: no second prompt for the next account.
            if status == errSecUserCanceled || status == errSecAuthFailed { throw LimitsError.keychainUnavailable(status) }
            lastStatus = status
            guard status == errSecSuccess, let data = item as? Data else { continue }
            if let credential = OAuthCredentialData.credential(from: data) { return credential }
            if OAuthCredentialData.isAccountOAuthMissing(data) { isAccountMissing = true }
        }
        if isAccountMissing { throw LimitsError.credentialMissingAccountOAuth }
        throw lastStatus == errSecSuccess ? LimitsError.credentialFormat : .keychainUnavailable(lastStatus)
    }
}

enum OAuthCredentialData {
    static let claudeKeychainService = "Claude Code-credentials"

    /// The accounts of a service, without their data: asked together, macOS answers errSecParam, whatever is in there.
    static func claudeKeychainAccountsQuery(service: String = claudeKeychainService, allowKeychainPrompt: Bool) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll,
        ]
        if !allowKeychainPrompt { KeychainNoUIQuery.apply(to: &query) }
        return query
    }

    /// The data of one item; `account` nil takes the service's first.
    static func claudeKeychainDataQuery(account: String?, service: String = claudeKeychainService, allowKeychainPrompt: Bool) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        if let account { query[kSecAttrAccount as String] = account }
        if !allowKeychainPrompt { KeychainNoUIQuery.apply(to: &query) }
        return query
    }

    static func accountNames(from item: Any?) -> [String] {
        let rows = item as? [[String: Any]] ?? (item as? [String: Any]).map { [$0] } ?? []
        var seen = Set<String>()
        return rows.compactMap { ($0[kSecAttrAccount as String] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    /// The likeliest owner of the account's login first, so that one prompt is enough: Claude Code files it under the Mac's
    /// user name, and the logins of MCP servers under "unknown".
    static func prioritizedAccountNames(from item: Any?, currentUserName: String = NSUserName()) -> [String] {
        let user = currentUserName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return accountNames(from: item).enumerated()
            .sorted { (priority($0.element, user: user), $0.offset) < (priority($1.element, user: user), $1.offset) }
            .map(\.element)
    }

    private static func priority(_ account: String, user: String) -> Int {
        let name = account.lowercased()
        if name == "unknown" || name == "none" { return 3 }
        if name == user { return 0 }
        return name.contains("@") && name.contains(".") && !name.hasPrefix("@") && !name.hasSuffix("@") ? 1 : 2
    }

    struct Credential {
        let accessToken: String
        let expiresAt: Date?
        let subscriptionType: String?
        let rateLimitTier: String?

        var isExpired: Bool { expiresAt.map { $0 <= Date().addingTimeInterval(60) } ?? false }
    }

    /// Sound JSON without the account's login. An explicit null counts as none, hence the cast.
    static func isAccountOAuthMissing(_ data: Data) -> Bool {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        return json["claudeAiOauth"] as? [String: Any] == nil
    }

    static func credential(from data: Data) -> Credential? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let oauth = json["claudeAiOauth"] as? [String: Any],
              let token = oauth["accessToken"] as? String, !token.isEmpty else { return nil }
        return Credential(accessToken: token, expiresAt: expiresAt(from: oauth["expiresAt"]),
                          subscriptionType: oauth["subscriptionType"] as? String, rateLimitTier: oauth["rateLimitTier"] as? String)
    }

    /// Seconds or milliseconds, a number or a text.
    private static func expiresAt(from raw: Any?) -> Date? {
        guard let value = (raw as? NSNumber)?.doubleValue ?? (raw as? String).flatMap(Double.init), value > 0 else { return nil }
        return Date(timeIntervalSince1970: value > 10_000_000_000 ? value / 1000 : value)
    }
}
