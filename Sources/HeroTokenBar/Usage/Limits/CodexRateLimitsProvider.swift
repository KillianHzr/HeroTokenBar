import Foundation

/// Reads the limits of Codex. Nil: Codex is not installed.
protocol CodexLimitsProviding: Sendable {
    func fetch() async throws -> CodexRateLimitStatus?
}

/// Asks the Codex command line itself (`app-server`, `account/rateLimits/read`), which holds its own login. No turn of a
/// model is started.
struct CodexRateLimitsProvider: CodexLimitsProviding {
    let binaryCandidates: [String]

    init(binaryCandidates: [String]? = nil) {
        self.binaryCandidates = binaryCandidates ?? [
            "/Applications/Codex.app/Contents/Resources/codex",
            "\(FileManager.default.homeDirectoryForCurrentUser.path)/.codex/bin/codex",
            "/opt/homebrew/bin/codex",
            "/usr/local/bin/codex",
            // ChatGPT.app carries its own copy, the only one some people have. Last: a real installation wins.
            "/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex",
            "/Applications/ChatGPT.app/Contents/Resources/codex",
        ]
    }

    func fetch() async throws -> CodexRateLimitStatus? {
        // It answers with the player's own login: outside the app, not even the search for it.
        guard AppEnv.allowsLiveLimitsFetch else { throw LimitsError.liveFetchNotPermitted }
        guard let binary = BinaryLocator.resolve("codex", staticPaths: binaryCandidates + BinaryLocator.commonNodeToolPaths("codex")) else { return nil }
        let data = try await JSONRPCProcess.ask(binary: binary, arguments: ["app-server", "--stdio"], lines: Self.requestLines(), responseID: 1)
        return try JSONDecoder().decode(CodexRateLimitStatus.self, from: data)
    }

    static func requestLines() throws -> [String] {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
        let client: [String: Any] = ["name": "hero_token_bar", "title": "HeroTokenBar", "version": version]
        let messages: [[String: Any]] = [
            ["method": "initialize", "id": 0, "params": ["clientInfo": client, "capabilities": ["experimentalApi": true]]],
            ["method": "initialized", "params": [String: Any]()],
            ["method": "account/rateLimits/read", "id": 1, "params": [String: Any]()],
        ]
        return try messages.map { String(decoding: try JSONSerialization.data(withJSONObject: $0), as: UTF8.self) }
    }
}

// MARK: The answer

struct CodexRateLimitWindow: Decodable, Sendable {
    var usedPercent: Int
    var windowDurationMins: Int?
    var resetsAt: Int?

    init(usedPercent: Int, windowDurationMins: Int? = nil, resetsAt: Int? = nil) {
        self.usedPercent = usedPercent
        self.windowDurationMins = windowDurationMins
        self.resetsAt = resetsAt
    }

    private enum CodingKeys: String, CodingKey { case usedPercent, windowDurationMins, resetsAt }

    /// Only the percentage is required: a length or a reset of another shape is unknown, not a reason to drop the window.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        guard let used = try Self.integer(c, .usedPercent) else {
            throw DecodingError.keyNotFound(CodingKeys.usedPercent, .init(codingPath: c.codingPath, debugDescription: "no usedPercent"))
        }
        usedPercent = used
        windowDurationMins = (try? Self.integer(c, .windowDurationMins)) ?? nil
        resetsAt = (try? Self.integer(c, .resetsAt)) ?? nil
    }

    private static func integer(_ c: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys) throws -> Int? {
        if let int = try? c.decodeIfPresent(Int.self, forKey: key) { return int }
        guard let double = try c.decodeIfPresent(Double.self, forKey: key), double.isFinite, abs(double) < 1e15 else { return nil }
        return Int(double.rounded())
    }

    var resetDate: Date? { resetsAt.map { Date(timeIntervalSince1970: TimeInterval($0)) } }
    var span: TimeInterval? { windowDurationMins.flatMap { $0 > 0 ? TimeInterval($0) * 60 : nil } }
}

/// What an administrator lets one person spend.
struct CodexSpendControlLimit: Decodable, Sendable {
    var remainingPercent: Int
    var resetsAt: Int
}

struct CodexRateLimitSnapshot: Decodable, Sendable {
    var limitId: String?
    var limitName: String?
    var primary: CodexRateLimitWindow?
    var secondary: CodexRateLimitWindow?
    var individualLimit: CodexSpendControlLimit?

