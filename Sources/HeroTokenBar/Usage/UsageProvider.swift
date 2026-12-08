import Foundation

/// Provider extension point: a new source (Gemini, OpenCode, ...) only needs a new implementation of this protocol.
protocol UsageProvider: Sendable {
    var id: String { get }
    var displayName: String { get }
    /// Whether this provider contributes to cost aggregates / per-row cost UI.
    /// Cost provenance distinguishes source records, estimates, and unpriced usage.
    var reportsCost: Bool { get }

    /// Today's total (critical path), the basis of the headline number and the stale check.
    /// nil if the data source is missing or there is no usage today.
    func fetchDaily() async throws -> DailyUsage?

    /// Block and week/month cumulative detail (best effort): slow or failing here does not affect the headline number.
    func fetchEnrichment() async -> ProviderEnrichment

    /// The folders whose files this source reads, watched so that a change is read at once (live usage,
    /// `TokenMeter` reacting to file changes). The same folders the reader scans. Empty: the source is read on the timer only
    /// (an API, a database behind its own shared cache).
    func watchedRoots() async -> [URL]

    /// Every day the logs still tell, read whole and kept nowhere: slow, for once in a game's life.
    func fetchPast() async -> [DailyUsage]
}

extension UsageProvider {
    var reportsCost: Bool { true }
    func watchedRoots() async -> [URL] { [] }
    func fetchPast() async -> [DailyUsage] { [] }
}

/// Result of collecting extra information. If a *OK flag is false the collection failed and the previous value is kept.
struct ProviderEnrichment: Sendable {
    var activeBlock: BlockUsage?
    var blocksOK = false
    var weekTotal: PeriodUsage?
    var monthTotal: PeriodUsage?
    /// Day-by-day totals for the current month (month start → today, empty days as zeros).
    /// Comes out of the same scan as `monthTotal` and is gated by the same `periodsOK`.
    /// `nil` means this provider cannot produce a series; aggregation uses available providers.
    var monthDaily: [DailyUsage]?
    var periodsOK = false
    /// Newest entry with tokens. Unlike week/month totals it does not reset at a calendar boundary,
    /// so it keeps the entry of a provider used recently but not today.
    var lastUsage: Date? = nil
}

extension ProviderEnrichment {
    /// Assembles the whole enrichment, active block, this week, this month, this month's daily
    /// series, from one already-loaded set of entries.
    ///
    /// Every local provider shares this one site. The assembly used to be copied per provider
    /// (twelve near-identical bodies), which invites drift: a field added later gets filled in some copies and not
    /// others, and the gap is invisible in a dev environment that does not use that provider.
    ///
    static func local(entries: [LocalUsageReader.Entry], now: Date = Date()) -> ProviderEnrichment {
        let fmt = LocalUsageReader.localDayFormatter()
        let weekStart = LocalUsageReader.startOfWeek(now)
        let monthStart = LocalUsageReader.startOfMonth(now)

        var result = ProviderEnrichment()
        // Block (burn rate) computation is provider-generic.
        result.activeBlock = LocalUsageReader.activeBlock(entries: entries, now: now)
        result.blocksOK = true

        let week = LocalUsageReader.period(
            entries: entries, periodKey: fmt.string(from: weekStart),
            fromDay: fmt.string(from: weekStart), toDay: fmt.string(from: now))
        let month = LocalUsageReader.period(
            entries: entries, periodKey: LocalUsageReader.monthKey(now),
            fromDay: fmt.string(from: monthStart), toDay: fmt.string(from: now))
        let series = LocalUsageReader.monthDailySeries(entries: entries, now: now)

        result.weekTotal = week
        result.monthTotal = month
        result.monthDaily = series
        result.periodsOK = true
        // Zero-token `<synthetic>` records are not use: an installed-only provider stays hidden.
        result.lastUsage = entries.lazy.filter { $0.total > 0 }.map(\.date).max()
        return result
    }
}
