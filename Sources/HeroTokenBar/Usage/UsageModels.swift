import Foundation

// MARK: - ccusage daily

struct DailyUsage: Decodable, Sendable {
    var date: String
    var inputTokens: Int
    var outputTokens: Int
    var cacheCreationTokens: Int
    var cacheReadTokens: Int
    var totalTokens: Int
    var totalCost: Double
    var costCoverage: CostCoverage = .source
    var usageCost: UsageCost { UsageCost(amount: totalCost, coverage: costCoverage) }
    /// totalTokens per source model when the provider reports it (nil otherwise).
    var models: [String: Int]?
    /// Each model's tokens by kind and cost, from a local read (`LocalUsageReader.monthDailySeries`): the Stats page's
    /// split by model and what the cache saved. Nil when the source does not give it.
    var modelUsage: [String: ModelUsage]?

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // ccusage <=18 reports the day as "date", >=20 as "period"
        date = try c.decodeIfPresent(String.self, forKey: .date)
            ?? c.decodeIfPresent(String.self, forKey: .period) ?? ""
        inputTokens = try c.decodeIfPresent(Int.self, forKey: .inputTokens) ?? 0
        outputTokens = try c.decodeIfPresent(Int.self, forKey: .outputTokens) ?? 0
        cacheCreationTokens = try c.decodeIfPresent(Int.self, forKey: .cacheCreationTokens) ?? 0
        cacheReadTokens = try c.decodeIfPresent(Int.self, forKey: .cacheReadTokens)
            ?? c.decodeIfPresent(Int.self, forKey: .cachedInputTokens) ?? 0
        // Without totalTokens, fall back to the sum of the four token kinds
        totalTokens = try c.decodeIfPresent(Int.self, forKey: .totalTokens)
            ?? (inputTokens + outputTokens + cacheCreationTokens + cacheReadTokens)
        totalCost = try c.decodeIfPresent(Double.self, forKey: .totalCost)
            ?? c.decodeIfPresent(Double.self, forKey: .costUSD) ?? 0
        costCoverage = try c.decodeIfPresent(CostCoverage.self, forKey: .costCoverage)
            ?? (totalTokens == 0 ? .empty : (totalCost > 0 ? .estimate : .unavailable))
        models = try c.decodeIfPresent([String: Int].self, forKey: .models)
    }

    init(date: String, inputTokens: Int, outputTokens: Int,
         cacheCreationTokens: Int, cacheReadTokens: Int, totalTokens: Int, totalCost: Double,
         models: [String: Int]? = nil, costCoverage: CostCoverage = .source,
         modelUsage: [String: ModelUsage]? = nil) {
        self.modelUsage = modelUsage
        self.date = date
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
        self.cacheCreationTokens = cacheCreationTokens
        self.cacheReadTokens = cacheReadTokens
        self.totalTokens = totalTokens
        self.totalCost = totalCost
        self.costCoverage = costCoverage
        self.models = models
    }

    private enum CodingKeys: String, CodingKey {
        case costCoverage
        case date, period, inputTokens, outputTokens, cacheCreationTokens, cacheReadTokens
        case cachedInputTokens, totalTokens, totalCost, costUSD, models
    }
}

/// One model's share of a day: its tokens by kind, and their cost (nil when a part of it is not priced).
struct ModelUsage: Equatable, Sendable {
    var input = 0, output = 0, cacheWrite = 0, cacheRead = 0
    var cost: Double?
    var total: Int { input + output + cacheWrite + cacheRead }

    /// Two shares of one model added up: a cost unknown on either side is unknown.
    static func + (a: ModelUsage, b: ModelUsage) -> ModelUsage {
        ModelUsage(input: a.input + b.input, output: a.output + b.output, cacheWrite: a.cacheWrite + b.cacheWrite,
                   cacheRead: a.cacheRead + b.cacheRead, cost: a.cost.flatMap { x in b.cost.map { x + $0 } })
    }
}

struct DailyReport: Decodable, Sendable {
    var daily: [DailyUsage]

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        daily = try c.decodeIfPresent([DailyUsage].self, forKey: .daily) ?? []
    }

    private enum CodingKeys: String, CodingKey { case daily }
}

