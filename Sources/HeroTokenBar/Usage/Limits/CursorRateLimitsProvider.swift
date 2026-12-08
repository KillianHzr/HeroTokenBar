import Foundation

/// Reads the limits of Cursor. Nil: nobody is signed in, or the player turned its API off.
protocol CursorLimitsProviding: Sendable {
    func fetch() async throws -> CursorRateLimitStatus?
}

/// What Cursor's dashboard says of the current month, with the same login as `CursorUsageAPI`.
struct CursorRateLimitsProvider: CursorLimitsProviding {
    static let usageURL = URL(string: "https://api2.cursor.sh/aiserver.v1.DashboardService/GetCurrentPeriodUsage")!

    nonisolated(unsafe) static var transportForTesting: LimitTransport.Send?

    func fetch() async throws -> CursorRateLimitStatus? {
        guard CursorAuthentication.isEnabled else { return nil }
        guard let credential = CursorAuthentication.current() else {
            AppLog.writeIfChanged("cursor-limits-session", "cursor limits: nobody signed in")
            return nil
        }
        do {
            return try await fetchStatus(token: credential.accessToken)
        } catch where LimitsError.isRejection(error) {
            guard let refreshed = await CursorAuthentication.refresh(afterRejecting: credential) else { throw error }
            return try await fetchStatus(token: refreshed.accessToken)
        }
    }

    private func fetchStatus(token: String) async throws -> CursorRateLimitStatus {
        var request = URLRequest(url: Self.usageURL, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.httpBody = Data("{}".utf8)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("1", forHTTPHeaderField: "Connect-Protocol-Version")
        request.setValue("Bearer \(CursorAuthentication.bearerToken(from: token))", forHTTPHeaderField: "Authorization")
        return try await LimitTransport.read(CursorRateLimitStatus.self, request, with: Self.transportForTesting)
    }
}

/// One request and its answer, for the tools whose address takes a plain bearer token. No cookie is sent nor kept.
enum LimitTransport {
    typealias Send = @Sendable (URLRequest) async throws -> (Data, Int)?

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        config.timeoutIntervalForRequest = 10
        return URLSession(configuration: config)
    }()

    /// `send` replaces the network in a test.
    static func read<Answer: Decodable>(_ type: Answer.Type, _ request: URLRequest, with send: Send?) async throws -> Answer {
        guard let (data, status) = try await (send ?? live)(request) else { throw LimitsError.httpStatus(0) }
        if status == 429 { throw LimitsError.rateLimited(retryAfter: nil) }
        guard (200...299).contains(status) else { throw LimitsError.httpStatus(status) }
        return try JSONDecoder().decode(type, from: data)
    }

    private static func live(_ request: URLRequest) async throws -> (Data, Int)? {
        guard AppEnv.allowsLiveLimitsFetch else { throw LimitsError.liveFetchNotPermitted }
        guard let (data, response) = try? await session.data(for: request) else { return nil }
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }
}

// MARK: The answer

struct CursorPlanUsage: Decodable, Sendable {
    var includedSpend: Int?
    var limit: Int?
    var autoPercentUsed: Double?
    var apiPercentUsed: Double?
    var totalPercentUsed: Double?

    var usedPercent: Double? {
        if let totalPercentUsed { return totalPercentUsed }
        guard let limit, limit > 0, let includedSpend else { return nil }
        return Double(includedSpend) / Double(limit) * 100
    }
}

struct CursorRateLimitStatus: Decodable, Sendable {
    var billingCycleEnd: String?
    var planUsage: CursorPlanUsage?

    /// Milliseconds or seconds, as a text.
    var resetDate: Date? {
        guard let epoch = billingCycleEnd.flatMap(Double.init), epoch > 1e9 else { return nil }
        return Date(timeIntervalSince1970: epoch > 1e12 ? epoch / 1000 : epoch)
    }
}

extension CursorRateLimitStatus: LimitAnswer {
    func windows(at now: Date) -> [LimitWindow] {
        // A plan without an allowance has nothing to fill.
        guard let usage = planUsage, (usage.limit ?? 0) > 0 || usage.totalPercentUsed != nil else { return [] }
        return [("month", .month, usage.usedPercent, resetDate), ("auto", .named("Auto"), usage.autoPercentUsed, nil), ("api", .named("API"), usage.apiPercentUsed, nil)]
            .compactMap { (id: String, kind: LimitWindow.Kind, used: Double?, reset: Date?) in used.map { LimitWindow(id: id, kind: kind, used: $0, reset: reset) } }
    }
}
