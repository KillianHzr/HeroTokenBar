import Foundation

/// Reads the limits of an OpenCode Go subscription. Nil: no Go key on this Mac.
protocol OpenCodeGoLimitsProviding: Sendable {
    func fetch() async throws -> OpenCodeGoRateLimitStatus?
}

/// What the console of opencode.ai shows, read with the Go key OpenCode keeps on this Mac.
struct OpenCodeGoRateLimitsProvider: OpenCodeGoLimitsProviding {
    static let usageURL = URL(string: "https://opencode.ai/zen/go/v1/usage")!

    nonisolated(unsafe) static var transportForTesting: LimitTransport.Send?

    private let apiKey: @Sendable () -> String?

    init(apiKey: @escaping @Sendable () -> String? = { LocalAdditionalUsageReader.openCodeAPIKey(integrationID: "opencode-go") }) {
        self.apiKey = apiKey
    }

    func fetch() async throws -> OpenCodeGoRateLimitStatus? {
        guard let key = apiKey() else {
            AppLog.writeIfChanged("opencode-go-limits-key", "opencode go limits: no key")
            return nil
        }
        var request = URLRequest(url: Self.usageURL, timeoutInterval: 10)
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return try await LimitTransport.read(OpenCodeGoRateLimitStatus.self, request, with: Self.transportForTesting)
    }
}

// MARK: The answer

struct OpenCodeGoRateLimitStatus: Decodable, Sendable {
    struct Window: Decodable, Sendable {
        var percent: Double?
        var resetsAt: String?
    }

    var rolling: Window?
    var weekly: Window?
    var monthly: Window?

    init(rolling: Window? = nil, weekly: Window? = nil, monthly: Window? = nil) {
        self.rolling = rolling
        self.weekly = weekly
        self.monthly = monthly
    }

    private enum RootKeys: String, CodingKey { case usage }
    private enum UsageKeys: String, CodingKey { case rolling, weekly, monthly }

    init(from decoder: any Decoder) throws {
        let usage = try decoder.container(keyedBy: RootKeys.self).nestedContainer(keyedBy: UsageKeys.self, forKey: .usage)
        rolling = try? usage.decodeIfPresent(Window.self, forKey: .rolling)
        weekly = try? usage.decodeIfPresent(Window.self, forKey: .weekly)
        monthly = try? usage.decodeIfPresent(Window.self, forKey: .monthly)
    }
}

extension OpenCodeGoRateLimitStatus: LimitAnswer {
    /// The server keeps telling of the last window until a request opens the next one: past its reset, nothing of it is used.
    /// The monthly one follows the subscription's date, hence no length.
    func windows(at now: Date) -> [LimitWindow] {
        func window(_ id: String, _ kind: LimitWindow.Kind, _ raw: Window?, _ span: TimeInterval?) -> LimitWindow? {
            guard let raw, let used = raw.percent else { return nil }
            let reset = raw.resetsAt.flatMap(ISO8601Parser.date(from:)), isOver = reset.map { $0 <= now } ?? false
            return LimitWindow(id: id, kind: kind, used: isOver ? 0 : used, reset: isOver ? nil : reset, span: span)
        }
        return [window("rolling", .session, rolling, LimitSpan.session), window("weekly", .week, weekly, LimitSpan.week),
                window("monthly", .month, monthly, nil)].compactMap { $0 }
    }
}
