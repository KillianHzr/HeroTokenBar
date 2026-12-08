import Foundation

/// Reads the credits of a Grok subscription. Nil: nobody is signed in to the Grok command line.
protocol GrokLimitsProviding: Sendable {
    func fetch() async throws -> GrokCreditStatus?
}

/// What the Grok command line shows for `/usage`, read with the token it keeps in `$GROK_HOME/auth.json`. That token lives a
/// few hours and only Grok renews it: refused, it waits for Grok to run.
struct GrokRateLimitsProvider: GrokLimitsProviding {
    static let usageURL = URL(string: "https://cli-chat-proxy.grok.com/v1/billing?format=credits")!

    nonisolated(unsafe) static var transportForTesting: LimitTransport.Send?

    private let accessToken: @Sendable () -> String?

    init(accessToken: @escaping @Sendable () -> String? = { GrokRateLimitsProvider.accessToken(authFile: LocalUsageReader.grokAuthFile) }) {
        self.accessToken = accessToken
    }

    func fetch() async throws -> GrokCreditStatus? {
        guard let token = accessToken() else {
            AppLog.writeIfChanged("grok-limits-token", "grok limits: nobody signed in")
            return nil
        }
        var request = URLRequest(url: Self.usageURL, timeoutInterval: 10)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return try await LimitTransport.read(GrokCreditStatus.self, request, with: Self.transportForTesting)
    }

    /// The file maps each login to its token (`key`). The one that expires last is the one renewed last.
    static func accessToken(authFile: URL) -> String? {
        guard let data = try? Data(contentsOf: authFile),
              let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        let logins: [(key: String, expires: Date)] = object.values.compactMap { value in
            guard let login = value as? [String: Any],
                  let key = (login["key"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty else { return nil }
            return (key, (login["expires_at"] as? String).flatMap(ISO8601Parser.date(from:)) ?? .distantPast)
        }
        return logins.max { $0.expires < $1.expires }?.key
    }
}

// MARK: The answer

struct GrokCreditStatus: Decodable, Sendable {
    struct Period: Decodable, Sendable {
        /// Kept as a text: a new one must not fail the rest.
        var type: String?
        var start: String?
        var end: String?
    }

    var currentPeriod: Period?
    var creditUsagePercent: Double?

    init(currentPeriod: Period? = nil, creditUsagePercent: Double? = nil) {
        self.currentPeriod = currentPeriod
        self.creditUsagePercent = creditUsagePercent
    }

    private enum RootKeys: String, CodingKey { case config }
    private enum ConfigKeys: String, CodingKey { case currentPeriod, creditUsagePercent }

    init(from decoder: any Decoder) throws {
        let config = try decoder.container(keyedBy: RootKeys.self).nestedContainer(keyedBy: ConfigKeys.self, forKey: .config)
        currentPeriod = try? config.decodeIfPresent(Period.self, forKey: .currentPeriod)
        creditUsagePercent = try? config.decodeIfPresent(Double.self, forKey: .creditUsagePercent)
    }
}

extension GrokCreditStatus: LimitAnswer {
    /// An answer may outlive its period, when the token expired and nothing newer came: none of it counts any more.
    func windows(at now: Date) -> [LimitWindow] {
        guard let used = creditUsagePercent else { return [] }
        let start = currentPeriod?.start.flatMap(ISO8601Parser.date(from:)), end = currentPeriod?.end.flatMap(ISO8601Parser.date(from:))
        let isOver = end.map { $0 <= now } ?? false
        let kind: LimitWindow.Kind = switch currentPeriod?.type {
        case "USAGE_PERIOD_TYPE_WEEKLY": .week
        case "USAGE_PERIOD_TYPE_MONTHLY": .month
        default: .credits
        }
        var span: TimeInterval?
        if let start, let end, end > start { span = end.timeIntervalSince(start) }
        return [LimitWindow(id: "credits", kind: kind, used: isOver ? 0 : used, reset: isOver ? nil : end, span: span)]
    }
}