// MARK: - ccusage blocks

struct BlockUsage: Decodable, Sendable {
    var id: String
    var startTime: String
    var endTime: String
    var isActive: Bool
    var totalTokens: Int
    var costUSD: Double
    var costCoverage: CostCoverage = .source
    var usageCost: UsageCost { UsageCost(amount: costUSD, coverage: costCoverage) }
    /// burnRate.tokensPerMinute from ccusage blocks, used to estimate how fast usage is being consumed
    var tokensPerMinute: Double?

    var endDate: Date? { ISO8601Parser.date(from: endTime) }

    init(id: String, startTime: String, endTime: String, isActive: Bool,
         totalTokens: Int, costUSD: Double, tokensPerMinute: Double?, costCoverage: CostCoverage = .source) {
        self.id = id
        self.startTime = startTime
        self.endTime = endTime
        self.isActive = isActive
        self.totalTokens = totalTokens
        self.costUSD = costUSD
        self.costCoverage = costCoverage
        self.tokensPerMinute = tokensPerMinute
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
        startTime = try c.decodeIfPresent(String.self, forKey: .startTime) ?? ""
        endTime = try c.decodeIfPresent(String.self, forKey: .endTime) ?? ""
        isActive = try c.decodeIfPresent(Bool.self, forKey: .isActive) ?? false
        totalTokens = try c.decodeIfPresent(Int.self, forKey: .totalTokens) ?? 0
        costUSD = try c.decodeIfPresent(Double.self, forKey: .costUSD) ?? 0
        costCoverage = try c.decodeIfPresent(CostCoverage.self, forKey: .costCoverage)
            ?? (totalTokens == 0 ? .empty : (costUSD > 0 ? .estimate : .unavailable))
        if let burn = try? c.decodeIfPresent(BurnRate.self, forKey: .burnRate) {
            tokensPerMinute = burn.tokensPerMinute
        }
    }

    private struct BurnRate: Decodable {
        var tokensPerMinute: Double?
    }

    private enum CodingKeys: String, CodingKey {
        case costCoverage
        case id, startTime, endTime, isActive, totalTokens, costUSD, burnRate
    }
}

struct BlocksReport: Decodable, Sendable {
    var blocks: [BlockUsage]

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        blocks = try c.decodeIfPresent([BlockUsage].self, forKey: .blocks) ?? []
    }

    private enum CodingKeys: String, CodingKey { case blocks }
}

// MARK: - ccusage weekly / monthly

struct PeriodUsage: Decodable, Sendable {
    /// Week start date ("2026-05-31") or month ("2026-06")
    var period: String
    var totalTokens: Int
    var totalCost: Double
    var costCoverage: CostCoverage = .source
    var usageCost: UsageCost { UsageCost(amount: totalCost, coverage: costCoverage) }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        period = try c.decodeIfPresent(String.self, forKey: .week)
            ?? c.decodeIfPresent(String.self, forKey: .month)
            ?? c.decodeIfPresent(String.self, forKey: .period) ?? ""
        let input = try c.decodeIfPresent(Int.self, forKey: .inputTokens) ?? 0
        let output = try c.decodeIfPresent(Int.self, forKey: .outputTokens) ?? 0
        let cacheW = try c.decodeIfPresent(Int.self, forKey: .cacheCreationTokens) ?? 0
        let cacheR = try c.decodeIfPresent(Int.self, forKey: .cacheReadTokens)
            ?? c.decodeIfPresent(Int.self, forKey: .cachedInputTokens) ?? 0
        totalTokens = try c.decodeIfPresent(Int.self, forKey: .totalTokens)
            ?? (input + output + cacheW + cacheR)
        totalCost = try c.decodeIfPresent(Double.self, forKey: .totalCost)
            ?? c.decodeIfPresent(Double.self, forKey: .costUSD) ?? 0
        costCoverage = try c.decodeIfPresent(CostCoverage.self, forKey: .costCoverage)
            ?? (totalTokens == 0 ? .empty : (totalCost > 0 ? .estimate : .unavailable))
    }

    init(period: String, totalTokens: Int, totalCost: Double, costCoverage: CostCoverage = .source) {
        self.period = period
        self.totalTokens = totalTokens
        self.totalCost = totalCost
        self.costCoverage = costCoverage
    }

    init(period: String, daily: [DailyUsage]) {
        self.period = period
        totalTokens = daily.reduce(0) { $0 + $1.totalTokens }
        totalCost = daily.reduce(0) { $0 + $1.totalCost }
        costCoverage = daily.reduce(into: .empty) { $0.merge($1.costCoverage) }
    }

    private enum CodingKeys: String, CodingKey {
        case costCoverage
        case week, month, period, inputTokens, outputTokens, cacheCreationTokens, cacheReadTokens
        case cachedInputTokens, totalTokens, totalCost, costUSD
    }
}

