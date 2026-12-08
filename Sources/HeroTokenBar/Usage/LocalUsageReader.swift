import Foundation

/// Parses local AI coding tool usage logs directly and aggregates tokens and cost.
///
/// - Claude: `type:"assistant"` lines of `~/.claude/projects/**/*.jsonl`
///   (the four `message.usage` token kinds, `message.model`, `message.id` + `requestId`, `timestamp`).
///   Resumed sessions and sidechains duplicate the same message across files, so dedup on `(message.id, requestId)`.
/// - Codex: sums `event_msg.payload.type:"token_count"` events (the `info.last_token_usage` per-turn delta) from
///   `~/.codex/sessions/**/rollout-*.jsonl` and the archived
///   `~/.codex/archived_sessions/rollout-*.jsonl`.
/// - Pi: direct usage of message/compaction/branch-summary entries in `~/.pi/agent/sessions/**/*.jsonl`.
///   Reasoning is already included in output, and entry ids copied by a fork are deduplicated globally.
///
/// Performance: scanned files are limited by an mtime window (a file modified before the range start has no entries in range).
enum LocalUsageReader {

    /// Length of the 5-hour rolling window shared by the active block (burn rate) and the enrichment scan lower bound.
    static let blockWindow: TimeInterval = 5 * 3600
    /// A provider used within this window is still considered recently used on idle days. It matches the
    /// weekly window: if usage falls inside it, the tool was used recently.
    static let recentUseWindow: TimeInterval = 7 * 86_400
    /// A fork replay is recorded within a few ms. Past the first gap longer than this, the entries count as real child turns.
    private static let forkReplayMaximumGap: TimeInterval = 1

    // MARK: Normalized records

    struct Entry: Sendable, Codable {
        let id: String
        var date: Date
        var localDay: String
        let model: String
        let input, output, cacheWrite, cacheRead: Int
        /// Prefer a valid source-recorded amount (including zero) to model-table estimates.
        /// The source may itself estimate this amount; it is not necessarily a charge.
        var explicitCost: Double? = nil
        var costIsEstimate: Bool? = nil
        /// The source cannot reconstruct model/request token buckets for a price-table estimate.
        var costUnavailable: Bool? = nil
        /// Claude only: the session the turn belongs to, from the transcript path. Lets usage be split
        /// between Claude accounts (`ClaudeAccountUsageAttribution`). Kept for old cache blobs.
        var sessionID: String? = nil
        /// Claude only: every transcript session that contained this turn. A branch can replay the
        /// same turn under a new session id, so global dedup must retain all provenance for account
        /// attribution instead of whichever file happened to be scanned first.
        var sessionIDs: [String]? = nil
        var claudeSessionIDs: [String] {
            Array(Set((sessionIDs ?? []) + (sessionID.map { [$0] } ?? []))).sorted()
        }
        var total: Int { input + output + cacheWrite + cacheRead }
    }

    struct Bucket {
        var input = 0, output = 0, cacheWrite = 0, cacheRead = 0
        var cost = 0.0
        var costCoverage: CostCoverage = .empty
        var total: Int { input + output + cacheWrite + cacheRead }
        mutating func add(_ e: Entry) {
            input += e.input; output += e.output; cacheWrite += e.cacheWrite; cacheRead += e.cacheRead
            // Zero-usage/replay records must not make an unknown-only total look partially priced.
            guard e.total > 0 else { return }
            if let reported = e.explicitCost, reported.isFinite, reported >= 0 {
                cost += reported
                costCoverage.merge(e.costIsEstimate == true ? .estimate : .source)
            } else if e.costUnavailable != true,
                      let estimate = ModelPricing.estimatedCost(model: e.model, input: e.input, output: e.output,
                                                                cacheWrite: e.cacheWrite, cacheRead: e.cacheRead) {
                cost += estimate
                costCoverage.merge(.estimate)
            } else {
                if e.costUnavailable != true { ModelPricing.noteUnpriced(e.model) }
                costCoverage.merge(.unavailable)
            }
        }
    }

    // MARK: Paths

    /// Home-relative paths of the CLI default locations. `claudeProjectsDir` and the root list share the same strings
    /// (literals written separately in both places would let a change to one go unnoticed by tests).
    static let defaultRelativeProjectsPath = ".claude/projects"
    static let configRelativeProjectsPath = ".config/claude/projects"

