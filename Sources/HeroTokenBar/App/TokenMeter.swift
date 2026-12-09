import Foundation
import Observation

/// Reads how many tokens the coding tools on this Mac have burnt, from their own local logs. Files are watched, so a
/// prompt reaches the lantern within seconds; a slow timer catches the rest.
@MainActor @Observable
final class TokenMeter {
    struct Tool: Identifiable, Sendable, Equatable {
        let id: String
        let name: String
        var today = 0
        var week = 0
        var month = 0
        var todayCost: Double?
        var monthCost: Double?
        var lastUse: Date?
    }

    private(set) var tools: [Tool] = []
    /// Every day known, by tool, kind and model.
    private(set) var book = TokenBook()
    /// Claude Code's tokens split between its accounts (`ClaudeAccountUsageAttribution`), when there are several.
    private(set) var claudeShares = ClaudeShares()
    /// The 5-hour windows of the accounts, when their limits are read: each account's block follows its own.
    @ObservationIgnored var claudeWindows: () -> [String: ClaudeAccountUsageAttribution.FiveHourWindow] = { [:] }
    @ObservationIgnored private var lastShares = Date.distantPast
    private(set) var lastRead: Date?
    private(set) var isReading = false

    /// Called after each read with each tool's tokens by day.
    @ObservationIgnored var onRead: (([String: [String: Int]]) -> Void)?

    @ObservationIgnored private let providers: [any UsageProvider]
    @ObservationIgnored private let file: TokenBookFile?
    @ObservationIgnored private var days: [String: [String: Int]] = [:]
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var watcher: UsageFileWatcher?
    @ObservationIgnored private var roots: [String: [String]] = [:]
    @ObservationIgnored private var pending: Set<String> = []
    @ObservationIgnored private var liveRead: Task<Void, Never>?
    @ObservationIgnored private var lastHistory = Date.distantPast

    static let interval: TimeInterval = 120
    static let historyInterval: TimeInterval = 900

    static var allProviders: [any UsageProvider] {
        [LocalClaudeProvider(), LocalCodexProvider(), LocalGeminiProvider(), LocalAntigravityProvider(), LocalOpenCodeProvider(),
         LocalHermesProvider(), LocalCursorProvider(), LocalGrokProvider(), LocalCopilotProvider(), LocalKiroProvider(), LocalPiProvider(),
         LocalOmpProvider(), LocalOmoProvider(), LocalAsideProvider(), LocalKimiCodeProvider(), LocalDevinProvider()]
    }

    /// `file` nil keeps the book in memory.
    init(providers: [any UsageProvider] = TokenMeter.allProviders, file: TokenBookFile? = nil, book: TokenBook = TokenBook(), shares: ClaudeShares = ClaudeShares()) {
        self.providers = providers
        claudeShares = shares
        self.file = file
        self.book = file?.load() ?? book
    }

    /// The player's own: every tool, and the book next to the save.
    static func live() -> TokenMeter { TokenMeter(file: TokenBookFile()) }

    var todayTotal: Int { tools.reduce(0) { $0 + $1.today } }
    var today: TokenBook.Use { book.use(LocalUsageReader.todayKey()) }
    var names: [String: String] { Dictionary(uniqueKeysWithValues: providers.map { ($0.id, $0.displayName) }) }

    func start() {
        Task {
            await read(history: true)
            await watch()
            await readPast()
        }
        let timer = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 20
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        watcher?.stop()
        watcher = nil
    }

    private func tick() {
        Task { await read(history: Date().timeIntervalSince(lastHistory) > Self.historyInterval) }
    }

    /// `history`: the month day by day as well, slower; it also brings back the evenings the app slept through.
    func read(history: Bool = false, only ids: Set<String>? = nil) async {
        guard !isReading else { return }
        isReading = true
        defer { isReading = false }
        let chosen = providers.filter { ids?.contains($0.id) ?? true }
        let results = await withTaskGroup(of: (String, DailyUsage?, ProviderEnrichment?).self) { group in
            for provider in chosen {
                group.addTask {
                    let today = try? await provider.fetchDaily()
                    let more = history ? await provider.fetchEnrichment() : nil
                    return (provider.id, today, more)
                }
            }
            var out: [(String, DailyUsage?, ProviderEnrichment?)] = []
            for await result in group { out.append(result) }
            return out
        }
        let before = book
        for (id, today, more) in results { note(id, today, more) }
        if chosen.contains(where: { $0.id == "claude_code" }), history || Date().timeIntervalSince(lastShares) > 60 { await shareClaude() }
        if book != before { file?.write(book) }
        if history { lastHistory = Date() }
        lastRead = Date()
        onRead?(days)
    }

    /// The months before this one, as far as the logs go. Once, and behind everything else: there may be gigabytes of them.
    private func readPast() async {
        guard !book.isPastRead, file != nil else { return }
        let month = LocalUsageReader.localDayFormatter().string(from: LocalUsageReader.startOfMonth(Date()))
        for provider in providers {
            let past = await Task.detached(priority: .background) { await provider.fetchPast() }.value
            for day in past where day.date < month { book.note(TokenBook.Use(day), tool: provider.id, day: day.date) }
        }
        book.isPastRead = true
        file?.write(book)
        // What the reading took is given back to the Mac at once.
        malloc_zone_pressure_relief(nil, 0)
    }

