import Foundation

// The limits read with a claude.ai session key, the cookie of a signed-in browser. This way never opens the Keychain, so
// the automatic reads keep the limits fresh on their own. claude.ai answers with the same shape as the OAuth address; it
// refuses `curl`, so only the app itself can try it for real.

struct SessionKeyHTTPResponse: Sendable {
    let status: Int
    let data: Data
    let retryAfter: TimeInterval?
}

/// One GET to claude.ai, replaced by fixtures in the tests.
protocol SessionKeyHTTPClient: Sendable {
    func get(_ url: URL, sessionKey: String) async throws -> SessionKeyHTTPResponse
}

struct URLSessionSessionKeyClient: SessionKeyHTTPClient {
    /// claude.ai expects a browser, and may refuse a request without an origin.
    private static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 "
        + "(KHTML, like Gecko) Version/17.0 Safari/605.1.15"

    func get(_ url: URL, sessionKey: String) async throws -> SessionKeyHTTPResponse {
        guard AppEnv.allowsLiveLimitsFetch else { throw LimitsError.liveFetchNotPermitted }
        var request = URLRequest(url: url, timeoutInterval: 15)
        // The shared cookies would replace this one, and answer for another account.
        request.httpShouldHandleCookies = false
        request.setValue("sessionKey=\(sessionKey)", forHTTPHeaderField: "Cookie")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("https://claude.ai", forHTTPHeaderField: "Referer")
        request.setValue("https://claude.ai", forHTTPHeaderField: "Origin")
        let (data, response) = try await URLSession.shared.data(for: request)
        let http = response as? HTTPURLResponse
        return SessionKeyHTTPResponse(status: http?.statusCode ?? -1, data: data, retryAfter: http.flatMap(LimitsBackoff.retryAfter))
    }
}

// MARK: The saved key

struct SessionKeyCredential: Codable, Sendable, Equatable {
    var key: String
    /// The organization chosen last: the list is not asked again while it answers.
    var organizationID: String?
    var plan: SessionKeyPlan?
}

/// An organization's plan and name, from its row in the list: the limits come without them.
struct SessionKeyPlan: Codable, Sendable, Equatable {
    var subscriptionType: String?
    var rateLimitTier: String?
    var readAt: Date
    var organizationName: String? = nil
}

extension ClaudeLimitStatus {
    /// Takes what the answer lacks, never what it has.
    mutating func adopt(_ plan: SessionKeyPlan?) {
        guard let plan else { return }
        if subscriptionType == nil { subscriptionType = plan.subscriptionType }
        if rateLimitTier == nil { rateLimitTier = plan.rateLimitTier }
        if accountOrganizationName == nil, let name = plan.organizationName, !name.isEmpty { accountOrganizationName = name }
    }
}

/// The key on the disk: plain JSON that only its owner can read. Not a Keychain item, which would ask for a permission
/// again at each new version of the app, the very thing this key is there to avoid.
struct SessionKeyStore: Sendable {
    let fileURL: URL

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? AppStatePaths.directory().appendingPathComponent("session-key.json")
    }

    /// Another Claude folder's own key, next to the default one.
    static func forConfigRoot(_ root: URL, directory: URL = AppStatePaths.directory()) -> SessionKeyStore {
        SessionKeyStore(fileURL: directory.appendingPathComponent("session-key-\(ClaudeAccountRoots.pathKey(for: root)).json"))
    }

    func load() -> SessionKeyCredential? {
        guard let data = try? Data(contentsOf: fileURL),
              let credential = try? JSONDecoder().decode(SessionKeyCredential.self, from: data), !credential.key.isEmpty else { return nil }
        return credential
    }

    func save(_ credential: SessionKeyCredential) throws {
        let data = try JSONEncoder().encode(credential), ownerOnly: [FileAttributeKey: Any] = [.posixPermissions: NSNumber(value: Int16(0o600))]
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Closed to others before anything is in it, and once more after: that the swap keeps the rights is not promised.
        try? FileManager.default.removeItem(at: fileURL)
        FileManager.default.createFile(atPath: fileURL.path, contents: nil, attributes: ownerOnly)
        try data.write(to: fileURL, options: .atomic)
        try? FileManager.default.setAttributes(ownerOnly, ofItemAtPath: fileURL.path)
    }

    func clear() { try? FileManager.default.removeItem(at: fileURL) }

    /// A pasted key without the spaces and line breaks a browser adds.
    static func normalize(_ raw: String) throws -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("sk-ant-"), (40...2_048).contains(trimmed.count),
              !trimmed.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else { throw LimitsError.sessionKeyMalformed }
        return trimmed
    }
}

