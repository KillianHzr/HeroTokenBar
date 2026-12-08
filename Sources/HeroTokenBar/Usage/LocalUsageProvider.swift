import Foundation

/// Claude provider based on parsing local logs directly (replaces ccusage).
struct LocalClaudeProvider: UsageProvider {
    let id = "claude_code"
    let displayName = "Claude Code"

    func fetchDaily() async throws -> DailyUsage? {
        let now = Date()
        let entries = await LocalUsageCache.shared.claudeEntries(modifiedSince: Calendar.current.startOfDay(for: now))
        return LocalUsageReader.daily(entries: entries, localDay: LocalUsageReader.todayKey())
    }

    func fetchEnrichment() async -> ProviderEnrichment {
        let now = Date()
        // One scan yields block, week, month and daily data; the lower bound is the earliest start of the three windows (absorbs the month-start boundary).
        let entries = await LocalUsageCache.shared.claudeEntries(
            modifiedSince: LocalUsageReader.enrichmentScanStart(now: now))
        return .local(entries: entries, now: now)
    }

    func watchedRoots() async -> [URL] { await LocalUsageCache.shared.claudeScanRoots() }

    func fetchPast() async -> [DailyUsage] { LocalUsageReader.everyDay(entries: LocalUsageReader.claudeEntries(modifiedSince: .distantPast, roots: await LocalUsageCache.shared.claudeScanRoots())) }
}

/// Gemini CLI provider based on parsing local logs directly.
/// Data exists only when sessions are in ~/.gemini/tmp/<hash>/chats/ (otherwise no snapshot is produced).
/// The Antigravity CLI lives under the same ~/.gemini/ but is a separate provider (`LocalAntigravityProvider`).
struct LocalGeminiProvider: UsageProvider {
    let id = "gemini"
    let displayName = "Gemini"

    func fetchDaily() async throws -> DailyUsage? {
        let now = Date()
        let entries = await LocalUsageCache.shared.geminiEntries(modifiedSince: Calendar.current.startOfDay(for: now))
        return LocalUsageReader.daily(entries: entries, localDay: LocalUsageReader.todayKey())
    }

    func fetchEnrichment() async -> ProviderEnrichment {
        let now = Date()
        let entries = await LocalUsageCache.shared.geminiEntries(
            modifiedSince: LocalUsageReader.enrichmentScanStart(now: now))
        return .local(entries: entries, now: now)
    }

    func watchedRoots() async -> [URL] { await LocalUsageCache.shared.geminiScanRoots() }

    func fetchPast() async -> [DailyUsage] { LocalUsageReader.everyDay(entries: LocalUsageReader.geminiEntries(modifiedSince: .distantPast)) }
}

/// Antigravity CLI provider based on parsing the local conversation DB directly.
/// It only shares the parent ~/.gemini/ directory with the Gemini CLI; the storage format is completely different: one
/// SQLite file per conversation, with the token ledger inside a protobuf blob (see `LocalAntigravityUsageReader`).
/// If unused, no snapshot is produced.
/// The source has no cost field; unpriced usage is shown as unavailable.
struct LocalAntigravityProvider: UsageProvider {
    let id = "antigravity"
    let displayName = "Antigravity"

    func fetchDaily() async throws -> DailyUsage? {
        let entries = await LocalAntigravityUsageCache.shared.entries()
        return LocalUsageReader.daily(entries: entries, localDay: LocalUsageReader.todayKey())
    }

    func fetchEnrichment() async -> ProviderEnrichment {
        let now = Date()
        let entries = await LocalAntigravityUsageCache.shared.entries()
        return .local(entries: entries, now: now)
    }
}

/// Grok CLI provider (official xAI Grok CLI) based on parsing local logs directly.
/// Data exists only when sessions are in ~/.grok/sessions/<id>/updates.jsonl (otherwise no snapshot is produced).
struct LocalGrokProvider: UsageProvider {
    let id = "grok"
    let displayName = "Grok"

    func fetchDaily() async throws -> DailyUsage? {
        let now = Date()
        let entries = await LocalUsageCache.shared.grokEntries(modifiedSince: Calendar.current.startOfDay(for: now))
        return LocalUsageReader.daily(entries: entries, localDay: LocalUsageReader.todayKey())
    }

    func fetchEnrichment() async -> ProviderEnrichment {
        let now = Date()
        let entries = await LocalUsageCache.shared.grokEntries(
            modifiedSince: LocalUsageReader.enrichmentScanStart(now: now))
        return .local(entries: entries, now: now)
    }

    func watchedRoots() async -> [URL] { await LocalUsageCache.shared.grokScanRoots() }
}

/// Codex provider based on parsing local logs directly. (Weekly = sum of daily.)
struct LocalCodexProvider: UsageProvider {
    let id = "codex"
    let displayName = "Codex"
    var cache: LocalUsageCache = .shared

    func fetchDaily() async throws -> DailyUsage? {
        let now = Date()
        let entries = await cache.codexEntries(modifiedSince: Calendar.current.startOfDay(for: now))
        return LocalUsageReader.daily(entries: entries, localDay: LocalUsageReader.todayKey())
    }