    init(limitId: String? = nil, limitName: String? = nil, primary: CodexRateLimitWindow? = nil, secondary: CodexRateLimitWindow? = nil,
         individualLimit: CodexSpendControlLimit? = nil) {
        self.limitId = limitId
        self.limitName = limitName
        self.primary = primary
        self.secondary = secondary
        self.individualLimit = individualLimit
    }

    private enum CodingKeys: String, CodingKey { case limitId, limitName, primary, secondary, individualLimit }

    /// Each part on its own: one field Codex reshapes leaves the others.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        limitId = (try? c.decodeIfPresent(String.self, forKey: .limitId)) ?? nil
        limitName = (try? c.decodeIfPresent(String.self, forKey: .limitName)) ?? nil
        primary = (try? c.decodeIfPresent(CodexRateLimitWindow.self, forKey: .primary)) ?? nil
        secondary = (try? c.decodeIfPresent(CodexRateLimitWindow.self, forKey: .secondary)) ?? nil
        individualLimit = (try? c.decodeIfPresent(CodexSpendControlLimit.self, forKey: .individualLimit)) ?? nil
    }

    /// "codex_other" is "Codex other".
    var displayName: String {
        let spaced = (limitName ?? limitId ?? "codex").replacingOccurrences(of: "_", with: " ")
        return spaced.prefix(1).uppercased() + spaced.dropFirst()
    }
}

struct CodexRateLimitStatus: Decodable, Sendable {
    var rateLimits: CodexRateLimitSnapshot
    var rateLimitsByLimitId: [String: CodexRateLimitSnapshot]?

    init(rateLimits: CodexRateLimitSnapshot, rateLimitsByLimitId: [String: CodexRateLimitSnapshot]? = nil) {
        self.rateLimits = rateLimits
        self.rateLimitsByLimitId = rateLimitsByLimitId
    }

    private enum CodingKeys: String, CodingKey { case rateLimits, rateLimitsByLimitId }

    private struct LossySnapshot: Decodable {
        let snapshot: CodexRateLimitSnapshot?
        init(from decoder: any Decoder) throws { snapshot = try? CodexRateLimitSnapshot(from: decoder) }
    }

    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        rateLimits = try c.decode(CodexRateLimitSnapshot.self, forKey: .rateLimits)
        rateLimitsByLimitId = ((try? c.decodeIfPresent([String: LossySnapshot].self, forKey: .rateLimitsByLimitId)) ?? nil)?.compactMapValues(\.snapshot)
    }

    /// The usual limits, then the ones that only the map tells, each once.
    var snapshots: [CodexRateLimitSnapshot] {
        // Codex files a nameless one under "codex".
        let main = rateLimits.limitId ?? "codex"
        return [rateLimits] + (rateLimitsByLimitId ?? [:]).sorted { $0.key < $1.key }
            .filter { $0.key != main && ($0.value.limitId == nil || $0.value.limitId != rateLimits.limitId) }.map(\.value)
    }

    /// Some of it was used, on this Mac or elsewhere.
    var isUsed: Bool { snapshots.contains { ($0.primary?.usedPercent ?? 0) > 0 || ($0.secondary?.usedPercent ?? 0) > 0 } }
}

extension CodexRateLimitStatus: LimitAnswer {
    func windows(at now: Date) -> [LimitWindow] {
        snapshots.enumerated().flatMap { index, bucket in
            let name = bucket.limitId ?? bucket.limitName ?? "codex"
            var out: [LimitWindow] = []
            for (place, window) in [("primary", bucket.primary), ("secondary", bucket.secondary)] {
                guard let window else { continue }
                let kind: LimitWindow.Kind = switch window.windowDurationMins {
                case 300 where index == 0: .session
                case 10_080 where index == 0: .week
                default: .named(bucket.displayName)
                }
                out.append(LimitWindow(id: "\(index).\(name).\(place)", kind: kind, used: Double(window.usedPercent), reset: window.resetDate, span: window.span))
            }
            if let limit = bucket.individualLimit {
                out.append(LimitWindow(id: "\(index).\(name).individual", kind: .credits, used: Double(100 - limit.remainingPercent),
                                       reset: Date(timeIntervalSince1970: TimeInterval(limit.resetsAt))))
            }
            return out
        }
    }
}