/// An organization the key can read.
struct SessionKeyOrganization: Sendable, Identifiable {
    let id: String
    let name: String
    /// False for one signed in to and never used: it answers 0% and no reset.
    let hasUsageData: Bool
    let limits: ClaudeLimitStatus
}

/// What saving a key needs.
protocol SessionKeyManaging: Sendable {
    func credential() -> SessionKeyCredential?
    func organizations(sessionKey: String) async throws -> [SessionKeyOrganization]
    func save(key: String, organizationID: String?) throws
    func clear()
}

// MARK: The provider

struct SessionKeyLimitsProvider: ClaudeLimitsProviding, SessionKeyManaging {
    private static let base = URL(string: "https://claude.ai/api")!
    /// The plan is read once a day, and an hour after a failure: not at every read.
    static let planMaxAge: TimeInterval = 86_400
    static let planRetryDelay: TimeInterval = 3_600

    private let store: SessionKeyStore
    private let http: any SessionKeyHTTPClient
    private let now: @Sendable () -> Date

    init(store: SessionKeyStore = SessionKeyStore(), http: any SessionKeyHTTPClient = URLSessionSessionKeyClient(),
         now: @escaping @Sendable () -> Date = { Date() }) {
        self.store = store
        self.http = http
        self.now = now
    }

    /// The Keychain is not involved, by hand or not.
    func fetch(allowKeychainPrompt: Bool) async throws -> ClaudeLimitStatus {
        guard let credential = store.load() else { throw LimitsError.sessionKeyMissing }
        if let id = credential.organizationID {
            do {
                var limits = try await usage(organizationID: id, sessionKey: credential.key)
                limits.adopt(await plan(organizationID: id, credential: credential))
                limits.organizationID = id
                return limits
            } catch LimitsError.httpStatus(403) {
                // Left or shut out of that organization; the key may still be good for another. A 401 is the key itself.
                AppLog.write("session key: the organization refuses, looking for another")
            }
        }
        let candidates: [SessionKeyOrganization]
        do {
            candidates = try await organizations(sessionKey: credential.key)
        } catch LimitsError.httpStatus(403) {
            // The list belongs to no organization: refused there, the key sees nothing at all. It is dead.
            throw LimitsError.sessionKeyInvalid
        }
        // One in use goes first: the first of the list may be one nobody ever used, at 0% forever.
        guard let picked = candidates.first(where: \.hasUsageData) ?? candidates.first else { throw LimitsError.sessionKeyNoOrganization }
        let plan = SessionKeyPlan(subscriptionType: picked.limits.subscriptionType, rateLimitTier: picked.limits.rateLimitTier,
                                  readAt: now(), organizationName: picked.name)
        remember(SessionKeyCredential(key: credential.key, organizationID: picked.id, plan: plan))
        var limits = picked.limits
        limits.organizationID = picked.id
        if limits.accountOrganizationName == nil { limits.accountOrganizationName = picked.name }
        return limits
    }