struct WeeklyReport: Decodable, Sendable {
    var weekly: [PeriodUsage]
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        weekly = try c.decodeIfPresent([PeriodUsage].self, forKey: .weekly) ?? []
    }
    private enum CodingKeys: String, CodingKey { case weekly }
}

struct MonthlyReport: Decodable, Sendable {
    var monthly: [PeriodUsage]
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        monthly = try c.decodeIfPresent([PeriodUsage].self, forKey: .monthly) ?? []
    }
    private enum CodingKeys: String, CodingKey { case monthly }
}

// MARK: - Provider snapshot

struct ProviderSnapshot: Sendable, Identifiable {
    var providerID: String
    var displayName: String
    var today: DailyUsage?
    var activeBlock: BlockUsage?
    var weekTotal: PeriodUsage?
    var monthTotal: PeriodUsage?
    /// This month's day-by-day totals (month start → today, empty days as zeros), or `nil` when
    /// the provider cannot produce a series. Defaulted so existing call sites stay unchanged.
    var monthDaily: [DailyUsage]? = nil
    var fetchedAt: Date
    /// Mirrors `UsageProvider.reportsCost`. Default keeps existing call sites unchanged.
    var reportsCost: Bool = true
    /// Mirrors `ProviderEnrichment.lastUsage`.
    var lastUsage: Date? = nil

    var id: String { providerID }
    var todayTotalTokens: Int { today?.totalTokens ?? 0 }
}

// MARK: - ISO8601 with fractional seconds

enum ISO8601Parser {
    /// resets_at comes with microseconds ("...034464+00:00") or milliseconds ("....303Z"); both are handled.
    static func date(from string: String) -> Date? {
        shared.date(from: string)
    }

    private static let shared = LockedParser()

    /// This is also the per-line timestamp parser for every local session log, so it runs
    /// millions of times on a large history. Allocating an `ISO8601DateFormatter` per call was
    /// the dominant cost of a cold scan. The formatters are non-Sendable and callers (the
    /// provider caches) run concurrently, so one shared pair is kept behind a lock.
    private final class LockedParser: @unchecked Sendable {
        private let lock = NSLock()
        private let fractional: ISO8601DateFormatter
        private let plain: ISO8601DateFormatter

        init() {
            fractional = ISO8601DateFormatter()
            fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            plain = ISO8601DateFormatter()
            plain.formatOptions = [.withInternetDateTime]
        }

        func date(from string: String) -> Date? {
            lock.lock()
            defer { lock.unlock() }
            if let d = fractional.date(from: string) { return d }
            // If the fraction does not have exactly 3 digits, truncate to 3 and retry
            if let dotIndex = string.firstIndex(of: ".") {
                let afterDot = string.index(after: dotIndex)
                if let tzIndex = string[afterDot...].firstIndex(where: { $0 == "+" || $0 == "-" || $0 == "Z" }) {
                    let frac = String(string[afterDot..<tzIndex]).prefix(3)
                    let padded = String(frac).padding(toLength: 3, withPad: "0", startingAt: 0)
                    let rebuilt = String(string[..<dotIndex]) + "." + padded + String(string[tzIndex...])
                    if let d = fractional.date(from: rebuilt) { return d }
                }
            }
            return plain.date(from: string)
        }
    }
}