    private func note(_ id: String, _ today: DailyUsage?, _ more: ProviderEnrichment?) {
        let name = providers.first { $0.id == id }?.displayName ?? id
        var tool = tools.first { $0.id == id } ?? Tool(id: id, name: name)
        let key = LocalUsageReader.todayKey()
        if let today, today.date == key || today.date.isEmpty {
            tool.today = today.totalTokens
            tool.todayCost = today.costCoverage.hasKnown ? today.totalCost : nil
            days[id, default: [:]][key] = today.totalTokens
            book.note(TokenBook.Use(today), tool: id, day: key)
        } else if today == nil, days[id]?[key] == nil {
            tool.today = 0
            tool.todayCost = nil
        }
        if let more, more.periodsOK {
            tool.week = more.weekTotal?.totalTokens ?? 0
            tool.month = more.monthTotal?.totalTokens ?? 0
            tool.lastUse = more.lastUsage
            let series = more.monthDaily ?? []
            tool.monthCost = series.contains { $0.costCoverage.hasKnown } ? series.reduce(0) { $0 + $1.totalCost } : nil
            for day in series where day.totalTokens > 0 {
                days[id, default: [:]][day.date] = max(days[id]?[day.date] ?? 0, day.totalTokens)
                book.note(TokenBook.Use(day), tool: id, day: day.date)
            }
        }
        let isUsed = tool.today > 0 || tool.month > 0
        if let k = tools.firstIndex(where: { $0.id == id }) {
            if isUsed { if tools[k] != tool { tools[k] = tool } } else { tools.remove(at: k) }
        } else if isUsed {
            tools.append(tool)
        }
        tools.sort { ($0.month, $0.today, $1.id) > ($1.month, $1.today, $0.id) }
    }

    /// Who of the Claude accounts burnt what: each login's own prompt history says which sessions are its.
    private func shareClaude() async {
        lastShares = Date()
        let windows = claudeWindows()
        let shares = await Task.detached(priority: .utility) { () -> ClaudeShares? in
            let logins = ClaudeLogins.installed(), home = FileManager.default.homeDirectoryForCurrentUser
            guard !logins.folders.isEmpty else { return nil }
            let now = Date(), formatter = LocalUsageReader.localDayFormatter()
            let folders = [(LimitKeeper.claudeID(nil), home.appendingPathComponent(".claude"))] + logins.folders.map { (LimitKeeper.claudeID($0.root), $0.root) }
            let accounts = folders.map { ClaudeAccountUsageAttribution.Account(id: $0.0, prompts: ClaudePromptHistory.installedPrompts(configDir: $0.1)) }
            let start = min(LocalUsageReader.startOfMonth(now), now.addingTimeInterval(-LocalUsageReader.blockWindow))
            let entries = await LocalUsageCache.shared.claudeEntries(modifiedSince: start)
            let split = ClaudeAccountUsageAttribution.usage(entries: entries, accounts: accounts, now: now, todayKey: formatter.string(from: now),
                                                            monthStartKey: formatter.string(from: LocalUsageReader.startOfMonth(now)), fiveHourWindows: windows)
            return ClaudeShares(byAccount: split.byAccount, unattributed: split.unattributed, blocks: split.activeBlocks,
                                lastPrompt: accounts.reduce(into: [:]) { out, account in out[account.id] = account.prompts.values.compactMap(\.last).max() })
        }.value ?? ClaudeShares()
        if shares != claudeShares { claudeShares = shares }
    }

    /// A Claude folder was added or taken away: its logs count from now on, or no more.
    func accountsChanged() async {
        LocalUsageReader.invalidateProjectRootsCache()
        await read(history: true)
        await watch()
    }

    // MARK: Live

    private func watch() async {
        roots = [:]
        for provider in providers { roots[provider.id] = await provider.watchedRoots().map { UsageFileWatcher.canonicalPath($0.path) } }
        let paths = Array(Set(roots.values.flatMap { $0 })).filter { FileManager.default.fileExists(atPath: $0) }.sorted()
        watcher?.stop()
        watcher = UsageFileWatcher(paths: paths, latency: 1.5) { [weak self] changed in
            Task { @MainActor in self?.filesChanged(changed) }
        }
    }

    /// Only the tools whose files moved are read again, at most once every few seconds.
    private func filesChanged(_ paths: [String]) {
        for (id, roots) in roots where paths.contains(where: { path in roots.contains { UsageFileWatcher.path(path, isUnder: $0) } }) { pending.insert(id) }
        guard !pending.isEmpty, liveRead == nil else { return }
        liveRead = Task {
            try? await Task.sleep(for: .seconds(3))
            let ids = pending
            pending = []
            await read(only: ids)
            liveRead = nil
            if !pending.isEmpty { filesChanged([]) }
        }
    }
}