    /// The plan saved, read again from the list once it is a day old. The limits stand without it.
    private func plan(organizationID: String, credential: SessionKeyCredential) async -> SessionKeyPlan? {
        let date = now()
        if let saved = credential.plan, saved.organizationName != nil, saved.readAt <= date,
           date.timeIntervalSince(saved.readAt) < Self.planMaxAge { return saved }
        var read: SessionKeyPlan?
        do {
            let response = try await http.get(Self.base.appendingPathComponent("organizations"), sessionKey: credential.key)
            try Self.mapFailure(response)
            read = try Self.decodeRows(response.data).first { $0.uuid == organizationID }?.plan(at: date)
        } catch {
            AppLog.write("session key: no plan, again in an hour: \(LimitsError.summary(of: error))")
        }
        // An empty name means read and not found: an hour before the next try.
        let kept = read ?? SessionKeyPlan(subscriptionType: credential.plan?.subscriptionType, rateLimitTier: credential.plan?.rateLimitTier,
                                          readAt: date.addingTimeInterval(Self.planRetryDelay - Self.planMaxAge),
                                          organizationName: credential.plan?.organizationName ?? "")
        remember(SessionKeyCredential(key: credential.key, organizationID: organizationID, plan: kept))
        return kept
    }

    /// The key may have been replaced or cleared during the read: the old one must not come back.
    private func remember(_ credential: SessionKeyCredential) {
        if store.load()?.key == credential.key { try? store.save(credential) }
    }

    func credential() -> SessionKeyCredential? { store.load() }

    func save(key: String, organizationID: String?) throws {
        try store.save(SessionKeyCredential(key: SessionKeyStore.normalize(key), organizationID: organizationID))
    }

    func clear() { store.clear() }

    /// The organizations the key can read, in claude.ai's order.
    func organizations(sessionKey: String) async throws -> [SessionKeyOrganization] {
        let response = try await http.get(Self.base.appendingPathComponent("organizations"), sessionKey: sessionKey)
        try Self.mapFailure(response)
        let rows = try Self.decodeRows(response.data)
        // Without `chat`, an organization is for the API only and always refuses. One that says nothing is tried.
        var candidates = rows.filter { $0.capabilities?.contains("chat") ?? true }
        if candidates.isEmpty { candidates = rows }
        let found = try await withThrowingTaskGroup(of: (Int, SessionKeyOrganization?).self) { group in
            for (index, row) in candidates.enumerated() {
                group.addTask {
                    do {
                        var limits = try await usage(organizationID: row.uuid, sessionKey: sessionKey)
                        limits.adopt(row.plan(at: now()))
                        return (index, SessionKeyOrganization(id: row.uuid, name: row.name ?? row.uuid,
                                                              hasUsageData: Self.hasUsageData(limits), limits: limits))
                    } catch LimitsError.httpStatus {
                        return (index, nil)
                    }
                }
            }
            return try await group.reduce(into: [(Int, SessionKeyOrganization?)]()) { $0.append($1) }
        }
        return found.sorted { $0.0 < $1.0 }.compactMap(\.1)
    }

    private func usage(organizationID: String, sessionKey: String) async throws -> ClaudeLimitStatus {
        let url = Self.base.appendingPathComponent("organizations").appendingPathComponent(organizationID).appendingPathComponent("usage")
        let response = try await http.get(url, sessionKey: sessionKey)
        try Self.mapFailure(response)
        return try JSONDecoder().decode(ClaudeLimitStatus.self, from: response.data)
    }

    /// A 403 is left to the caller: it may be about one organization only.
    private static func mapFailure(_ response: SessionKeyHTTPResponse) throws {
        switch response.status {
        case 200: return
        case 401: throw LimitsError.sessionKeyInvalid
        case 429: throw LimitsError.rateLimited(retryAfter: response.retryAfter)
        default: throw LimitsError.httpStatus(response.status)
        }
    }

    private static func hasUsageData(_ limits: ClaudeLimitStatus) -> Bool {
        [limits.fiveHour, limits.sevenDay, limits.sevenDayOpus, limits.sevenDaySonnet].contains { ($0?.utilization ?? 0) > 0 || $0?.resetsAt != nil }
            || (limits.limits ?? []).contains { ($0.percent ?? 0) > 0 || $0.resetsAt != nil }
    }