    func fetchEnrichment() async -> ProviderEnrichment {
        let now = Date()
        let entries = await cache.codexEntries(
            modifiedSince: LocalUsageReader.enrichmentScanStart(now: now))
        return .local(entries: entries, now: now)
    }

    func watchedRoots() async -> [URL] { await cache.codexScanRoots() }

    func fetchPast() async -> [DailyUsage] { LocalUsageReader.everyDay(entries: LocalUsageReader.codexEntries(modifiedSince: .distantPast)) }
}

/// Local pi agent session usage. Reasoning is folded into output.
struct LocalPiProvider: UsageProvider {
    let id = "pi"
    let displayName = "Pi"
    /// Cache seam: defaults to the shared cache (real logs); only tests inject a fixture root.
    let cache: LocalUsageCache

    init(cache: LocalUsageCache = .shared) { self.cache = cache }

    func fetchDaily() async throws -> DailyUsage? {
        let now = Date()
        let entries = await cache.piEntries(
            modifiedSince: Calendar.current.startOfDay(for: now))
        return LocalUsageReader.daily(entries: entries, localDay: LocalUsageReader.todayKey(), includeModels: true)
    }

    func fetchEnrichment() async -> ProviderEnrichment {
        let now = Date()
        let entries = await cache.piEntries(
            modifiedSince: LocalUsageReader.enrichmentScanStart(now: now))
        return .local(entries: entries, now: now)
    }

    func watchedRoots() async -> [URL] { await cache.piScanRoots() }
}

/// Local-log parsing based omp (oh-my-pi) provider.
/// Data appears only when sessions exist under ~/.omp/agent/sessions/<cwd>/<ts>_<uuid>.jsonl (otherwise no snapshot → hidden in the UI).
struct LocalOmpProvider: UsageProvider {
    let id = "omp"
    let displayName = "omp"
    /// Cache seam: defaults to the shared cache (real logs); only tests inject a fixture root.
    let cache: LocalUsageCache

    init(cache: LocalUsageCache = .shared) { self.cache = cache }

    func fetchDaily() async throws -> DailyUsage? {
        let now = Date()
        let entries = await cache.ompEntries(modifiedSince: Calendar.current.startOfDay(for: now))
        // omp routes several models (e.g. OpenRouter) through one session log → opt into the
        // per-model breakdown, matching Pi. Cost stays the parser's source-recorded amount.
        return LocalUsageReader.daily(
            entries: entries, localDay: LocalUsageReader.todayKey(), includeModels: true)
    }

    func fetchEnrichment() async -> ProviderEnrichment {
        let now = Date()
        let entries = await cache.ompEntries(
            modifiedSince: LocalUsageReader.enrichmentScanStart(now: now))
        return .local(entries: entries, now: now)
    }

    func watchedRoots() async -> [URL] { await cache.ompScanRoots() }
}

/// Local omo/senpi session usage. Sessions are pi-format JSONL under `~/.omo/agent/sessions`
/// or `~/.senpi/agent/sessions`. No snapshot is created when neither tree has usage.
struct LocalOmoProvider: UsageProvider {
    let id = "omo"
    let displayName = "omo"
    let cache: LocalUsageCache

    init(cache: LocalUsageCache = .shared) { self.cache = cache }

    func fetchDaily() async throws -> DailyUsage? {
        let now = Date()
        let entries = await cache.omoEntries(modifiedSince: Calendar.current.startOfDay(for: now))
        // One session can switch models, so opt into the per-model breakdown, matching Pi/omp.
        // Recorded `usage.cost` is a price-table estimate, not an xAI invoice.
        return LocalUsageReader.daily(
            entries: entries, localDay: LocalUsageReader.todayKey(), includeModels: true)
    }

    func fetchEnrichment() async -> ProviderEnrichment {
        let now = Date()
        let entries = await cache.omoEntries(
            modifiedSince: LocalUsageReader.enrichmentScanStart(now: now))
        return .local(entries: entries, now: now)
    }
}

/// Local-log parsing based Kimi Code provider (CLI `~/.kimi-code` and the Kimi desktop runtime).
/// Data appears only when `sessions/**/agents/*/wire.jsonl` has `usage.record` lines (otherwise no
/// snapshot → hidden in the UI). Kimi records no cost and the price table has no Kimi models, so
/// cost shows as unavailable rather than a measured $0.
struct LocalKimiCodeProvider: UsageProvider {
    let id = "kimi_code"
    let displayName = "Kimi Code"
    let cache: LocalUsageCache

    init(cache: LocalUsageCache = .shared) { self.cache = cache }

    func fetchDaily() async throws -> DailyUsage? {
        let now = Date()
        let entries = await cache.kimiEntries(modifiedSince: Calendar.current.startOfDay(for: now))
        // One session can switch models (k3-agent, k2d6-agent, …) → per-model breakdown, as Pi/omp.
        return LocalUsageReader.daily(
            entries: entries, localDay: LocalUsageReader.todayKey(), includeModels: true)
    }

    func fetchEnrichment() async -> ProviderEnrichment {
        let now = Date()
        let entries = await cache.kimiEntries(
            modifiedSince: LocalUsageReader.enrichmentScanStart(now: now))
        return .local(entries: entries, now: now)
    }

    func watchedRoots() async -> [URL] { await cache.kimiScanRoots() }
}
