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
    private(set) var lastRead: Date?
    private(set) var isReading = false

    /// Called after each read with each tool's tokens by day.
    @ObservationIgnored var onRead: (([String: [String: Int]]) -> Void)?

    @ObservationIgnored private let providers: [any UsageProvider]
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

    init(providers: [any UsageProvider] = TokenMeter.allProviders) { self.providers = providers }

    var todayTotal: Int { tools.reduce(0) { $0 + $1.today } }
    var names: [String: String] { Dictionary(uniqueKeysWithValues: providers.map { ($0.id, $0.displayName) }) }

    func start() {
        Task {
            await read(history: true)
            await watch()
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
        for (id, today, more) in results { note(id, today, more) }
        if history { lastHistory = Date() }
        lastRead = Date()
        onRead?(days)
    }

    private func note(_ id: String, _ today: DailyUsage?, _ more: ProviderEnrichment?) {
        let name = providers.first { $0.id == id }?.displayName ?? id
        var tool = tools.first { $0.id == id } ?? Tool(id: id, name: name)
        let key = LocalUsageReader.todayKey()
        if let today, today.date == key || today.date.isEmpty {
            tool.today = today.totalTokens
            tool.todayCost = today.costCoverage.hasKnown ? today.totalCost : nil
            days[id, default: [:]][key] = today.totalTokens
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
            for day in series where day.totalTokens > 0 { days[id, default: [:]][day.date] = max(days[id]?[day.date] ?? 0, day.totalTokens) }
        }
        let isUsed = tool.today > 0 || tool.month > 0
        if let k = tools.firstIndex(where: { $0.id == id }) {
            if isUsed { if tools[k] != tool { tools[k] = tool } } else { tools.remove(at: k) }
        } else if isUsed {
            tools.append(tool)
        }
        tools.sort { ($0.month, $0.today, $1.id) > ($1.month, $1.today, $0.id) }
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