    private struct OrganizationRow: Decodable {
        let uuid: String
        let name: String?
        let capabilities: [String]?
        let rateLimitTier: String?

        enum CodingKeys: String, CodingKey {
            case uuid, name, capabilities
            case rateLimitTier = "rate_limit_tier"
        }

        /// `raven` is what claude.ai calls a team.
        func plan(at date: Date) -> SessionKeyPlan {
            let capabilities = capabilities ?? []
            let type: String? = capabilities.contains("claude_max") || rateLimitTier?.contains("claude_max") == true
                ? "max" : capabilities.contains("claude_pro") ? "pro" : capabilities.contains("raven") ? "team" : nil
            return SessionKeyPlan(subscriptionType: type, rateLimitTier: rateLimitTier, readAt: date, organizationName: name)
        }
    }

    private static func decodeRows(_ data: Data) throws -> [OrganizationRow] {
        do { return try JSONDecoder().decode([OrganizationRow].self, from: data) } catch { throw LimitsError.credentialFormat }
    }
}

// MARK: The chain

/// The session key first, then Claude Code's own login. With only one of the two, it works all the same.
struct ChainedLimitsProvider: ClaudeLimitsProviding {
    let primary: any ClaudeLimitsProviding
    let fallback: any ClaudeLimitsProviding
    /// A 429 of the key is hidden by the fallback's answer: without a wait of its own the key would be asked again at every
    /// read, and stay refused.
    let primaryBackoff = PrimaryBackoff()

    init(primary: any ClaudeLimitsProviding, fallback: any ClaudeLimitsProviding) {
        self.primary = primary
        self.fallback = fallback
    }

    /// When the key is asked again, shared by the copies of one chain.
    final class PrimaryBackoff: @unchecked Sendable {
        private let lock = NSLock()
        private var until: Date?
        private var interval: TimeInterval = 0

        func isWaiting(now: Date = Date()) -> Bool { lock.withLock { until.map { now < $0 } ?? false } }

        func rateLimited(retryAfter: TimeInterval?, now: Date = Date()) {
            lock.withLock {
                interval = LimitsBackoff.next(after: interval)
                until = now.addingTimeInterval(retryAfter ?? interval)
            }
        }

        func answered() { lock.withLock { until = nil; interval = 0 } }
    }

    /// Another Claude folder: its own key, then its own login.
    static func forConfigRoot(_ root: URL, sessionKeyDirectory: URL = AppStatePaths.directory(),
                              http: any SessionKeyHTTPClient = URLSessionSessionKeyClient(),
                              fallback: (any ClaudeLimitsProviding)? = nil) -> ChainedLimitsProvider {
        ChainedLimitsProvider(primary: SessionKeyLimitsProvider(store: .forConfigRoot(root, directory: sessionKeyDirectory), http: http),
                              fallback: fallback ?? OAuthLimitsProvider(accessTokenCache: .forConfigRoot(root)))
    }

    func sessionKeyChanged() { primaryBackoff.answered() }

    func fetch(allowKeychainPrompt: Bool) async throws -> ClaudeLimitStatus {
        do {
            if primaryBackoff.isWaiting() { throw LimitsError.rateLimited(retryAfter: nil) }
            let status = try await primary.fetch(allowKeychainPrompt: allowKeychainPrompt)
            primaryBackoff.answered()
            return status
        } catch {
            let hasKey = error as? LimitsError != .sessionKeyMissing
            if hasKey, !primaryBackoff.isWaiting() {
                if case LimitsError.rateLimited(let retryAfter) = error { primaryBackoff.rateLimited(retryAfter: retryAfter) }
                AppLog.write("session key limits: \(LimitsError.summary(of: error))")
            }
            do {
                // A key is there to avoid the Keychain: dead, it is pasted again, it never brings the prompt back.
                return try await fallback.fetch(allowKeychainPrompt: allowKeychainPrompt && !hasKey)
            } catch let fallbackError {
                // With a key, what happened to it is the useful news.
                throw hasKey ? error : fallbackError
            }
        }
    }
}