    static var claudeProjectsDir: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(defaultRelativeProjectsPath)
    }

    /// **All** projects roots that may hold Claude usage logs (`<root>/**/*.jsonl`).
    /// Add a new location only here: scanning, caching and tests share this single source.
    ///
    /// - `CLAUDE_CONFIG_DIR`: the user moved the config location. It may hold several comma-separated values, each `<value>/projects`.
    /// - `~/.config/claude/projects`, `~/.claude/projects`: CLI default locations (the former is an XDG-style install).
    /// - User-defined scan folders (settings): logs outside the default locations. `CustomScanRoots.union`
    ///   only *adds* them to the default roots; ancestor paths are dropped so they cannot fold the default roots away.
    /// - Claude Desktop embedded sessions: each session directory has a `.claude/projects` shaped like the CLI one.
    ///   Usage from working in Desktop lives only there, so leaving it out silently drops it.
    /// Computing this involves a filesystem walk plus (in a GUI app) a login shell lookup, while refreshes run every
    /// few minutes. The root set only changes when a new Desktop session appears, so a TTL cache avoids recomputing it.
    static var claudeProjectRoots: [URL] { rootsCache.roots() }

    /// For tests and diagnostics: ignores the cache and computes from the current state.
    static func computeClaudeProjectRoots(
        configDirValue: String? = shellAwareClaudeConfigDir(),
        customRootsValue: String? = nil,
        accountRoots: [URL] = [],
        home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [URL]
    {
        var roots: [URL] = []
        if let raw = configDirValue {
            for part in raw.split(separator: ",") {
                let path = part.trimmingCharacters(in: .whitespaces)
                guard !path.isEmpty else { continue }
                roots.append(URL(fileURLWithPath: NSString(string: path).expandingTildeInPath)
                    .appendingPathComponent("projects"))
            }
        }
        // Other Claude accounts (`ClaudeAccountRoots`) log to their own folder unless its
        // `projects/` links to a shared one, which `normalizedRoots` folds.
        roots.append(contentsOf: accountRoots.map { $0.appendingPathComponent("projects") })
        roots.append(home.appendingPathComponent(Self.configRelativeProjectsPath))
        roots.append(home.appendingPathComponent(Self.defaultRelativeProjectsPath))

        let desktop = home.appendingPathComponent("Library/Application Support/Claude")
        for store in ["local-agent-mode-sessions", "claude-code-sessions"] {
            roots.append(contentsOf: embeddedClaudeProjectRoots(under: desktop.appendingPathComponent(store)))
        }
        // Custom roots are unioned *after* curated defaults so an ancestor extra cannot
        // evict `~/.claude/projects`.
        return CustomScanRoots.union(defaults: roots, extraRaw: customRootsValue)
    }

    /// Setting change must not wait for the 300s TTL, the next refresh should see the folder.
    static func invalidateProjectRootsCache() { rootsCache.invalidate() }

    static func codexSessionRoots(
        customRootsValue: String? = nil,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> [URL] {
        CustomScanRoots.union(
            defaults: computeCodexScanRoots(home: home),
            extraRaw: customRootsValue)
    }

    static func geminiScanRoots(
        customRootsValue: String? = nil,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> [URL] {
        CustomScanRoots.union(
            defaults: [home.appendingPathComponent(".gemini/tmp")],
            extraRaw: customRootsValue)
    }

    static func grokSessionRoots(
        customRootsValue: String? = nil,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> [URL] {
        let curated: URL
        if home == FileManager.default.homeDirectoryForCurrentUser,
           let env = UsageEnvironment.value("GROK_HOME")?.trimmingCharacters(in: .whitespacesAndNewlines),
           !env.isEmpty {
            curated = URL(fileURLWithPath: env).appendingPathComponent("sessions")
        } else {
            curated = home.appendingPathComponent(".grok/sessions")
        }
        return CustomScanRoots.union(defaults: [curated], extraRaw: customRootsValue)
    }

    /// Value of `CLAUDE_CONFIG_DIR`. A `.app` launched from Finder or launchd does not inherit the shell environment,
    /// so when the process environment lacks it, ask the login shell once (same technique `BinaryLocator` uses for PATH).
    /// Without this lookup, a user who moved the config location sees 0 tokens only in the app, while the CLI and
    /// tests work fine, which makes it impossible to reproduce.
    /// `UsageEnvironment` handles lookup and caching: it gathers every provider override variable with this problem
    /// in one place, so the shell spawn (measured ~0.44s) happens once regardless of how many names there are.
    static func shellAwareClaudeConfigDir() -> String? {
        UsageEnvironment.value("CLAUDE_CONFIG_DIR")
    }

    private static let rootsCache = RootsCache()

    final class RootsCache: @unchecked Sendable {
        private let lock = NSLock()
        private var cached: [URL]?
        private var computedAt: Date?
        /// A new Desktop session shows up within this time. Kept comfortably longer than the refresh period (minutes).
        private let ttl: TimeInterval = 300

        /// Hold the lock only while touching the cache fields. Compute **outside** the lock: the first call includes a
        /// login shell spawn (waiting up to 8 seconds) and a filesystem walk, and holding the lock meanwhile would block
        /// concurrent callers entirely (providers are fetched in parallel by a task group). Since the result is idempotent,
        /// a duplicate computation under contention is better than blocking.
        func roots() -> [URL] {
            lock.lock()
            let hit = (cached, computedAt)
            lock.unlock()
            if let cached = hit.0, let at = hit.1, Date().timeIntervalSince(at) < ttl { return cached }

            let fresh = computeClaudeProjectRoots(
                customRootsValue: CustomScanRoots.storedValue(for: "claude_code"),
                accountRoots: ClaudeAccountRoots.installedAccountRoots())
            lock.lock()
            cached = fresh
            computedAt = Date()
            lock.unlock()
            return fresh
        }

        func invalidate() {
            lock.lock()
            cached = nil
            computedAt = nil
            lock.unlock()
        }
    }

    /// Finds `.claude/projects` directories in the Claude Desktop embedded session store.
    /// Session paths have several UUID levels (`<store>/<uuid>/<uuid>/local_<uuid>/.claude/projects`), so a fixed path
    /// cannot find them and the tree must be walked. `.claude` is hidden, so `skipsHiddenFiles` must not be used.
    /// Directories not descended into during the walk. Only list **things that are not user work trees, such as package or VCS internals**.
    ///
    /// Name-based pruning cuts everything below one *ancestor* name, so listing a legitimate work directory name
    /// reproduces the "silent zero" it was meant to prevent. Measured: `uploads` and `outputs` really exist in the
    /// session layout (`local_<uuid>/uploads`, `/outputs`), and a Claude session run under them is a legitimate
    /// root. `build` and `target` are also common project names, so they were left out. The depth limit is the main
    /// way to bound breadth; this list is secondary. Guard: `testEmbeddedRootsFindRootsUnderWorkDirectoryNames`.
    private static let rootScanSkippedDirectories: Set<String> =
        ["node_modules", ".git", "venv", ".venv"]

    /// Why the default depth is 7 (measured): the default session root is at depth 5
    /// (`<uuid>/<uuid>/local_<uuid>/.claude/projects`), and a repository under the session work directory
    /// (`outputs/myrepo/.claude/projects`) is at depth 7. With 6 the latter is missed, and raising it to 8 or 9
    /// left the visit count unchanged (fixed at 100): breadth is held by pruning of `node_modules`-like directories,
    /// not by depth. So 7 is the minimum that misses nothing while costing nothing extra.
    static func embeddedClaudeProjectRoots(under base: URL, maxDepth: Int = 7) -> [URL] {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: base.path, isDirectory: &isDir), isDir.boolValue else { return [] }
        guard let en = fm.enumerator(at: base, includingPropertiesForKeys: [.isDirectoryKey],
                                     options: [.skipsPackageDescendants]) else { return [] }
        var out: [URL] = []
        var prunedByDepth = false
        for case let url as URL in en {
            let name = url.lastPathComponent
            if name == "projects", url.deletingLastPathComponent().lastPathComponent == ".claude",
               (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true {
                out.append(url)
                en.skipDescendants()   // Below this are project logs, not root candidates.
                continue
            }
            // This entry itself is checked above before pruning. Cutting at `> maxDepth` would only stop one level
            // deeper, making the real walk wider than intended.
            if en.level >= maxDepth {
                prunedByDepth = true
                en.skipDescendants()
            } else if rootScanSkippedDirectories.contains(name) {
                en.skipDescendants()
            }
        }
        // When pruned by depth, report it whatever was found. Making this conditional on `out.isEmpty` would let a
        // **partial cut** (session root found but deeper work directories missed) pass silently, and that is the most common form.
        if prunedByDepth {
            AppLog.writeIfChanged("claude-desktop-scan-\(base.lastPathComponent)", "claude desktop scan: depth \(maxDepth) reached under \(base.lastPathComponent), found \(out.count) root(s), deeper roots may be missed")
        }
        return out
    }

    /// Removes duplicate and nested roots. A value such as `CLAUDE_CONFIG_DIR=~/.claude` overlapping a default root
    /// scans the same files twice: global dedup fixes the totals, but the scan cost still doubles.
    static func normalizedRoots(_ roots: [URL]) -> [URL] {
        var seen = Set<String>()
        var unique: [String] = []
        for root in roots {
            // Compare with symlinks resolved (a `~/.config/claude` -> `~/.claude` link is a common XDG setup).
            // `standardizedFileURL` only cleans up `..` and `.` and leaves links alone, so the same tree would be walked twice.
            // Compare in lowercase: the default macOS APFS volume is case-insensitive.
            let path = root.resolvingSymlinksInPath().standardizedFileURL.path
            if seen.insert(path.lowercased()).inserted { unique.append(path) }
        }
        // Settle shorter paths first and drop any path below an already settled root.
        // The nesting check must use the same lowercase basis as the duplicate check: if only one ignored case,
        // a spelling like `CLAUDE_CONFIG_DIR=~/.Claude` would make the two checks disagree and a duplicate root would survive.
        var kept: [String] = []
        for path in unique.sorted(by: { $0.count < $1.count })
        where !kept.contains(where: {
            let (p, k) = (path.lowercased(), $0.lowercased())
            return p == k || p.hasPrefix(k + "/")
        }) {
            kept.append(path)
        }
        // Return in the original order (priority).
        return unique.filter(kept.contains).map { URL(fileURLWithPath: $0) }
    }
    /// The default Codex paths are defined only by these two relative paths.
    /// If code assembling `codexScanRoots` by hand multiplies, it is easy to get a regression where only one of the
    /// active and archived sessions reaches the cache, scanner or tests, so the default list is built in a single
    /// place, `computeCodexScanRoots(home:)`.
    static let codexSessionsRelativePath = ".codex/sessions"
    static let codexArchivedSessionsRelativePath = ".codex/archived_sessions"

    static var codexSessionsDir: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(codexSessionsRelativePath)
    }

    /// Sessions archived by Codex are moved to this root with the original rollout kept.
    /// Reading only active sessions would shrink today's usage right after archiving, so both roots must be read as one
    /// logical set of sessions and deduplicated by the stable event IDs of the resolver below.
    static var codexArchivedSessionsDir: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(codexArchivedSessionsRelativePath)
    }

    /// Testable calculator of the default Codex scan roots.
    /// The app and the cache use `codexScanRoots` below; tests inject a fake home to pin the composition of the two
    /// default paths without depending on the real user directory or login environment.
    static func computeCodexScanRoots(
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> [URL] {
        normalizedRoots([
            home.appendingPathComponent(codexSessionsRelativePath),
            home.appendingPathComponent(codexArchivedSessionsRelativePath),
        ])
    }

    /// Default Codex root list shared by the scanner and the cache.
    static var codexScanRoots: [URL] {
        computeCodexScanRoots()
    }

    static let defaultPiSessionsPath = ".pi/agent/sessions"

    static var piSessionRoots: [URL] {
        computePiSessionRoots(
            agentDirValue: UsageEnvironment.value("PI_CODING_AGENT_DIR"),
            sessionDirValue: UsageEnvironment.value("PI_CODING_AGENT_SESSION_DIR"))
    }

    static func computePiSessionRoots(
        agentDirValue: String? = UsageEnvironment.value("PI_CODING_AGENT_DIR"),
        sessionDirValue: String? = UsageEnvironment.value("PI_CODING_AGENT_SESSION_DIR"),
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> [URL] {
        var roots = [home.appendingPathComponent(defaultPiSessionsPath)]
        if let agentDirValue, !agentDirValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            roots.append(URL(fileURLWithPath: NSString(string: agentDirValue).expandingTildeInPath)
                .appendingPathComponent("sessions"))
        }
        if let sessionDirValue, !sessionDirValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            roots.append(URL(fileURLWithPath: NSString(string: sessionDirValue).expandingTildeInPath))
        }
        return normalizedRoots(roots)
    }

    static var geminiTmpDir: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".gemini/tmp")
    }

    // MARK: Scan (mtime window)

    /// `.jsonl` files under `root` (recursive) modified since `modifiedSince`.
    static func jsonlFiles(in root: URL, modifiedSince: Date, allowJSON: Bool = false) -> [URL] {
        let fm = FileManager.default
        guard let en = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]) else { return [] }
        var out: [URL] = []
        for case let url as URL in en {
            // `.jsonl` by default. `.json` is Gemini only (allowJSON), to avoid scanning the Claude root's `.meta.json` files.
            guard url.pathExtension == "jsonl" || (allowJSON && url.pathExtension == "json") else { continue }
            let v = try? url.resourceValues(forKeys: [.contentModificationDateKey])
            if let m = v?.contentModificationDate, m >= modifiedSince { out.append(url) }
        }
        return out
    }

    // MARK: Claude parsing

    /// When the same `(message.id, requestId)` is logged several times through streaming or resume, cacheRead and input
    /// stay fixed but output grows, so keep **the entry with the largest total per id (the completed one)** (global dedup).
    /// A fork may record the same turn again with a later time, so the earliest time among duplicates is kept as the turn time.
    /// (Keeping the first occurrence would capture only partial output and greatly undercount cost.)
    static func dedupKeepMax(_ entries: [Entry]) -> [Entry] {
        var byID: [String: Entry] = [:]
        for e in entries {
            guard let existing = byID[e.id] else {
                byID[e.id] = e
                continue
            }
            var kept = e.total > existing.total ? e : existing
            let earliest = e.date < existing.date ? e : existing
            kept.date = earliest.date
            kept.localDay = earliest.localDay
            let sessions = Array(Set(existing.claudeSessionIDs + e.claudeSessionIDs)).sorted()
            kept.sessionID = sessions.first
            kept.sessionIDs = sessions.count > 1 ? sessions : nil
            byID[e.id] = kept
        }
        return Array(byID.values)
    }

    /// Claude Code's own cost ledger (`type:"cost-state"`), appended cumulatively through a
    /// session. The final record carries authoritative per-model totals, covering models and
    /// context variants (`claude-opus-5[1m]`) that `ModelPricing` holds no rate for, so a
    /// reported amount is preferred over a table estimate wherever the source published one.
    struct ClaudeCostState: Codable, Sendable, Equatable {
        /// Base model id (context-window suffix stripped) → reported USD for the whole session.
        var costByModel: [String: Double] = [:]
        /// Claude could not price part of the session itself; its totals understate that part.
        var hasUnknownModelCost = false
    }

    /// `modelUsage` keys carry the context-window variant (`claude-opus-5[1m]`) while an
    /// assistant line's `message.model` never does. Attribution has to match on the base id,
    /// and pooling both variants under it is correct: they are one model's spend.
    static func claudeCostModelKey(_ model: String) -> String {
        guard let cut = model.firstIndex(of: "[") else { return model }
        return String(model[..<cut])
    }

    static func parseClaudeCostStateLine(_ line: String) -> ClaudeCostState? {
        guard let data = line.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (obj["type"] as? String) == "cost-state",
              let usage = obj["modelUsage"] as? [String: Any] else { return nil }
        var state = ClaudeCostState()
        state.hasUnknownModelCost = obj["hasUnknownModelCost"] as? Bool ?? false
        for (model, raw) in usage {
            guard let fields = raw as? [String: Any],
                  let cost = (fields["costUSD"] as? NSNumber)?.doubleValue,
                  cost.isFinite, cost >= 0 else { continue }
            state.costByModel[claudeCostModelKey(model), default: 0] += cost
        }
        return state.costByModel.isEmpty ? nil : state
    }

    /// Spreads each model's reported session total across that model's entries in proportion to
    /// tokens. The session sum stays exact; only the split *within* one session is inferred, so
    /// the amount stays `.source` coverage, a redistributed report, not a price-table guess.
    /// A model the source priced but that produced no parsed entry is skipped rather than
    /// reassigned, so an unattributable amount never inflates another model's day.
    static func applyReportedCost(_ entries: [Entry], _ state: ClaudeCostState) -> [Entry] {
        guard !state.costByModel.isEmpty else { return entries }
        var indicesByModel: [String: [Int]] = [:]
        for (i, e) in entries.enumerated() where e.total > 0 {
            indicesByModel[claudeCostModelKey(e.model), default: []].append(i)
        }
        var out = entries
        for (model, cost) in state.costByModel {
            guard let idx = indicesByModel[model], !idx.isEmpty else { continue }
            let totalTokens = idx.reduce(0) { $0 + out[$1].total }
            guard totalTokens > 0 else { continue }
            var remaining = cost
            for (n, i) in idx.enumerated() {
                // The last entry absorbs the rounding remainder so the session total is exact.
                let share = n == idx.count - 1
                    ? remaining
                    : cost * Double(out[i].total) / Double(totalTokens)
                out[i].explicitCost = max(0, share)
                out[i].costIsEstimate = false
                remaining -= share
            }
        }
        return out
    }

    /// Parses one Claude file (dedup within the file). The cache calls it per file.
    static func parseClaudeFile(_ url: URL, fmt: DateFormatter) -> [Entry] {
        guard let parsed = parseClaudeFile(url, fromOffset: 0, fmt: fmt) else { return [] }
        guard let costState = parsed.costState else { return parsed.entries }
        return applyReportedCost(parsed.entries, costState)
    }

    /// Parses only the bytes after `fromOffset`. Session logs are append-only and the active
    /// one can be hundreds of MB, so the cache re-reads just the new tail each refresh instead
    /// of the whole file. `newOffset` stops at the last complete line so a half-written record
    /// is retried next time. Nil means the file could not be read.
    /// The bytes are read `chunkSize` at a time, whole lines parsed as they come: the first read
    /// of a session of several hundred MB holds one chunk and its longest line, not the file.
    static func parseClaudeFile(_ url: URL, fromOffset: Int, fmt: DateFormatter, chunkSize: Int = 1 << 20)
        -> (entries: [Entry], newOffset: Int, costState: ClaudeCostState?)?
    {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard (try? handle.seek(toOffset: UInt64(fromOffset))) != nil else { return nil }
        var parsedEntries: [Entry] = []
        var costState: ClaudeCostState?
        var consumed = 0
        var pending = Data()
        func take(_ parsed: (entries: [Entry], consumed: Int, costState: ClaudeCostState?)) {
            parsedEntries += parsed.entries
            costState = parsed.costState ?? costState   // cumulative ledger: the newest wins
            consumed += parsed.consumed
        }
        do {
            // A pool for each chunk: they used to pile up until the end of the file, all of its gigabytes with them.
            while try autoreleasepool(invoking: {
                guard let chunk = try handle.read(upToCount: chunkSize), !chunk.isEmpty else { return false }
                pending.append(chunk)
                guard let newline = pending.lastIndex(of: 0x0A) else { return true }
                take(parseClaudeData(Data(pending[...newline]), fmt: fmt))
                pending = Data(pending[pending.index(after: newline)...])
                return true
            }) {}
        } catch {
            return nil
        }
        // No newline: parsed now, left out of `consumed` (see `parseClaudeData`).
        if !pending.isEmpty { take(parseClaudeData(pending, fmt: fmt)) }
        let session = claudeSessionID(forTranscript: url)
        let entries = dedupKeepMax(parsedEntries).map { entry in
            var entry = entry
            entry.sessionID = session
            return entry
        }
        return (entries, fromOffset + consumed, costState)
    }

    private static let usageNeedle = Data("\"usage\"".utf8)
    private static let assistantNeedle = Data("\"assistant\"".utf8)
    private static let costStateNeedle = Data("\"cost-state\"".utf8)

    /// Byte-level line scan: no whole-file String materialization or per-line Substring
    /// allocation. `consumed` is the byte count up to and including the last newline.
    static func parseClaudeData(_ data: Data, fmt: DateFormatter)
        -> (entries: [Entry], consumed: Int, costState: ClaudeCostState?)
    {
        var out: [Entry] = []
        var costState: ClaudeCostState?
        var consumed = 0
        var lineStart = data.startIndex
        func parse(_ line: Data.SubSequence) {
            if line.range(of: costStateNeedle) != nil {
                autoreleasepool {
                    if let text = String(data: line, encoding: .utf8),
                       let state = parseClaudeCostStateLine(text) { costState = state }
                }
                return
            }
            guard !line.isEmpty,
                  line.range(of: usageNeedle) != nil,
                  line.range(of: assistantNeedle) != nil,
                  let text = String(data: line, encoding: .utf8) else { return }
            // One autoreleasepool per line: the autoreleased NSDictionary/NSString objects created by JSONSerialization
            // used to pile up undrained across thousands of files and tens of thousands of lines, raising the cold-parse peak; drain them immediately.
            autoreleasepool {
                if let e = parseClaudeLine(text, fmt: fmt) { out.append(e) }
            }
        }
        while lineStart < data.endIndex {
            guard let nl = data[lineStart...].firstIndex(of: 0x0A) else { break }
            parse(data[lineStart..<nl])
            consumed = nl - data.startIndex + 1
            lineStart = nl + 1
        }
        // A trailing line with no newline is either a finished file's last record or a record
        // still being written. Parse it now but leave it out of `consumed` so an incremental
        // re-read picks it up again; dedup by id makes the repeat harmless.
        if lineStart < data.endIndex { parse(data[lineStart...]) }
        return (dedupKeepMax(out), consumed, costState)
    }

    /// Session of a Claude transcript: `<project>/<session>.jsonl`, or
    /// `<project>/<session>/subagents/<agent>.jsonl` for a subagent (counted with its parent session).
    static func claudeSessionID(forTranscript url: URL) -> String? {
        let parent = url.deletingLastPathComponent()
        let name = parent.lastPathComponent == "subagents"
            ? parent.deletingLastPathComponent().lastPathComponent
            : url.deletingPathExtension().lastPathComponent
        return name.isEmpty ? nil : name
    }

    /// Claude usage entries (global dedup) from files modified since `modifiedSince`; a path used by tests, not by the cache.
    /// Without `root`, it walks all of `claudeProjectRoots`. Even if the same turn is copied under several roots, the
    /// global `(message.id, requestId)` dedup counts it once, so overlapping roots do not inflate the totals.
    static func claudeEntries(modifiedSince: Date, root: URL? = nil) -> [Entry] {
        claudeEntries(modifiedSince: modifiedSince, roots: root.map { [$0] } ?? claudeProjectRoots)
    }

    static func claudeEntries(modifiedSince: Date, roots: [URL]) -> [Entry] {
        let fmt = localDayFormatter()
        var all: [Entry] = []
        for root in roots {
            for file in jsonlFiles(in: root, modifiedSince: modifiedSince) {
                all.append(contentsOf: parseClaudeFile(file, fmt: fmt))
            }
        }
        return dedupKeepMax(all)
    }

    private static func parseClaudeLine(_ line: String, fmt: DateFormatter) -> Entry? {
        guard let data = line.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (obj["type"] as? String) == "assistant",
              let msg = obj["message"] as? [String: Any],
              let usage = msg["usage"] as? [String: Any],
              let ts = obj["timestamp"] as? String,
              let date = ISO8601Parser.date(from: ts) else { return nil }
        let model = msg["model"] as? String ?? "unknown"
        let id = (msg["id"] as? String ?? "") + "|" + (obj["requestId"] as? String ?? "")
        return Entry(
            id: id, date: date, localDay: fmt.string(from: date), model: model,
            input: intValue(usage["input_tokens"]),
            output: intValue(usage["output_tokens"]),
            cacheWrite: intValue(usage["cache_creation_input_tokens"]),
            cacheRead: intValue(usage["cache_read_input_tokens"]))
    }

    static func parsePiFile(_ url: URL, fmt: DateFormatter) -> [Entry]? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        var out: [Entry] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            guard line.contains("\"usage\"") else { continue }
            autoreleasepool {
                guard let data = String(line).data(using: .utf8),
                      let envelope = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let id = envelope["id"] as? String, !id.isEmpty,
                      let type = envelope["type"] as? String else { return }

                let usage: [String: Any]?
                let date: Date?
                // OMP/Pi forks write the model at envelope level; vanilla Pi nests it in the message.
                var model = "pi"
                switch type {
                case "message":
                    guard let message = envelope["message"] as? [String: Any],
                          message["stopReason"] as? String != "aborted",
                          message["stopReason"] as? String != "error",
                          let messageUsage = message["usage"] as? [String: Any] else { return }
                    usage = messageUsage
                    date = piMessageDate(message, envelope: envelope)
                    model = (envelope["model"] as? String)
                        ?? (message["model"] as? String) ?? "pi"
                case "compaction", "branch_summary":
                    usage = envelope["usage"] as? [String: Any]
                    date = piEnvelopeDate(envelope)
                default:
                    return
                }
                guard let usage, let date,
                      let entry = piEntry(id: id, date: date, usage: usage, model: model, fmt: fmt) else { return }
                out.append(entry)
            }
        }
        return dedupKeepMax(out)
    }

    static func piEntries(modifiedSince: Date, roots: [URL] = piSessionRoots) -> [Entry] {
        var all: [Entry] = []
        let fmt = localDayFormatter()
        for root in normalizedRoots(roots) {
            for file in jsonlFiles(in: root, modifiedSince: modifiedSince) {
                all.append(contentsOf: parsePiFile(file, fmt: fmt) ?? [])
            }
        }
        return dedupKeepMax(all)
    }

    private static func piEntry(
        id: String, date: Date, usage: [String: Any], model: String, fmt: DateFormatter
    ) -> Entry? {
        let names = ["input", "output", "cacheWrite", "cacheRead"]
        let hasGranularUsage = names.contains { intOrNil(usage[$0]) != nil }
        let input: Int
        let output: Int
        let cacheWrite: Int
        let cacheRead: Int
        if hasGranularUsage {
            input = intOrNil(usage["input"]) ?? 0
            output = intOrNil(usage["output"]) ?? 0 // Pi reasoning is already a subset of output.
            cacheWrite = intOrNil(usage["cacheWrite"]) ?? 0
            cacheRead = intOrNil(usage["cacheRead"]) ?? 0
        } else if let total = intOrNil(usage["totalTokens"]) {
            // Malformed total-only usage has no recoverable bucket split; preserve its aggregate total.
            input = total
            output = 0
            cacheWrite = 0
            cacheRead = 0
        } else {
            return nil
        }
        return Entry(
            id: id, date: date, localDay: fmt.string(from: date), model: model,
            input: input, output: output, cacheWrite: cacheWrite, cacheRead: cacheRead,
            explicitCost: (usage["cost"] as? [String: Any]).flatMap { doubleOrNil($0["total"]) },
            costIsEstimate: true, costUnavailable: !hasGranularUsage)
    }

    private static func piMessageDate(_ message: [String: Any], envelope: [String: Any]) -> Date? {
        if let milliseconds = doubleOrNil(message["timestamp"]), milliseconds > 0 {
            return Date(timeIntervalSince1970: milliseconds / 1_000)
        }
        return piEnvelopeDate(envelope)
    }

    private static func piEnvelopeDate(_ envelope: [String: Any]) -> Date? {
        guard let timestamp = envelope["timestamp"] as? String else { return nil }
        return ISO8601Parser.date(from: timestamp)
    }

    // MARK: Codex parsing

    struct CodexUsageVector: Equatable, Codable, Sendable {
        let input: Int
        let cachedInput: Int
        let cacheWriteInput: Int
        let output: Int
        let reasoningOutput: Int
        let total: Int

        /// Read cumulative usage with `intOrNil`: the `Int(d)` in `intValue` traps (crashes) on values like `1e30`,
        /// and that file stays on disk and kills the app on every run. Clamping is a safer degradation than a crash.
        init(_ raw: [String: Any]) {
            input = intOrNil(raw["input_tokens"]) ?? 0
            cachedInput = intOrNil(raw["cached_input_tokens"]) ?? 0
            cacheWriteInput = intOrNil(raw["cache_write_input_tokens"]) ?? 0
            output = intOrNil(raw["output_tokens"]) ?? 0
            reasoningOutput = intOrNil(raw["reasoning_output_tokens"]) ?? 0
            total = intOrNil(raw["total_tokens"]) ?? 0
        }

        var fingerprint: String {
            "\(input),\(cachedInput),\(cacheWriteInput),\(output),\(reasoningOutput),\(total)"
        }

        /// Billable component sum used for Entry construction (mirrors parseCodexLine mapping).
        var billableComponents: Int {
            max(0, input - cachedInput) + cachedInput + output
        }

        func isLower(than previous: Self) -> Bool {
            input < previous.input
                || cachedInput < previous.cachedInput
                || cacheWriteInput < previous.cacheWriteInput
                || output < previous.output
                || reasoningOutput < previous.reasoningOutput
                || total < previous.total
        }
    }

    struct CodexUsageState: Equatable, Codable, Sendable {
        let cumulative: CodexUsageVector
        let last: CodexUsageVector

        var fingerprint: String {
            "\(cumulative.fingerprint)|\(last.fingerprint)"
        }
    }

    private struct ParsedCodexToken {
        let entry: Entry
        /// Older records may lack cumulative usage. Such records are not judged as the same state.
        let usageState: CodexUsageState?
    }

    private struct CodexSessionMeta {
        let id: String?
        let parentID: String?
        let date: Date?
        let isSubagent: Bool
    }

    struct CodexUsageEvent: Codable, Sendable {
        let entry: Entry
        let usageState: CodexUsageState?
        let sessionID: String?
    }

    struct CodexParsedRollout: Codable, Sendable {
        let path: String
        let sessionID: String?
        let parentSessionID: String?
        let forkedAt: Date?
        let isSubagent: Bool
        let events: [CodexUsageEvent]
    }

    private struct CodexResolvedEvent {
        let entry: Entry
        let usageState: CodexUsageState?
    }

    private struct CodexResolvedRollout {
        let history: [CodexResolvedEvent]
        let ownedEntries: [Entry]
    }

    /// Codex usage entries. Maps the last_token_usage (per-turn delta) of a token_count event to the four token kinds.
    /// - input (non-cached) = input_tokens − cached_input_tokens, cacheRead = cached_input_tokens
    /// - output = output_tokens (reasoning is already included in output), cacheWrite = 0
    /// - When every component is 0 and only total_tokens is present: put it in input only if the session is total-only
    ///   or last.total == cumulative.total; a fork zero-context turn stays 0.
    /// Parses one Codex file (per session, the per-turn delta of token_count events). The cache calls it per file.
    static func parseCodexFile(_ url: URL, fmt: DateFormatter) -> [Entry] {
        let rollout = parseCodexRollout(url, fmt: fmt)
        return resolveCodexRollouts([rollout], includedPaths: [rollout.path])
    }

    /// Parses only information inside the file. Whether it is a fork replay is checked against other rollouts. A file that cannot be read is an empty rollout.
    static func parseCodexRollout(_ url: URL, fmt: DateFormatter) -> CodexParsedRollout {
        readCodexRollout(url, fmt: fmt) ?? emptyCodexRollout(url)
    }

    static func emptyCodexRollout(_ url: URL) -> CodexParsedRollout {
        CodexParsedRollout(path: url.path, sessionID: nil, parentSessionID: nil, forkedAt: nil, isSubagent: false,
                           events: [])
    }

    /// `parseCodexRollout`, nil when the file cannot be read: a cache must not store that failure as an empty file
    /// under the file's current signature, which kept its tokens out until the file changed again.
    static func readCodexRollout(_ url: URL, fmt: DateFormatter) -> CodexParsedRollout? {
        var events: [CodexUsageEvent] = []
        var turn = 0
        var sessionID: String?
        var parentSessionID: String?
        var forkedAt: Date?
        var isSubagent = false
        var currentSessionID: String?
        var previousUsageState: (sessionID: String, state: CodexUsageState)?
        // A missing model keeps tokens, but remains unpriced until a turn_context identifies it.
        var model = "codex"
        do {
            try forEachCodexLine(in: url) { line in
                autoreleasepool {   // Drain JSONSerialization's autoreleased objects per line (keeps the cold-parse peak down)
                    // Data.range searches bytes, so unlike the grapheme scan of String.contains it can skip
                    // non-target lines cheaply. Most of a large rollout is response_item/delta, and only the three
                    // kinds needed for usage aggregation are JSON-parsed.
                    if line.range(of: codexSessionMetaMarker) != nil,
                       let meta = codexSessionMeta(line) {
                        if sessionID == nil {
                            // A subagent meta may have the child as `id` and the parent as `session_id`, so `id` takes priority.
                            sessionID = meta.id
                            parentSessionID = meta.parentID
                            forkedAt = meta.date
                            isSubagent = meta.isSubagent
                        }
                        if let id = meta.id, id != currentSessionID {
                            currentSessionID = id
                            previousUsageState = nil
                        }
                    }
                    if line.range(of: codexModelMarker) != nil, let m = codexModel(line) { model = m }
                    guard line.range(of: codexTokenCountMarker) != nil else { return }
                    guard let parsed = parseCodexLine(
                        line, file: url.lastPathComponent, turn: turn, model: model, fmt: fmt
                    ) else { return }
                    defer { turn += 1 }

                    // Codex may record the same cumulative/last usage state again. Normalize inside the file
                    // before replay trimming. If consecutive token_count states of the same session are equal down to
                    // the full vector, they are the same snapshot with no new token contribution, so keep it once.
                    if let state = parsed.usageState, let sessionID = currentSessionID {
                        if let previous = previousUsageState,
                           previous.sessionID == sessionID,
                           previous.state == state {
                            return
                        }
                        previousUsageState = (sessionID, state)
                    } else {
                        previousUsageState = nil
                    }
                    events.append(CodexUsageEvent(
                        entry: parsed.entry,
                        usageState: parsed.usageState,
                        sessionID: currentSessionID
                    ))
                }
            }
        } catch {
            return nil
        }
        return CodexParsedRollout(
            path: url.path,
            sessionID: sessionID,
            parentSessionID: parentSessionID,
            forkedAt: forkedAt,
            isSubagent: isSubagent,
            events: events
        )
    }

    /// Iterates a large JSONL with memory independent of file size. Only one completed line is owned at a time,
    /// so the peak scales with the longest line plus the chunk size, not the whole file.
    private static func forEachCodexLine(in url: URL, body: (Data) -> Void) throws {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        let chunkSize = 1024 * 1024
        var buffer = Data()
        buffer.reserveCapacity(chunkSize)

        while true {
            let readChunk = try autoreleasepool { () throws -> Bool in
                guard let chunk = try handle.read(upToCount: chunkSize), !chunk.isEmpty else {
                    return false
                }

                buffer.append(chunk)
                var lineStart = buffer.startIndex
                while lineStart < buffer.endIndex,
                      let newline = buffer[lineStart...].firstIndex(of: 0x0A) {
                    if lineStart < newline {
                        body(Data(buffer[lineStart..<newline]))
                    }
                    lineStart = buffer.index(after: newline)
                }
                if lineStart != buffer.startIndex {
                    buffer.removeSubrange(buffer.startIndex..<lineStart)
                }
                // Also drain the autoreleased backing storage created by FileHandle's Data bridge on every chunk.
                // Without this boundary, RSS can accumulate until the whole file is read, even with a small chunk size.
                return true
            }
            if !readChunk { break }
        }

        if !buffer.isEmpty { body(buffer) }
    }

    private static let codexSessionMetaMarker = Data("session_meta".utf8)
    private static let codexModelMarker = Data("\"model\"".utf8)
    private static let codexTokenCountMarker = Data("token_count".utf8)

    /// A rollout file handled by the parent search. The cache invalidates a blob by `(path, mtime, size)` while the
    /// reader only splits the lookup window by mtime, so the two paths share the same representation.
    struct CodexRolloutFile {
        let url: URL
        let mtime: Date
        let size: Int
        var path: String { url.path }
    }

    /// Session id lookup state. `known(nil)` means the probe finished without finding an id, and it must be
    /// distinguished from `unknown` so the same file is not reopened on every refresh.
    enum CodexSessionIDKnowledge {
        case unknown
        case known(String?)
    }

    /// All rollout files of the Codex roots (with mtime and size). Files outside the lookup window are still parent candidates, so they are not filtered out.
    static func codexRolloutFiles(in root: URL) -> [CodexRolloutFile] {
        guard let en = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }
        var out: [CodexRolloutFile] = []
        for case let url as URL in en where url.pathExtension == "jsonl" {
            guard let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]),
                  let mtime = values.contentModificationDate else { continue }
            out.append(CodexRolloutFile(url: url, mtime: mtime, size: values.fileSize ?? 0))
        }
        return out
    }

    /// Merges several directories, such as the active and archived roots, into one Codex file set.
    /// The common root normalization first folds symlinks and nested roots; even if the same rollout is briefly visible
    /// in both roots during a move, the real event dedup is handled by the session/state IDs of
    /// `resolveCodexRollouts`.
    static func codexRolloutFiles(in roots: [URL]) -> [CodexRolloutFile] {
        normalizedRoots(roots)
            .flatMap { codexRolloutFiles(in: $0) }
            .sorted { $0.path < $1.path }
    }

    /// Starting from rollouts inside the lookup window, pulls in as dependencies the parents (and their parents) needed
    /// for replay comparison, because Codex cannot settle its own usage from a fork file alone.
    ///
    /// The reader (direct parsing) and the cache (blob reuse) use **the same expansion rule**, so only the file
    /// representation is shared, and the three parts that differ (parsing, already known session ids, file content
    /// probe) are injected. If the rule were duplicated on both sides, fixing one would leave the other's tests green.
    /// (The closures are non-escaping: the cache calls them while touching actor-isolated state.)
    static func expandCodexParentClosure(
        windowFiles: [CodexRolloutFile],
        allFiles: [CodexRolloutFile],
        load: (CodexRolloutFile) -> CodexParsedRollout,
        sessionIDKnowledge: (CodexRolloutFile) -> CodexSessionIDKnowledge,
        probeSessionID: (CodexRolloutFile) -> String?
    ) -> (rollouts: [CodexParsedRollout], includedPaths: Set<String>) {
        var rolloutsByPath = Dictionary(
            uniqueKeysWithValues: windowFiles.map { file in
                let rollout = load(file)
                return (rollout.path, rollout)
            }
        )
        let includedPaths = Set(windowFiles.map(\.path))

        var pendingParentIDs = Set(rolloutsByPath.values.compactMap(\.parentSessionID))
        var searchedParentIDs: Set<String> = []
        while let parentID = pendingParentIDs.subtracting(searchedParentIDs).first {
            searchedParentIDs.insert(parentID)
            if rolloutsByPath.values.contains(where: { $0.sessionID == parentID }) { continue }

            // A hint only picks candidates; adoption is decided only by the session id of the real payload.
            func adopt(_ candidates: [CodexRolloutFile]) -> Bool {
                var resolved = false
                for candidate in candidates {
                    let parent = load(candidate)
                    guard parent.sessionID == parentID else { continue }
                    rolloutsByPath[parent.path] = parent
                    resolved = true
                    if let ancestorID = parent.parentSessionID {
                        pendingParentIDs.insert(ancestorID)
                    }
                }
                return resolved
            }

            let unresolved = allFiles.filter { !rolloutsByPath.keys.contains($0.path) }
            // Narrow the candidates by already known session ids and file names and check them first (without opening files).
            let hinted = unresolved.filter {
                switch sessionIDKnowledge($0) {
                case .known(let id):
                    // A file whose session id is known is judged by that value only. Looking at the file name too would
                    // select a candidate whose id differs, and even with a warm index the same file would be fully re-parsed on every refresh.
                    return id == parentID
                case .unknown:
                    return isUsableFilenameHint(parentID)
                        && $0.url.lastPathComponent.contains(parentID)
                }
            }
            if adopt(hinted) { continue }

            // If there was no hint or all failed verification, open only the files that can be known only from their content.
            // A file whose session id is already known has a value that is not the parentID, so there is no reason to reopen it.
            let hintedPaths = Set(hinted.map(\.path))
            _ = adopt(unresolved.filter {
                guard !hintedPaths.contains($0.path),
                      case .unknown = sessionIDKnowledge($0) else { return false }
                return probeSessionID($0) == parentID
            })
        }
        return (Array(rolloutsByPath.values), includedPaths)
    }

    static func codexEntries(modifiedSince: Date, root: URL? = nil) -> [Entry] {
        let fmt = localDayFormatter()
        let roots = root.map { [$0] } ?? codexSessionRoots(
            customRootsValue: CustomScanRoots.storedValue(for: "codex"))
        let allFiles = codexRolloutFiles(in: roots)
        // A path used by tests or without the cache: with no known session ids, find the parent using only file name hints and the probe.
        let (rollouts, includedPaths) = expandCodexParentClosure(
            windowFiles: allFiles.filter { $0.mtime >= modifiedSince },
            allFiles: allFiles,
            load: { parseCodexRollout($0.url, fmt: fmt) },
            sessionIDKnowledge: { _ in .unknown },
            probeSessionID: { codexRolloutSessionID(at: $0.url) }
        )
        return resolveCodexRollouts(rollouts, includedPaths: includedPaths)
    }

    /// Is this id usable for partial file-name matching of parent candidates?
    /// A degenerate value (an empty string, or only a separator like `"-"`) matches almost every rollout file name, so the
    /// candidate filter filters nothing and every rollout gets fully parsed (measured on 300 files: 0.009s -> 18.2s).
    /// This is only a cheap pre-filter that does not open files; content comparison still runs for what passes.
    static func isUsableFilenameHint(_ id: String) -> Bool {
        id.count >= 4 && id.contains { $0.isLetter || $0.isNumber }
    }

    private static func codexSessionMeta(_ line: Data) -> CodexSessionMeta? {
        guard let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              (obj["type"] as? String) == "session_meta",
              let payload = obj["payload"] as? [String: Any] else { return nil }
        let id = (payload["id"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            ?? (payload["session_id"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        let parentID = (payload["forked_from_id"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            ?? (payload["parent_thread_id"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        let date = (obj["timestamp"] as? String).flatMap { ISO8601Parser.date(from: $0) }
        let source = payload["source"] as? [String: Any]
        let isSubagent = (payload["thread_source"] as? String) == "subagent"
            || source?["subagent"] != nil
        return CodexSessionMeta(id: id, parentID: parentID, date: date, isSubagent: isSubagent)
    }

    /// Upper bound of the total bytes the probe reads. If the bound is hit without completing a line, it stops here
    /// (buffer ⊆ bytes read), so an abnormally long single line also stays inside the same budget.
    /// Metadata beyond the bound is nil: the parent is not found and it falls back to timing. Measured: the first
    /// `session_meta` line has a median of ~22KB and a maximum of ~46KB (mostly `dynamic_tools` and `base_instructions`), so 1MiB leaves ~22x headroom.
    static let codexProbeByteLimit = 1 << 20

    private static let codexProbeChunkSize = 64 * 1024

    private enum CodexProbeOutcome {
        case sessionID(String?)   // session_meta found: nil if the id is empty (keeps existing behavior)
        case stop                 // reached token_count: there was no meta before it
        case invalid              // a non-empty line is not UTF-8: do not mistake a later one for metadata
        case keepScanning
    }

    /// A metadata-only probe to find an old parent dependency. It does not read the whole large rollout.
    ///
    /// **Do not decode a fixed-size prefix as a whole.** If the cut falls in the middle of a multibyte character,
    /// `String(data:encoding:)` returns nil for the whole thing (measured: 14 of 109 local rollouts failed a strict
    /// decode at the 64KB boundary) and wrongly reports "no session id", and the same happens when the first line is longer than the cut.
    /// -> Read chunks but decode **only lines completed by a newline**.
    /// A `nil` result means **it was read normally but holds no usable metadata** (no meta, token_count first, a
    /// corrupted line, or bound exceeded; all are deterministic properties of the file content, so retrying gives the same).
    /// If the file cannot be opened or read, it throws. Merging the two would freeze a transient I/O failure in the
    /// cache as "no session id", and the wrong verdict would persist until the file's mtime or size changes.
    static func probeCodexRolloutSessionID(
        at url: URL,
        byteLimit: Int = codexProbeByteLimit
    ) throws -> String? {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var buffer = Data()
        var read = 0
        while read < byteLimit {
            // Read only up to the remaining budget to respect the bound exactly (a 0-byte request would be mistaken for EOF).
            guard let chunk = try handle.read(upToCount: min(codexProbeChunkSize, byteLimit - read)),
                  !chunk.isEmpty else {
                // EOF: a last line ending without a newline is also treated as a completed line.
                if case .sessionID(let id) = codexProbeOutcome(of: buffer) { return id }
                return nil
            }
            read += chunk.count
            buffer.append(chunk)
            var lineStart = buffer.startIndex
            while lineStart < buffer.endIndex,
                  let newline = buffer[lineStart...].firstIndex(of: 0x0A) {
                let line = Data(buffer[lineStart..<newline])
                let nextLineStart = buffer.index(after: newline)
                switch codexProbeOutcome(of: line) {
                case .sessionID(let id): return id
                case .stop, .invalid: return nil
                case .keepScanning: lineStart = nextLineStart
                }
            }
            // Instead of copying the whole remaining buffer per line, remove the prefix consumed by this chunk once.
            if lineStart != buffer.startIndex {
                buffer.removeSubrange(buffer.startIndex..<lineStart)
            }
        }
        // Even if the file ends exactly at byteLimit without a newline, accept it if it is one completed JSON line.
        if case .sessionID(let id) = codexProbeOutcome(of: buffer) { return id }
        return nil   // bound reached: no meta found yet, or the line is not complete
    }

    /// Convenience API that merges a read failure into the same `nil` as "no metadata".
    /// **Callers that persist the result must use `probeCodexRolloutSessionID`**: persisting a `nil` obtained
    /// from this wrapper would freeze a transient I/O failure.
    static func codexRolloutSessionID(at url: URL, byteLimit: Int = codexProbeByteLimit) -> String? {
        try? probeCodexRolloutSessionID(at: url, byteLimit: byteLimit)
    }

    private static func codexProbeOutcome(of line: Data) -> CodexProbeOutcome {
        guard !line.isEmpty else { return .keepScanning }
        // Skipping a corrupted line could mistake a parent meta reinserted later for this file's id, so stop.
        // The probe has a 1MiB bound, so the UTF-8 validation cost is limited.
        guard String(data: line, encoding: .utf8) != nil else { return .invalid }
        if line.range(of: codexSessionMetaMarker) != nil,
           let meta = codexSessionMeta(line) { return .sessionID(meta.id) }
        if line.range(of: codexTokenCountMarker) != nil { return .stop }
        return .keepScanning
    }

    /// Among rollouts with a confirmed parent relation, compare usage-state prefixes and remove only replays that were really copied.
    /// Only for manual forks whose parent cannot be found, fall back to the existing 1-second trimming.
    /// Subagents confirmed on real fixtures to have no replay are all kept, whether or not the parent file exists.
    static func resolveCodexRollouts(
        _ rollouts: [CodexParsedRollout],
        includedPaths: Set<String>
    ) -> [Entry] {
        let bySession = Dictionary(grouping: rollouts.compactMap { rollout in
            rollout.sessionID.map { ($0, rollout) }
        }, by: \.0).mapValues { $0.map(\.1).sorted { $0.path < $1.path } }
        let byPath = Dictionary(uniqueKeysWithValues: rollouts.map { ($0.path, $0) })
        var memo: [String: CodexResolvedRollout] = [:]

        func resolve(_ rollout: CodexParsedRollout, visiting: inout Set<String>) -> CodexResolvedRollout {
            if let cached = memo[rollout.path] { return cached }
            guard visiting.insert(rollout.path).inserted else {
                return resolveOwnedEvents(rollout, replayCount: fallbackReplayCount(rollout))
            }
            defer { visiting.remove(rollout.path) }

            var bestParentMatch: (replayCount: Int, history: [CodexResolvedEvent])?
            if let parentID = rollout.parentSessionID {
                for candidate in bySession[parentID] ?? [] where candidate.path != rollout.path {
                    let resolvedParent = resolve(candidate, visiting: &visiting)
                    // If no prefix overlaps at all (=0), there is no basis for comparison even though a parent was found.
                    // Counting it as a candidate would cut nothing with replayCount 0 and also skip the time fallback,
                    // which is worse than not finding a parent (a fork whose first vector already diverges after a CLI change). Filter it out here so
                    // `bestParentMatch` holds only "parents with a really overlapping prefix".
                    guard let replayCount = comparableUsagePrefixCount(
                        rollout.events,
                        resolvedParent.history
                    ), replayCount > 0 else { continue }
                    if let current = bestParentMatch {
                        if replayCount > current.replayCount {
                            bestParentMatch = (replayCount, resolvedParent.history)
                        }
                    } else {
                        bestParentMatch = (replayCount, resolvedParent.history)
                    }
                }
            }

            let resolved: CodexResolvedRollout
            if let bestParentMatch {
                resolved = resolveOwnedEvents(
                    rollout,
                    replayCount: bestParentMatch.replayCount,
                    inheritedHistory: Array(
                        bestParentMatch.history.prefix(bestParentMatch.replayCount)
                    )
                )
            } else if rollout.parentSessionID != nil {
                // The parent was not found, or an older usage lacks cumulative state, so a structural comparison is impossible.
                // Real subagents are kept via fallbackReplayCount, and only manual forks use the existing time fallback.
                resolved = resolveOwnedEvents(rollout, replayCount: fallbackReplayCount(rollout))
            } else {
                resolved = resolveOwnedEvents(rollout, replayCount: 0)
            }
            memo[rollout.path] = resolved
            return resolved
        }

        var result: [Entry] = []
        for path in includedPaths.sorted() {
            guard let rollout = byPath[path] else { continue }
            var visiting: Set<String> = []
            result.append(contentsOf: resolve(rollout, visiting: &visiting).ownedEntries)
        }
        return dedupCodexCanonicalEntries(result)
    }

    /// Even if the same canonical state remains in several files, keep the earliest record, closest to the original time.
    /// The token vector is part of the ID, so keep-earliest rather than keep-max seems the right fit for Codex's date semantics.
    private static func dedupCodexCanonicalEntries(_ entries: [Entry]) -> [Entry] {
        var byID: [String: Entry] = [:]
        var order: [String] = []
        for entry in entries {
            if let existing = byID[entry.id] {
                if entry.date < existing.date { byID[entry.id] = entry }
            } else {
                byID[entry.id] = entry
                order.append(entry.id)
            }
        }
        return order.compactMap { byID[$0] }
    }

    /// Length of the common prefix of comparable full usage states. `nil` does not mean prefix 0: it means there is no
    /// cumulative state, so a structural comparison is impossible in the first place.
    private static func comparableUsagePrefixCount(
        _ child: [CodexUsageEvent],
        _ parent: [CodexResolvedEvent]
    ) -> Int? {
        if child.isEmpty { return 0 }
        guard !parent.isEmpty else { return nil }
        var count = 0
        while count < child.count, count < parent.count {
            guard let childState = child[count].usageState,
                  let parentState = parent[count].usageState else { return nil }
            guard childState == parentState else { break }
            count += 1
        }
        return count
    }

    private static func fallbackReplayCount(_ rollout: CodexParsedRollout) -> Int {
        // Confirmed 0.142.5/0.145.0 subagents only insert parent metadata and do not replay token_count.
        // Do not drop the first real subagent turn with the timing heuristic just because the parent file was deleted.
        if rollout.isSubagent { return 0 }
        let events = rollout.events
        guard events.count > 1 else { return events.isEmpty ? 0 : 1 }
        var count = 1
        while count < events.count {
            let gap = events[count].entry.date.timeIntervalSince(events[count - 1].entry.date)
            guard gap < forkReplayMaximumGap else { break }
            count += 1
        }
        return count
    }

    private static func resolveOwnedEvents(
        _ rollout: CodexParsedRollout,
        replayCount: Int,
        inheritedHistory: [CodexResolvedEvent] = []
    ) -> CodexResolvedRollout {
        var history = inheritedHistory
        var ownedEntries: [Entry] = []
        var epoch = 0
        var previousCumulative: CodexUsageVector?
        var previousOwner: String?

        for event in rollout.events.dropFirst(replayCount) {
            // The unmatched suffix of a fork file belongs to the child even after the embedded parent meta.
            // A real session switch in a non-fork file follows the session id at the event time.
            let owner = rollout.parentSessionID == nil
                ? (event.sessionID ?? rollout.sessionID)
                : rollout.sessionID
            if owner != previousOwner {
                epoch = 0
                previousCumulative = nil
                previousOwner = owner
            }
            let priorCumulative = previousCumulative
            if let cumulative = event.usageState?.cumulative {
                if let priorCumulative, cumulative.isLower(than: priorCumulative) {
                    epoch += 1
                }
                previousCumulative = cumulative
            } else {
                previousCumulative = nil
            }

            let entry: Entry
            if let owner, let state = event.usageState {
                let filled = Self.codexEntryTrustingTotalOnlyLast(
                    event.entry, state: state, previousCumulative: priorCumulative
                )
                entry = replacingID(
                    of: filled,
                    with: "codex|\(owner)|\(epoch)|\(state.fingerprint)"
                )
            } else {
                // Older records without cumulative usage or a session id keep the existing positional id.
                entry = event.entry
            }
            ownedEntries.append(entry)
            history.append(CodexResolvedEvent(entry: entry, usageState: event.usageState))
        }
        return CodexResolvedRollout(history: history, ownedEntries: ownedEntries)
    }

    /// Mid-session turns where last components are 0 but cumulative.total grew since the
    /// previous kept event. parseCodexLine cannot see the previous vector, so fill Entry here.
    private static func codexEntryTrustingTotalOnlyLast(
        _ entry: Entry,
        state: CodexUsageState,
        previousCumulative: CodexUsageVector?
    ) -> Entry {
        guard entry.total == 0,
              state.last.billableComponents == 0,
              state.last.total > 0,
              let previous = previousCumulative,
              state.cumulative.total > previous.total else { return entry }
        return Entry(
            id: entry.id,
            date: entry.date,
            localDay: entry.localDay,
            model: entry.model,
            input: state.last.total,
            output: 0,
            cacheWrite: 0,
            cacheRead: 0,
            explicitCost: entry.explicitCost,
            costIsEstimate: entry.costIsEstimate,
            costUnavailable: true
        )
    }

    private static func replacingID(of entry: Entry, with id: String) -> Entry {
        Entry(
            id: id,
            date: entry.date,
            localDay: entry.localDay,
            model: entry.model,
            input: entry.input,
            output: entry.output,
            cacheWrite: entry.cacheWrite,
            cacheRead: entry.cacheRead,
            explicitCost: entry.explicitCost,
            costIsEstimate: entry.costIsEstimate,
            costUnavailable: entry.costUnavailable
        )
    }

    private static func parseCodexLine(
        _ line: Data, file: String, turn: Int, model: String, fmt: DateFormatter
    ) -> ParsedCodexToken? {
        guard let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              let payload = obj["payload"] as? [String: Any],
              (payload["type"] as? String) == "token_count",
              let info = payload["info"] as? [String: Any],
              let last = info["last_token_usage"] as? [String: Any],
              let ts = obj["timestamp"] as? String,
              let date = ISO8601Parser.date(from: ts) else { return nil }
        let inputTotal = intValue(last["input_tokens"])
        let cached = intValue(last["cached_input_tokens"])
        let output = intValue(last["output_tokens"])
        let nonCachedInput = max(0, inputTotal - cached)
        let lastTotal = intValue(last["total_tokens"])
        // Some Codex turns leave every last_* component at 0 while total_tokens is set.
        // Trust that total only when the event itself says the session is total-only, or when
        // last.total equals the whole cumulative total (sole/first turn). Do NOT trust the
        // post-replay "zero-context" shape in Fixtures/CodexFork/child.jsonl, cumulative
        // already has a full component breakdown and last.total is not part of cum growth.
        let input: Int
        let out: Int
        let cacheRead: Int
        if nonCachedInput + cached + output == 0, lastTotal > 0,
           Self.shouldTrustCodexTotalOnlyLast(
               lastTotal: lastTotal,
               cumulative: (info["total_token_usage"] as? [String: Any]).map(CodexUsageVector.init)
           ) {
            input = lastTotal
            out = 0
            cacheRead = 0
        } else {
            input = nonCachedInput
            out = output
            cacheRead = cached
        }
        let entry = Entry(
            id: "codex|\(file)|\(turn)",
            date: date, localDay: fmt.string(from: date), model: model,
            input: input, output: out, cacheWrite: 0, cacheRead: cacheRead,
            costUnavailable: nonCachedInput + cached + output == 0 && lastTotal > 0)
        let usageState = (info["total_token_usage"] as? [String: Any]).map {
            CodexUsageState(cumulative: CodexUsageVector($0), last: CodexUsageVector(last))
        }
        return ParsedCodexToken(entry: entry, usageState: usageState)
    }

    /// Whether a zero-component `last_token_usage` should contribute `total_tokens` to Entry.
    /// - No cumulative field: total is the only signal → trust.
    /// - Cumulative also component-empty with a positive total → trust.
    /// - `last.total == cumulative.total` → this turn accounts for the whole session → trust.
    /// - Otherwise (fork post-replay zero-context turn): keep Entry at 0.
    private static func shouldTrustCodexTotalOnlyLast(
        lastTotal: Int, cumulative: CodexUsageVector?
    ) -> Bool {
        guard let cumulative else { return true }
        if cumulative.billableComponents == 0, cumulative.total > 0 { return true }
        return cumulative.total == lastTotal
    }

    // MARK: Gemini parsing

    /// Parses Gemini CLI session files (~/.gemini/tmp/<hash>/chats/session-*.jsonl and legacy .json).
    /// - New .jsonl: line-based records, the inline tokens of a type=="gemini" message, or the tokens of
    ///   type=="message_update" (for the same id, the last value is final).
    /// - Legacy .json: message.tokens of a single ConversationRecord { messages: [...] }.
    /// Token mapping (preserves usageMetadata meaning, Entry.total == totalTokenCount):
    ///   input = (input − cached) + tool (toolUsePrompt, input side) / cacheRead = cached
    ///   output = output + thoughts (output-side reasoning) / cacheWrite = 0
    static func parseGeminiFile(_ url: URL, fmt: DateFormatter) -> [Entry] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        let file = url.lastPathComponent
        // message id -> (record, tokens): updated if a message_update comes later
        var byID: [String: Entry] = [:]
        var order: [String] = []

        func absorb(_ obj: [String: Any], fallbackTimestamp: Date?) {
            guard let tokens = obj["tokens"] as? [String: Any] else { return }
            let id = (obj["id"] as? String) ?? UUID().uuidString
            let ts = (obj["timestamp"] as? String).flatMap { ISO8601Parser.date(from: $0) } ?? fallbackTimestamp
            guard let date = ts else { return }
            let input = intValue(tokens["input"])
            let cached = intValue(tokens["cached"])
            let entry = Entry(
                id: "gemini|\(file)|\(id)", date: date, localDay: fmt.string(from: date),
                model: (obj["model"] as? String) ?? "gemini",
                input: max(0, input - cached) + intValue(tokens["tool"]),
                output: intValue(tokens["output"]) + intValue(tokens["thoughts"]),
                cacheWrite: 0, cacheRead: cached)
            if byID[id] == nil { order.append(id) }
            byID[id] = entry   // the update record is the final value
        }

        if url.pathExtension == "jsonl" {
            guard let text = String(data: data, encoding: .utf8) else { return [] }
            var lastTimestamp: Date?
            for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
                autoreleasepool {   // Drain JSONSerialization's autoreleased objects per line (keeps the cold-parse peak down)
                    guard line.contains("\"tokens\"") || line.contains("\"timestamp\"") else { return }
                    guard let d = String(line).data(using: .utf8),
                          let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return }
                    if let ts = (obj["timestamp"] as? String).flatMap({ ISO8601Parser.date(from: $0) }) {
                        lastTimestamp = ts
                    }
                    absorb(obj, fallbackTimestamp: lastTimestamp)
                }
            }
        } else {
            // Legacy single JSON: the messages array
            guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let messages = obj["messages"] as? [[String: Any]] else { return [] }
            let sessionStart = (obj["startTime"] as? String).flatMap { ISO8601Parser.date(from: $0) }
            for m in messages { absorb(m, fallbackTimestamp: sessionStart) }
        }
        return order.compactMap { byID[$0] }
    }

    static func geminiEntries(modifiedSince: Date, root: URL? = nil) -> [Entry] {
        let fmt = localDayFormatter()
        let roots = root.map { [$0] } ?? geminiScanRoots(
            customRootsValue: CustomScanRoots.storedValue(for: "gemini"))
        var entries: [Entry] = []
        for scanRoot in roots {
            for file in jsonlFiles(in: scanRoot, modifiedSince: modifiedSince, allowJSON: true) {
                entries.append(contentsOf: parseGeminiFile(file, fmt: fmt))
            }
        }
        return dedupKeepMax(entries)
    }

    // MARK: Grok parsing

    /// The only file in a session directory that holds tokens. The conversation items of `chat_history.jsonl` have no
    /// usage field and `events.jsonl` only keeps turn results, so scanning them too just bloats the cache with empty blobs.
    static let grokUpdatesFileName = "updates.jsonl"

    /// Grok CLI session root. Like the CLI, `$GROK_HOME` takes priority.
    /// A GUI app does not inherit the shell environment, so read it through `UsageEnvironment`: looking only at the
    /// process environment would make a user who exports it in `~/.zshrc` silently see 0 only in the app.
    static var grokSessionsDir: URL {
        if let home = UsageEnvironment.value("GROK_HOME")?
            .trimmingCharacters(in: .whitespacesAndNewlines), !home.isEmpty {
            return URL(fileURLWithPath: home).appendingPathComponent("sessions")
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".grok/sessions")
    }

    /// Grok CLI login file (`$GROK_HOME/auth.json`), next to the sessions folder.
    static var grokAuthFile: URL {
        grokSessionsDir.deletingLastPathComponent().appendingPathComponent("auth.json")
    }

    /// Parses a Grok CLI session file (`~/.grok/sessions/<id>/updates.jsonl`).
    ///
    /// Reads only the `usage` of the `sessionUpdate:"turn_completed"` lines appended durably at the end of each turn
    /// (= the usage of that one prompt turn). The line envelope is
    ///
    /// Other token fields in the same file (`_meta.totalTokens`, auto-compact/subagent progress events) are the
    /// *context window size*, not usage: mixing them in would greatly inflate the totals. Only the `usage` of `turn_completed` is read.
    /// Turns of a branch discarded by a rewind are still counted: rewinding does not undo tokens already billed (a different question from replaying the conversation).
    ///
    /// Token mapping, arranged so that `Entry.total == usage.totalTokens` holds:
    /// - `inputTokens` (camelCase) is the whole prompt **including cache reads** ->
    ///   `input = inputTokens − cachedReadTokens`, `cacheRead = cachedReadTokens`.
    /// - `input_tokens` (snake_case) is **already excluding cache**, so it is input as is. The two spellings differ
    ///   in meaning, so branch on the spelling of the value (treating them the same would subtract the cached part twice).
    /// - `output = outputTokens` (reasoning is included in output), `cacheWrite = 0`
    ///   (Grok folds cache writes into prompt tokens).
    static func parseGrokFile(_ url: URL, fmt: DateFormatter) -> [Entry] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        var out: [Entry] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            // updates.jsonl keeps every streaming chunk as a line (tens of thousands of lines per session) ->
            // filter by string before JSON parsing.
            guard line.contains("turn_completed") else { continue }
            autoreleasepool {   // Drain JSONSerialization's autoreleased objects per line
                if let e = parseGrokLine(String(line), fmt: fmt) { out.append(e) }
            }
        }
        return dedupKeepMax(out)
    }

    static func grokEntries(modifiedSince: Date, root: URL? = nil) -> [Entry] {
        let fmt = localDayFormatter()
        let roots = root.map { [$0] } ?? grokSessionRoots(
            customRootsValue: CustomScanRoots.storedValue(for: "grok"))
        var entries: [Entry] = []
        for scanRoot in roots {
            for file in jsonlFiles(in: scanRoot, modifiedSince: modifiedSince)
            where isGrokUsageFile(file) {
                entries.append(contentsOf: parseGrokFile(file, fmt: fmt))
            }
        }
        // Even if a fork session copies the parent's updates, the turn id is the same so it is kept once (global dedup).
        return dedupKeepMax(entries)
    }

    /// Is this a file to aggregate: an `updates.jsonl` holding usage that is not a subagent session.
    ///
    /// A subagent session's tokens already fold into the parent turn's usage (RecordSubagentUsage), so counting them here
    /// too would double count. It uses the same judgment the CLI uses to hide them from the session list (the `session_kind` prefix).
    ///
    /// **Decide at the file selection stage**: the parsed-result cache (blob) is invalidated only by the mtime and size of
    /// `updates.jsonl`, but this judgment is based on a neighboring file (`summary.json`). If filtered inside parsing, a
    /// subagent session "parsed before summary had written session_kind" would be frozen in the blob and the double
    /// counting would become permanent (the file no longer changes, so the cache keeps hitting). The selection stage is
    /// re-evaluated on every refresh, so it recovers naturally.
    ///
    /// Known limitation: a subagent completed after the parent turn ended is folded only into the session ledger, not
    /// the parent prompt ledger, so it is undercounted by that much. That is smaller than the per-turn double counting,
    /// so it is the side chosen; in that case the CLI sets usageIsIncomplete on the parent bill, so the cost is also excluded from trust.
    static func isGrokUsageFile(_ url: URL) -> Bool {
        guard url.lastPathComponent == grokUpdatesFileName else { return false }
        return !grokSessionIsSubagent(url.deletingLastPathComponent())
    }

    /// Is the `session_kind` of `summary.json` of the subagent family (subagent/subagent_fork/subagent_resume)?
    /// If the file is missing or unreadable, treat it as a user session: the CLI writes the summary first when creating
    /// a session, so its absence means "a new session with no turn yet" (= nothing to count).
    private static func grokSessionIsSubagent(_ sessionDir: URL) -> Bool {
        // `hidden` is not used: it would also drop normal sessions the user hid by hand, causing undercounting.
        // A subagent always gets its session_kind stamped at creation, so this signal alone is enough.
        guard let data = try? Data(contentsOf: sessionDir.appendingPathComponent("summary.json")),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let kind = obj["session_kind"] as? String else { return false }
        return kind.hasPrefix("subagent")
    }

    private static func parseGrokLine(_ line: String, fmt: DateFormatter) -> Entry? {
        // A line on disk has three layers: envelope -> notification -> update:
        //   {timestamp:<seconds>, method:"_x.ai/session/update", params:{sessionId, update:{sessionUpdate,…}, _meta}}
        // An older line without `method` is the notification itself (no envelope), so accept it as a single layer.
        guard let data = line.data(using: .utf8),
              let envelope = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let notification = (envelope["params"] as? [String: Any]) ?? envelope
        guard let update = notification["update"] as? [String: Any],
              (update["sessionUpdate"] as? String) == "turn_completed",
              let usage = update["usage"] as? [String: Any] else { return nil }
        let meta = notification["_meta"] as? [String: Any]
        // Skip lines marked as replay. The main defense is the turn id dedup below and this is secondary
        // (replay is usually marked only on the transport path and does not remain on disk).
        if boolValue(meta?["isReplay"]) { return nil }
        // The turn identifier is only `prompt_id`. Session paths are not mixed in, so even if a fork copies the parent's
        // updates, the same turn folds into one (a globally unique uuid; synthetic turns get a prefixed uuid). Alternative keys such as
        // `_meta.eventId` are not used: global uniqueness is not guaranteed, so turns of different sessions could be merged.
        guard let turnID = nonEmpty(update["prompt_id"] as? String),
              let date = grokDate(envelope: envelope, meta: meta) else { return nil }

        // Mistaking `null` for "has a value" would wrongly subtract the cached part or turn tokens into 0 -> intOrNil.
        let output = intOrNil(usage["outputTokens"]) ?? intOrNil(usage["output_tokens"]) ?? 0
        let reportedCacheRead = intOrNil(usage["cachedReadTokens"]) ?? intOrNil(usage["cached_read_tokens"]) ?? 0
        let (input, cacheRead): (Int, Int)
        if let full = intOrNil(usage["inputTokens"]) {
            // Cache reads are a subset of the prompt, so they cannot exceed the total. Clamp to keep the identity
            // (flattening with max(0,·) let input+cacheRead exceed inputTokens and silently inflated total).
            let clamped = min(reportedCacheRead, full)
            (input, cacheRead) = (full - clamped, clamped)
        } else {
            // In the headless projection, input_tokens is already the value excluding cache.
            (input, cacheRead) = (intOrNil(usage["input_tokens"]) ?? 0, reportedCacheRead)
        }
        // If it disagrees with the total the source reports, attribute the remainder to output to keep the identity
        // (so the total follows the source even if the per-model row summation changes and the partial sums disagree, the same rule as the other readers).
        if let reportedTotal = intOrNil(usage["totalTokens"]) ?? intOrNil(usage["total_tokens"]) {
            let parts = input + output + cacheRead
            if reportedTotal > parts { return grokEntry(turnID: turnID, date: date, fmt: fmt, usage: usage,
                                                        input: input, output: output + (reportedTotal - parts),
                                                        cacheRead: cacheRead) }
        }
        return grokEntry(turnID: turnID, date: date, fmt: fmt, usage: usage,
                         input: input, output: output, cacheRead: cacheRead)
    }

    private static func grokEntry(turnID: String, date: Date, fmt: DateFormatter, usage: [String: Any],
                                  input: Int, output: Int, cacheRead: Int) -> Entry? {
        guard input + output + cacheRead > 0 else { return nil }   // 0-token turns (cancellations etc.) are not recorded
        return Entry(
            id: "grok|\(turnID)", date: date, localDay: fmt.string(from: date),
            model: grokModel(usage) ?? "grok",
            input: input, output: output, cacheWrite: 0, cacheRead: cacheRead,
            explicitCost: grokCost(usage))
    }

    /// Display model name, picked from the keys of the per-model breakdown. The row with the most tokens represents it (ties by name).
    /// Numbers are always aggregated from totals (leaving no room for the row sum and totals to disagree).
    private static func grokModel(_ usage: [String: Any]) -> String? {
        guard let byModel = (usage["modelUsage"] as? [String: Any])
                ?? (usage["model_usage"] as? [String: Any]) else { return nil }
        var best: (model: String, total: Int)?
        for (model, raw) in byModel.sorted(by: { $0.key < $1.key }) {
            let fields = raw as? [String: Any] ?? [:]
            let total = intOrNil(fields["totalTokens"]) ?? intOrNil(fields["total_tokens"]) ?? 0
            if best == nil || total > best!.total { best = (model, total) }
        }
        return best.flatMap { nonEmpty($0.model) }
    }

    /// Uses only the server-computed cost (1e10 ticks = $1). Discarded if a partial-sum or incomplete-aggregation flag is set
    /// (there is no Grok model price table, so 0 instead of an estimate: no wrong amounts shown).
    private static func grokCost(_ usage: [String: Any]) -> Double? {
        if boolValue(usage["usageIsIncomplete"]) || boolValue(usage["usage_is_incomplete"]) { return nil }
        if boolValue(usage["costIsPartial"]) || boolValue(usage["cost_is_partial"]) { return nil }
        guard let ticks = doubleOrNil(usage["costUsdTicks"]) ?? doubleOrNil(usage["cost_usd_ticks"]),
              ticks.isFinite, ticks >= 0 else { return nil }
        return ticks / 1e10
    }

    /// The turn time **prefers** `_meta.agentTimestampMs` (the time the agent stamped on that turn).
    /// The envelope `timestamp` is the *recording* time (Unix seconds) and is stamped anew when a fork copies the
    /// parent's updates, so using it alone would pile all past usage of a forked session onto the fork date (distorting today/week/month totals).
    /// When copying, only the sessionId of `_meta` is replaced and the rest is preserved, so the original turn time is kept.
    private static func grokDate(envelope: [String: Any], meta: [String: Any]?) -> Date? {
        let ms = doubleOrNil(meta?["agentTimestampMs"]) ?? 0
        if ms > 0 { return Date(timeIntervalSince1970: ms / 1000) }
        let raw = doubleOrNil(envelope["timestamp"]) ?? 0
        // The envelope is in seconds, but variants arriving in milliseconds are also absorbed (same threshold as other local readers).
        if raw > 0 { return Date(timeIntervalSince1970: raw >= 100_000_000_000 ? raw / 1_000 : raw) }
        if let ts = envelope["timestamp"] as? String { return ISO8601Parser.date(from: ts) }
        return nil
    }

    // MARK: omp (oh-my-pi)

    static let defaultOmpSessionsPath = ".omp/agent/sessions"

    /// Scanner/cache share this one root list (same multi-root shape as `piSessionRoots`).
    static var ompSessionRoots: [URL] {
        computeOmpSessionRoots()
    }

    /// Default root + `$OMP_CODING_AGENT_DIR/sessions`. omp (a pi fork) reads
    /// `OMP_CODING_AGENT_DIR` for its agent home; unlike pi there is no separate
    /// session-dir env var (checked against the omp binary's string table; only
    /// `OMP_CODING_AGENT_DIR` exists; `*_SESSION_DIR` is pi-only).
    static func computeOmpSessionRoots(
        agentDirValue: String? = UsageEnvironment.value("OMP_CODING_AGENT_DIR"),
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> [URL] {
        var roots = [home.appendingPathComponent(defaultOmpSessionsPath)]
        if let agentDirValue, !agentDirValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            roots.append(URL(fileURLWithPath: NSString(string: agentDirValue).expandingTildeInPath)
                .appendingPathComponent("sessions"))
        }
        return normalizedRoots(roots)
    }

    /// Parses an omp (pi-format) session file. nil = unreadable (a failed file is not cached,
    /// so the next refresh retries), contract shared with `parsePiFile`.
    ///
    /// Every `type:"message"` + `message.role:"assistant"` line's `message.usage` is summed:
    /// one line is one API response, so no dedup or branch filter is needed (rewound branches
    /// were already billed; same rule as pi-session-manager). Mirroring `parsePiFile`,
    /// `compaction`/`branch_summary` envelope usage counts too and aborted/error messages are
    /// skipped; `usage.input` is already the non-cached input. Subagent sessions
    /// (`<id>/__advisor.jsonl` etc.) are not folded into the parent's usage; they live in their
    /// own files, so the recursive scan intentionally includes them (Grok's fold-in exclusion
    /// would double-count here).
    static func parseOmpFile(_ url: URL, fmt: DateFormatter) -> [Entry]? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let file = url.lastPathComponent
        var out: [Entry] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            // user/toolResult/custom lines carry no usage → filter by string before JSON parsing.
            guard line.contains("\"usage\"") else { continue }
            autoreleasepool {   // drain JSONSerialization's autoreleased objects per line
                if let e = parseOmpLine(String(line), file: file, fmt: fmt) { out.append(e) }
            }
        }
        return dedupKeepMax(out)
    }

    /// Whether this file counts: anything under `bridge/` is a conversion copy that
    /// pi-session-manager made from another session source (Claude, Codex, even omp itself),
    /// so the original usage is already aggregated by that provider or root session file.
    /// Counting it too would double the same tokens (observed: bridge/2026-08-19T03-19-25.604_00000000.jsonl
    /// mirrors the same-named file under -Projects/). Path-component test, so evaluating it
    /// ahead of the blob cache never bakes in a stale verdict.
    static func isOmpUsageFile(_ url: URL) -> Bool {
        !url.pathComponents.contains("bridge")
    }

    static func ompEntries(modifiedSince: Date, roots: [URL] = ompSessionRoots) -> [Entry] {
        let fmt = localDayFormatter()
        var all: [Entry] = []
        for root in normalizedRoots(roots) {
            for file in jsonlFiles(in: root, modifiedSince: modifiedSince) where isOmpUsageFile(file) {
                all.append(contentsOf: parseOmpFile(file, fmt: fmt) ?? [])
            }
        }
        return dedupKeepMax(all)
    }

    private static func parseOmpLine(_ line: String, file: String, fmt: DateFormatter) -> Entry? {
        guard let data = line.data(using: .utf8),
              let envelope = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = envelope["type"] as? String else { return nil }
        let usage: [String: Any]
        let date: Date?
        var model = "omp"
        switch type {
        case "message":
            guard let message = envelope["message"] as? [String: Any],
                  (message["role"] as? String) == "assistant",
                  message["stopReason"] as? String != "aborted",
                  message["stopReason"] as? String != "error",
                  let messageUsage = message["usage"] as? [String: Any] else { return nil }
            usage = messageUsage
            model = (message["model"] as? String) ?? "omp"
            date = piMessageDate(message, envelope: envelope)
        case "compaction", "branch_summary":
            usage = envelope["usage"] as? [String: Any] ?? [:]
            date = piEnvelopeDate(envelope)
        default:
            return nil
        }
        guard let date, !usage.isEmpty else { return nil }
        // Message ids are 8-hex, unique only within a session → scope by file name.
        let id = "omp|" + file + "|" + ((envelope["id"] as? String) ?? UUID().uuidString)
        // OMP records its own model-price estimate. Preserve an explicit zero as well as positives.
        let cost = (usage["cost"] as? [String: Any]).flatMap { doubleOrNil($0["total"]) }
            .flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }

        let names = ["input", "output", "cacheWrite", "cacheRead"]
        let hasGranularUsage = names.contains { intOrNil(usage[$0]) != nil }
        if hasGranularUsage {
            return Entry(
                id: id, date: date, localDay: fmt.string(from: date), model: model,
                input: intOrNil(usage["input"]) ?? 0,
                output: intOrNil(usage["output"]) ?? 0,
                cacheWrite: intOrNil(usage["cacheWrite"]) ?? 0,
                cacheRead: intOrNil(usage["cacheRead"]) ?? 0,
                explicitCost: cost, costIsEstimate: true)
        }
        // Malformed total-only usage has no recoverable bucket split; preserve its aggregate total.
        guard let total = intOrNil(usage["totalTokens"]) else { return nil }
        return Entry(id: id, date: date, localDay: fmt.string(from: date), model: model,
                     input: total, output: 0, cacheWrite: 0, cacheRead: 0, explicitCost: cost,
                     costIsEstimate: true, costUnavailable: true)
    }

    // MARK: omo (senpi)

    /// Install default from the omo binary: `~/.omo/agent/sessions`.
    static let defaultOmoSessionsPath = ".omo/agent/sessions"
    /// Documented senpi default (`docs/sessions.md`, `docs/session-format.md`).
    static let defaultSenpiSessionsPath = ".senpi/agent/sessions"

    static var omoSessionRoots: [URL] {
        computeOmoSessionRoots()
    }

    /// Both on-disk defaults, plus `$OMO_CODING_AGENT_DIR/sessions` and
    /// `$SENPI_CODING_AGENT_DIR/sessions`. The binary resolves
    /// `OMO_CODING_AGENT_DIR ?? SENPI_CODING_AGENT_DIR ?? PI_CODING_AGENT_DIR ?? ~/.omo/agent`.
    /// `PI_CODING_AGENT_DIR` is not added here: `piSessionRoots` already scans it, so counting
    /// it again would double Pi sessions when omo falls back to that directory.
    static func computeOmoSessionRoots(
        omoAgentDirValue: String? = UsageEnvironment.value("OMO_CODING_AGENT_DIR"),
        senpiAgentDirValue: String? = UsageEnvironment.value("SENPI_CODING_AGENT_DIR"),
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> [URL] {
        var roots = [
            home.appendingPathComponent(defaultOmoSessionsPath),
            home.appendingPathComponent(defaultSenpiSessionsPath),
        ]
        for value in [omoAgentDirValue, senpiAgentDirValue] {
            guard let value,
                  !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            roots.append(URL(fileURLWithPath: NSString(string: value).expandingTildeInPath)
                .appendingPathComponent("sessions"))
        }
        return normalizedRoots(roots)
    }

    /// Parses an omo/senpi CLI session file. nil = unreadable (not cached, retried next refresh).
    ///
    /// Format evidence is senpi `docs/session-format.md`: assistant `message.usage`, optional
    /// `toolResult.usage` for nested LLM work, and compaction/branch_summary `usage` included in
    /// session totals. `output` already includes `reasoning`. `usage.cost` is a price breakdown,
    /// not a subscription invoice, so a recorded amount stays an estimate. Aborted and error
    /// assistant lines are skipped, matching Pi. Entry ids are unique only inside one file.
    static func parseOmoFile(_ url: URL, fmt: DateFormatter) -> [Entry]? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let file = omoEntryFileKey(url)
        var out: [Entry] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            guard line.contains("\"usage\"") else { continue }
            autoreleasepool {
                if let e = parseOmoLine(String(line), file: file, fmt: fmt) { out.append(e) }
            }
        }
        return dedupKeepMax(out)
    }

    static func omoEntries(modifiedSince: Date, roots: [URL] = omoSessionRoots) -> [Entry] {
        let fmt = localDayFormatter()
        var all: [Entry] = []
        for root in normalizedRoots(roots) {
            for file in jsonlFiles(in: root, modifiedSince: modifiedSince) {
                all.append(contentsOf: parseOmoFile(file, fmt: fmt) ?? [])
            }
        }
        return dedupKeepMax(all)
    }

    /// Last two path components, so two `__advisor.jsonl` files under different sessions do not collide.
    private static func omoEntryFileKey(_ url: URL) -> String {
        let parent = url.deletingLastPathComponent().lastPathComponent
        guard !parent.isEmpty, parent != "/" else { return url.lastPathComponent }
        return parent + "/" + url.lastPathComponent
    }

    private static func parseOmoLine(_ line: String, file: String, fmt: DateFormatter) -> Entry? {
        guard let data = line.data(using: .utf8),
              let envelope = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = envelope["type"] as? String else { return nil }
        let usage: [String: Any]
        let date: Date?
        var model = "omo"
        switch type {
        case "message":
            guard let message = envelope["message"] as? [String: Any] else { return nil }
            let role = message["role"] as? String
            if role == "assistant" {
                guard message["stopReason"] as? String != "aborted",
                      message["stopReason"] as? String != "error",
                      let messageUsage = message["usage"] as? [String: Any] else { return nil }
                usage = messageUsage
                model = (message["model"] as? String) ?? "omo"
            } else if role == "toolResult", let messageUsage = message["usage"] as? [String: Any] {
                usage = messageUsage
                model = (message["model"] as? String) ?? "omo"
            } else {
                return nil
            }
            date = piMessageDate(message, envelope: envelope)
        case "compaction", "branch_summary":
            usage = envelope["usage"] as? [String: Any] ?? [:]
            date = piEnvelopeDate(envelope)
        default:
            return nil
        }
        guard let date, !usage.isEmpty else { return nil }
        let id = "omo|" + file + "|" + ((envelope["id"] as? String) ?? UUID().uuidString)
        let cost = (usage["cost"] as? [String: Any]).flatMap { doubleOrNil($0["total"]) }
            .flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
        return omoEntry(id: id, date: date, usage: usage, model: model, cost: cost, fmt: fmt)
    }

    private static func omoEntry(
        id: String, date: Date, usage: [String: Any], model: String, cost: Double?, fmt: DateFormatter
    ) -> Entry? {
        let names = ["input", "output", "cacheWrite", "cacheRead", "cacheWrite1h"]
        let hasGranularUsage = names.contains { intOrNil(usage[$0]) != nil }
        if hasGranularUsage {
            // `cacheWrite1h` is a separate bucket in the session format, not part of `cacheWrite`.
            // `reasoning` is already inside `output` and must not be added again.
            let cacheWrite = (intOrNil(usage["cacheWrite"]) ?? 0) + (intOrNil(usage["cacheWrite1h"]) ?? 0)
            return Entry(
                id: id, date: date, localDay: fmt.string(from: date), model: model,
                input: intOrNil(usage["input"]) ?? 0,
                output: intOrNil(usage["output"]) ?? 0,
                cacheWrite: cacheWrite,
                cacheRead: intOrNil(usage["cacheRead"]) ?? 0,
                explicitCost: cost, costIsEstimate: true)
        }
        guard let total = intOrNil(usage["totalTokens"]) else { return nil }
        return Entry(id: id, date: date, localDay: fmt.string(from: date), model: model,
                     input: total, output: 0, cacheWrite: 0, cacheRead: 0, explicitCost: cost,
                     costIsEstimate: true, costUnavailable: true)
    }

    // MARK: Kimi Code

    /// Standalone CLI data root (`$KIMI_CODE_HOME`, default `~/.kimi-code`), Kimi Code docs,
    /// `docs/en/configuration/data-locations.md`.
    static let defaultKimiCodeHomePath = ".kimi-code"
    /// The Kimi desktop app embeds the same runtime with its own data root.
    static let kimiDesktopHomePath =
        "Library/Application Support/kimi-desktop/daimon-share/daimon/runtime/kimi-code/home"

    static var kimiSessionRoots: [URL] {
        computeKimiSessionRoots()
    }

    /// `<home>/sessions` of the CLI root, the desktop runtime root, and `$KIMI_CODE_HOME`.
    static func computeKimiSessionRoots(
        homeValue: String? = UsageEnvironment.value("KIMI_CODE_HOME"),
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> [URL] {
        var roots = [
            home.appendingPathComponent(defaultKimiCodeHomePath).appendingPathComponent("sessions"),
            home.appendingPathComponent(kimiDesktopHomePath).appendingPathComponent("sessions"),
        ]
        if let homeValue, !homeValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            roots.append(URL(fileURLWithPath: NSString(string: homeValue).expandingTildeInPath)
                .appendingPathComponent("sessions"))
        }
        return normalizedRoots(roots)
    }

    /// Usage lives only in `sessions/<workDirKey>/<sessionId>/agents/<agent>/wire.jsonl`. Every agent
    /// (main and each subagent) records its own LLM requests, so all wire files count.
    static func isKimiUsageFile(_ url: URL) -> Bool {
        url.lastPathComponent == "wire.jsonl"
    }

    /// Parses a Kimi Code `wire.jsonl`. nil = unreadable (not cached, retried next refresh), same
    /// contract as `parsePiFile`.
    ///
    /// Only `type:"usage.record"` lines carry usage. Upstream (`MoonshotAI/kimi-code`,
    /// `agent-core-v2/src/session/usage/usageAgentModel.ts`) writes one record per LLM request with
    /// that request's `TokenUsage`; `usageScope` is `"turn"` inside a turn and `"session"` for requests
    /// outside one (e.g. compaction). Both are per-request deltas, upstream's own `byModel` total
    /// sums them, so both count. Unknown future scopes are skipped rather than guessed.
    static func parseKimiWireFile(_ url: URL, fmt: DateFormatter) -> [Entry]? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        var out: [Entry] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            // Most lines are messages and request traces → filter by string before JSON parsing.
            guard line.contains("\"usage.record\"") else { continue }
            autoreleasepool {
                if let e = parseKimiLine(String(line), fmt: fmt) { out.append(e) }
            }
        }
        return out
    }

    static func kimiEntries(modifiedSince: Date, roots: [URL] = kimiSessionRoots) -> [Entry] {
        let fmt = localDayFormatter()
        var all: [Entry] = []
        for root in normalizedRoots(roots) {
            for file in jsonlFiles(in: root, modifiedSince: modifiedSince) where isKimiUsageFile(file) {
                all.append(contentsOf: parseKimiWireFile(file, fmt: fmt) ?? [])
            }
        }
        return dedupKeepMax(all)
    }

    private static func parseKimiLine(_ line: String, fmt: DateFormatter) -> Entry? {
        guard let data = line.data(using: .utf8),
              let record = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (record["type"] as? String) == "usage.record",
              let usage = record["usage"] as? [String: Any],
              let millis = doubleOrNil(record["time"]), millis.isFinite, millis > 0 else { return nil }
        let scope = record["usageScope"] as? String
        guard scope == nil || scope == "turn" || scope == "session" else { return nil }
        let input = intOrNil(usage["inputOther"]) ?? 0
        let output = intOrNil(usage["output"]) ?? 0
        let cacheRead = intOrNil(usage["inputCacheRead"]) ?? 0
        let cacheWrite = intOrNil(usage["inputCacheCreation"]) ?? 0
        let model = (record["model"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "kimi-code"
        let date = Date(timeIntervalSince1970: millis / 1000)
        // Records carry no id. `/fork` makes an independent copy of a session, so a path-based id
        // would count the copied history twice; the record's own content identifies it instead.
        let id = "kimi|\(Int64(millis))|\(model)|\(scope ?? "-")|\(input)|\(output)|\(cacheRead)|\(cacheWrite)"
        return Entry(id: id, date: date, localDay: fmt.string(from: date), model: model,
                     input: input, output: output, cacheWrite: cacheWrite, cacheRead: cacheRead)
    }

    private static func codexModel(_ line: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              let payload = obj["payload"] as? [String: Any] else { return nil }
        if let m = payload["model"] as? String { return m }
        if let tc = payload["turn_context"] as? [String: Any], let m = tc["model"] as? String { return m }
        return nil
    }

    // MARK: Aggregation

    /// Total of one local date -> DailyUsage. nil if there is no data for that date.
    /// Only providers that enable `includeModels` fill the per-model breakdown: when off, `models` is nil, so the
    /// per-model rows of the popover do not appear for that provider (currently Pi, omp and omo opt in).
    static func daily(entries: [Entry], localDay: String, includeModels: Bool = false) -> DailyUsage? {
        var b = Bucket()
        var models: [String: Int]? = includeModels ? [:] : nil
        for e in entries where e.localDay == localDay {
            b.add(e)
            if includeModels { models?[e.model, default: 0] += e.total }
        }
        guard b.total > 0 else { return nil }
        return DailyUsage(date: localDay, inputTokens: b.input, outputTokens: b.output,
                          cacheCreationTokens: b.cacheWrite, cacheReadTokens: b.cacheRead,
                          totalTokens: b.total, totalCost: b.cost, models: models, costCoverage: b.costCoverage)
    }

    /// Total over the inclusive local date range [start, end] -> PeriodUsage.
    static func period(entries: [Entry], periodKey: String, fromDay: String, toDay: String) -> PeriodUsage {
        var b = Bucket()
        for e in entries where e.localDay >= fromDay && e.localDay <= toDay { b.add(e) }
        return PeriodUsage(period: periodKey, totalTokens: b.total, totalCost: b.cost, costCoverage: b.costCoverage)
    }

    /// Day-by-day totals for the **current month**, month start through `now`, in date order.
    ///
    /// This is a group-by over entries the enrichment scan has already loaded, the same set
    /// `period()` folds into a single scalar. No extra read, no new parsing, no `Entry` field.
    ///
    /// Two things are deliberate here.
    ///
    /// 1. **Cross-month sessions are truncated.** The scan window is an mtime filter, so a
    ///    session that started last month and continued into this one is read in full and drags
    ///    last month's entries along with it. Grouping the entries by `localDay` and emitting
    ///    whatever comes out would paint a partially-filled, jagged previous month: a picture
    ///    that is not true, because the *other* files from last month were never scanned. So the
    ///    date axis is built **from the month range** and totals are folded onto it: an entry
    ///    outside the range has no slot to land in. The `localDay` window matches `period()`'s
    ///    exactly, which makes `sum(monthDailySeries) == monthTotal.totalTokens` an invariant
    ///    (`testEnrichmentSeriesAndMonthTotalStayInAgreement` holds the two together).
    /// 2. **Days with no usage are explicit zeros, not omissions.** Bar position *is* the date in
    ///    the popover; dropping empty days would slide every later bar onto the wrong day.
    ///
    /// Scope is baked in rather than parameterised: a caller cannot widen this to a rolling
    /// window or last month, which is where this area has had month-boundary regressions before
    /// (see `enrichmentScanStart`).
    /// - Parameter timeZone: a test injection hole. The default is the same local time zone that built `Entry.localDay`
    ///   (a different value makes the axis date strings disagree with the entries' `localDay`, so production uses only the default).
    ///   Testing only in a time zone without DST (e.g. Asia/Seoul) lets a one-day-forward defect pass, hence this hole.
    static func monthDailySeries(entries: [Entry], now: Date,
                                 timeZone: TimeZone = .current) -> [DailyUsage]
    {
        let calendar = gregorianCalendar(timeZone: timeZone)
        let fmt = localDayFormatter(timeZone: timeZone)

        var days: [String] = []
        var cursor = calendar.startOfDay(for: startOfMonth(now, calendar: calendar))
        let lastDay = calendar.startOfDay(for: now)
        while cursor <= lastDay {
            days.append(fmt.string(from: cursor))
            // `date(byAdding:)` rather than +86400: a DST day is 23 or 25 hours long and a fixed
            // stride would drift the axis off the calendar for the rest of the month
            // (`testAxisLengthMatchesTheDayOfMonthInEveryMonthAndAcrossDSTTimeZones`).
            // The `else` is an API-forced unwrap with no reachable trigger on a Gregorian date,
            // like the `?? date` in `startOfMonth`/`startOfWeek`, not a guard worth a test.
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }

        // `days` is never empty here: `startOfMonth(now) <= now`, so the loop above runs at least once. That is why there
        // is no empty guard (an unreachable branch is left as ^0 in coverage and gives the reader the wrong signal that it
        // "can be empty"). The `Set` and `map` below are safe on an empty array too.
        let inMonth = Set(days)
        var buckets: [String: Bucket] = [:]
        var byModel: [String: [String: Bucket]] = [:]
        for e in entries where inMonth.contains(e.localDay) {
            buckets[e.localDay, default: Bucket()].add(e)
            byModel[e.localDay, default: [:]][e.model, default: Bucket()].add(e)
        }

        return days.map { day in
            let b = buckets[day] ?? Bucket()
            let models = byModel[day]?.compactMapValues { m -> ModelUsage? in
                guard m.total > 0 else { return nil }
                let priced = m.costCoverage.hasKnown && !m.costCoverage.unknown
                return ModelUsage(input: m.input, output: m.output, cacheWrite: m.cacheWrite, cacheRead: m.cacheRead,
                                  cost: priced ? m.cost : nil)
            }
            return DailyUsage(date: day, inputTokens: b.input, outputTokens: b.output,
                              cacheCreationTokens: b.cacheWrite, cacheReadTokens: b.cacheRead,
                              totalTokens: b.total, totalCost: b.cost, costCoverage: b.costCoverage,
                              modelUsage: models ?? [:])
        }
    }

    /// Every day these entries speak of. Only for a scan of all the logs: after a partial one, the oldest days would be too low.
    static func everyDay(entries: [Entry]) -> [DailyUsage] {
        var buckets: [String: Bucket] = [:], models: [String: [String: Int]] = [:]
        for e in entries where e.total > 0 {
            buckets[e.localDay, default: Bucket()].add(e)
            models[e.localDay, default: [:]][e.model, default: 0] += e.total
        }
        return buckets.sorted { $0.key < $1.key }.map { day, b in
            DailyUsage(date: day, inputTokens: b.input, outputTokens: b.output, cacheCreationTokens: b.cacheWrite, cacheReadTokens: b.cacheRead,
                       totalTokens: b.total, totalCost: b.cost, models: models[day], costCoverage: b.costCoverage)
        }
    }

    /// Active block based on the recent 5-hour rolling window (for burn rate estimation).
    static func activeBlock(entries: [Entry], now: Date) -> BlockUsage? {
        let windowStart = now.addingTimeInterval(-blockWindow)
        // Claude Code can write `<synthetic>` assistant records whose usage fields are all zero
        // even when no Claude request ran (for example, a local wrapper/session bootstrap). Those
        // records are parser-valid metadata, not usage: exclude them from both existence and the
        // block start time so they cannot create or stretch a carrier snapshot/tab.
        let recent = entries.filter { $0.date >= windowStart && $0.total > 0 }.sorted { $0.date < $1.date }
        guard let first = recent.first else { return nil }
        var b = Bucket()
        for e in recent { b.add(e) }
        let minutes = max(1, now.timeIntervalSince(first.date) / 60)
        let tpm = Double(b.total) / minutes
        let iso = ISO8601DateFormatter()
        return BlockUsage(
            id: "block-\(Int(first.date.timeIntervalSince1970))",
            startTime: iso.string(from: first.date),
            endTime: iso.string(from: first.date.addingTimeInterval(blockWindow)),
            isActive: true, totalTokens: b.total, costUSD: b.cost, tokensPerMinute: tpm, costCoverage: b.costCoverage)
    }

    // MARK: Utilities

    /// Gregorian whatever the system calendar (Persian, Hebrew, Islamic), in the local time zone: months match the
    /// "yyyy-MM" of `monthKey` and the day keys, which are Gregorian. With the system calendar, a Persian month started
    /// on the 22nd or 23rd and the month's totals mixed two months. The week still starts on the user's first weekday.
    static func gregorianCalendar(timeZone: TimeZone = .current) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.firstWeekday = Calendar.current.firstWeekday
        return calendar
    }

    /// `calendar` is a hole for tests to inject a time zone: the default is the Gregorian calendar in the local time zone.
    static func startOfMonth(_ date: Date, calendar: Calendar = gregorianCalendar()) -> Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
    }

    static func startOfWeek(_ date: Date) -> Date {
        gregorianCalendar().dateInterval(of: .weekOfYear, for: date)?.start ?? date
    }

    /// Enrichment (active block, this week, this month) is derived from a single scan, so the mtime lower bound must be
    /// **the earliest start** of those three windows. For the premise of append-only logs, "a file modified before the range
    /// start has no entries in range", to hold, the scan lower bound must be <= the start of every displayed window.
    ///
    /// Pitfall: using only monthStart as the lower bound, at the **start of the month** the week start (weekStart) falls in
    /// the previous month (11 of 12 months in 2026) and just after midnight the 5h block falls into yesterday, so session
    /// files modified last month drop out of the scan and the weekly total and burn rate are undercounted for days. min absorbs that boundary.
    /// (Some provider paths already had a `now-7 days` lower bound while others did not and drifted apart, so all
    /// providers now share this single source.)
    static func enrichmentScanStart(now: Date) -> Date {
        min(startOfMonth(now), startOfWeek(now), now.addingTimeInterval(-blockWindow),
            now.addingTimeInterval(-LocalUsageReader.recentUseWindow))
    }

    static func monthKey(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM"; f.timeZone = .current; f.locale = Locale(identifier: "en_US_POSIX")
        return f.string(from: date)
    }

    static func todayKey() -> String { localDayKey(Date()) }

    private static let sharedDayLock = NSLock()
    // DateFormatter is not Sendable; access is serialized by `sharedDayLock`.
    nonisolated(unsafe) private static var sharedDayFormatter: DateFormatter?

    /// The local day of one date, from a formatter made once per time zone: the readers that build an entry at a time
    /// made one for each of thousands of entries every 30 seconds.
    static func localDayKey(_ date: Date) -> String {
        sharedDayLock.lock()
        defer { sharedDayLock.unlock() }
        let zone = TimeZone.current
        if let formatter = sharedDayFormatter, formatter.timeZone == zone { return formatter.string(from: date) }
        let formatter = localDayFormatter(timeZone: zone)
        sharedDayFormatter = formatter
        return formatter.string(from: date)
    }

    static func localDayFormatter(timeZone: TimeZone = .current) -> DateFormatter {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }

    /// Parsing cap: 100 thousand times real usage (billions), so it does not cut normal usage.
    /// Why not `Int.max`: clamping itself works, but at points that **add right after parsing**, such as `output + thoughts`,
    /// an overflow trap happens again. The cap must keep several additions of this value within Int64.
    static let maxParsedTokenValue = 1_000_000_000_000_000

    /// Converts a number to a safe Int. 0 if the value is missing or not a number.
    ///
    /// It used to call `Int(d)` directly and **trapped (crashed)** on values like `1e30`. Usage logs come from outside the
    /// app (hand edits, transfer corruption, upstream bugs) and the file stays on disk, so once it gets in, the app dies on
    /// every refresh and every restart, unusable until the user deletes the file by hand.
    /// Clamping is a safer degradation than a crash. It uses the same rule as `intOrNil`, folding absence into 0.
    private static func intValue(_ v: Any?) -> Int { intOrNil(v) ?? 0 }

    /// Gives a value only when a number is really present. JSON `null` (=`NSNull`), a string, or a missing key are all nil:
    /// judging presence by `usage["x"] != nil` would let null pass as "has a value" and flatten into 0.
    private static func doubleOrNil(_ v: Any?) -> Double? {
        guard let n = v as? NSNumber, !(v is NSNull) else { return nil }
        let d = n.doubleValue
        return d.isFinite ? d : nil
    }

    private static func intOrNil(_ v: Any?) -> Int? {
        guard let d = doubleOrNil(v) else { return nil }
        guard d > 0 else { return 0 }                            // no negative tokens
        // Guard against abnormally large values trapping. See the comment on the definition of maxParsedTokenValue for why the cap is what it is.
        return d >= Double(maxParsedTokenValue) ? maxParsedTokenValue : Int(d)
    }

    private static func boolValue(_ v: Any?) -> Bool {
        if let b = v as? Bool { return b }
        if let n = v as? NSNumber { return n.boolValue }
        return false
    }

    private static func nonEmpty(_ v: String?) -> String? {
        guard let t = v?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
        return t
    }
}
