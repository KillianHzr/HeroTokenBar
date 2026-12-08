import Foundation

/// Per-file incremental cache: a file is not re-parsed when `(path, mtime, size)` is unchanged. Persisted to disk.
///
/// If the user codes every day, nearly every session file counts as "modified this month" (hundreds of MB), so an mtime filter alone
/// cannot avoid a full parse on each refresh. Caching lets only changed files be re-read (steady state ~0.1s), and persisting
/// the cache to disk limits the **cold start (full parse, tens of seconds) to once** (battery).
actor LocalUsageCache {
    static let shared = LocalUsageCache()

    private struct Blob: Codable {
        let mtime: Date
        let size: Int
        let entries: [LocalUsageReader.Entry]
        /// Bytes already parsed, for append-only logs. Nil on blobs from older cache files.
        let offset: Int?
        /// Latest cumulative Claude ledger. Entries stay raw so a later total can be reapplied.
        let claudeCostState: LocalUsageReader.ClaudeCostState?

        init(mtime: Date, size: Int, entries: [LocalUsageReader.Entry], offset: Int? = nil,
             claudeCostState: LocalUsageReader.ClaudeCostState? = nil) {
            self.mtime = mtime; self.size = size; self.entries = entries; self.offset = offset
            self.claudeCostState = claudeCostState
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            mtime = try c.decode(Date.self, forKey: .mtime)
            size = try c.decode(Int.self, forKey: .size)
            entries = try c.decode([LocalUsageReader.Entry].self, forKey: .entries)
            offset = try c.decodeIfPresent(Int.self, forKey: .offset)
            claudeCostState = try c.decodeIfPresent(LocalUsageReader.ClaudeCostState.self, forKey: .claudeCostState)
        }

        var attributedEntries: [LocalUsageReader.Entry] {
            guard let claudeCostState else { return entries }
            return LocalUsageReader.applyReportedCost(entries, claudeCostState)
        }
    }
    private struct CodexBlob: Codable {
        let mtime: Date
        let size: Int
        let rollout: LocalUsageReader.CodexParsedRollout
    }

    /// Lightweight entry holding only the session id of a rollout file: an index to pick parent candidates without a blob.
    /// `sessionID == nil` (= this file has no session id) is stored too. Without that negative result,
    /// a single fork whose parent is gone would reopen every rollout on each refresh.
    private struct CodexSessionProbe: Codable {
        let mtime: Date
        let size: Int
        let sessionID: String?
    }

    private struct Snapshot: Codable {
        var claude: [String: Blob]
        var codex: [String: CodexBlob]
        var codexSessionIDs: [String: CodexSessionProbe]
        var gemini: [String: Blob]
        var grok: [String: Blob]
        var pi: [String: Blob]
        var omp: [String: Blob]
        var omo: [String: Blob]
        var kimi: [String: Blob]
        var claudeParserVersion: Int
        var codexParserVersion: Int
        var codexSessionIndexVersion: Int
        var grokParserVersion: Int
        var piParserVersion: Int
        var ompParserVersion: Int
        var omoParserVersion: Int
        var kimiParserVersion: Int

        init(claude: [String: Blob], codex: [String: CodexBlob],
             codexSessionIDs: [String: CodexSessionProbe], gemini: [String: Blob],
             grok: [String: Blob], pi: [String: Blob], omp: [String: Blob], omo: [String: Blob],
             kimi: [String: Blob],
             claudeParserVersion: Int,
             codexParserVersion: Int,
             codexSessionIndexVersion: Int, grokParserVersion: Int, piParserVersion: Int,
             ompParserVersion: Int, omoParserVersion: Int, kimiParserVersion: Int) {
            self.claude = claude
            self.codex = codex
            self.codexSessionIDs = codexSessionIDs
            self.gemini = gemini
            self.grok = grok
            self.pi = pi
            self.omp = omp
            self.omo = omo
            self.kimi = kimi
            self.claudeParserVersion = claudeParserVersion
            self.codexParserVersion = codexParserVersion
            self.codexSessionIndexVersion = codexSessionIndexVersion
            self.grokParserVersion = grokParserVersion
            self.piParserVersion = piParserVersion
            self.ompParserVersion = ompParserVersion
            self.omoParserVersion = omoParserVersion
            self.kimiParserVersion = kimiParserVersion
        }

        // Backward compat: older snapshots without the gemini/grok/omp/codexSessionIDs keys still load (no cold-start recurrence).
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            claude = try c.decodeIfPresent([String: Blob].self, forKey: .claude) ?? [:]
            // Parser v3 and below stored the final Entry array in the Codex blob, which is incompatible with the new
            // parsed-rollout shape, so only that field is cleared and the other providers' caches are kept.
            codex = (try? c.decode([String: CodexBlob].self, forKey: .codex)) ?? [:]
            codexSessionIDs = (try? c.decode([String: CodexSessionProbe].self, forKey: .codexSessionIDs)) ?? [:]
            gemini = try c.decodeIfPresent([String: Blob].self, forKey: .gemini) ?? [:]
            grok = try c.decodeIfPresent([String: Blob].self, forKey: .grok) ?? [:]
            pi = try c.decodeIfPresent([String: Blob].self, forKey: .pi) ?? [:]
            omp = try c.decodeIfPresent([String: Blob].self, forKey: .omp) ?? [:]
            omo = try c.decodeIfPresent([String: Blob].self, forKey: .omo) ?? [:]
            kimi = try c.decodeIfPresent([String: Blob].self, forKey: .kimi) ?? [:]
            claudeParserVersion = try c.decodeIfPresent(Int.self, forKey: .claudeParserVersion) ?? 0
            codexParserVersion = try c.decodeIfPresent(Int.self, forKey: .codexParserVersion) ?? 0
            codexSessionIndexVersion = try c.decodeIfPresent(Int.self, forKey: .codexSessionIndexVersion) ?? 0
            grokParserVersion = try c.decodeIfPresent(Int.self, forKey: .grokParserVersion) ?? 0
            piParserVersion = try c.decodeIfPresent(Int.self, forKey: .piParserVersion) ?? 0
            ompParserVersion = try c.decodeIfPresent(Int.self, forKey: .ompParserVersion) ?? 0
            omoParserVersion = try c.decodeIfPresent(Int.self, forKey: .omoParserVersion) ?? 0
            kimiParserVersion = try c.decodeIfPresent(Int.self, forKey: .kimiParserVersion) ?? 0
        }
    }

    /// Claude entry→cost mapping. Bump when the assistant-line buckets or the `cost-state`
    /// attribution change, so blobs parsed by the previous rule are not trusted.
    /// v1: adopt the source-reported `cost-state` ledger over price-table estimates.
    private static let claudeParserVersion = 1
    /// Re-parses only the Codex blobs when fork replay or same-state rewrite handling changes.
    /// v6: retain total-only pricing uncertainty; v5 added total-only token accounting.
    private static let codexParserVersion = 6
    /// Bump only when the **session id extraction rules** change (how `session_meta` id/session_id is resolved, the probe stop condition).
    /// Kept separate from `codexParserVersion`, which bumps on resolver changes: tying them together would discard the
    /// whole index whenever replay logic is fixed, and the next orphan lookup would bring back a full probe.
    /// v2: drops v1 entries that stored a read failure as "no session id" (indistinguishable, so untrustworthy).
    private static let codexSessionIndexVersion = 2
    /// Re-parses only the Grok blobs when the Grok token mapping changes (cached-token split, cost trust conditions).
    private static let grokParserVersion = 2
    /// Pi usage mapping/dedup semantics. Bump when the direct usage paths or bucket mapping changes.
    private static let piParserVersion = 3
    /// Omp usage mapping/dedup semantics. Bump when the direct usage paths, bridge exclusion, or bucket mapping changes.
    private static let ompParserVersion = 2
    /// Omo/senpi session mapping. Bump when assistant/toolResult/compaction bucket rules change.
    private static let omoParserVersion = 1
    /// Kimi Code `usage.record` mapping/scope rules. Bump when the bucket mapping or scope filter changes.
    private static let kimiParserVersion = 1

    private var claudeCache: [String: Blob] = [:]
    private var codexCache: [String: CodexBlob] = [:]
    private var codexSessionIDs: [String: CodexSessionProbe] = [:]
    private var geminiCache: [String: Blob] = [:]
    private var grokCache: [String: Blob] = [:]
    private var piCache: [String: Blob] = [:]
    private var ompCache: [String: Blob] = [:]
    private var omoCache: [String: Blob] = [:]
    private var kimiCache: [String: Blob] = [:]
    private var loaded = false
    private var dirty = false
    private var lastSave: Date?

    // Test seam: defaults are the real environment (real log roots, Application Support, real time).
    private let claudeRoot: URL?
    private let codexRoot: URL?
    private let codexRoots: [URL]?
    private let geminiRoot: URL?
    private let grokRoot: URL?
    private let geminiRoots: [URL]?
    private let grokRoots: [URL]?
    private let piRoots: [URL]?
    private let ompRoots: [URL]?
    private let omoRoots: [URL]?
    private let kimiRoots: [URL]?
    private let fileURL: URL
    /// Whether this cache reads and writes `fileURL` (`AppEnv.persistsToUserLocation`). Not private so
    /// tests can check the gate without doing any IO.
    nonisolated let persistsToDisk: Bool
    private let now: @Sendable () -> Date
    /// Uses a throwing probe: a read failure (throw) and "no metadata" (`nil`) differ in whether they are kept in the index.
    private let codexProbe: @Sendable (URL) throws -> String?

    /// Multi-root seam. Mutually exclusive with the single `claudeRoot`; it exists so tests actually walk the production
    /// multi-root branch (given a single root only, the loop short-circuits to one pass and that branch is not covered).
    private let claudeRoots: [URL]?

    init(claudeRoot: URL? = nil, claudeRoots: [URL]? = nil,
         codexRoot: URL? = nil, codexRoots: [URL]? = nil,
         geminiRoot: URL? = nil, grokRoot: URL? = nil,
         geminiRoots: [URL]? = nil, grokRoots: [URL]? = nil,
         piRoots: [URL]? = nil, ompRoots: [URL]? = nil, omoRoots: [URL]? = nil,
         kimiRoots: [URL]? = nil,
         fileURL: URL? = nil, now: @escaping @Sendable () -> Date = Date.init,
         codexProbe: @escaping @Sendable (URL) throws -> String? = {
             try LocalUsageReader.probeCodexRolloutSessionID(at: $0)
         }) {
        // No caller passes both (production passes neither, tests pass one). A precondition is avoided because it stays alive
        // in release builds, where a misuse that would only make a test look at the wrong root would instead kill the app.
        // claudeRoots takes priority.
        self.claudeRoots = claudeRoots
        self.claudeRoot = claudeRoot
        self.codexRoot = codexRoot
        self.codexRoots = codexRoots
        self.geminiRoot = geminiRoot
        self.geminiRoots = geminiRoots
        self.grokRoot = grokRoot
        self.grokRoots = grokRoots
        self.piRoots = piRoots
        self.ompRoots = ompRoots
        self.omoRoots = omoRoots
        self.kimiRoots = kimiRoots
        self.fileURL = fileURL ?? Self.defaultFileURL
        // `LocalUsageProvider` uses `.shared`, so without this a single `refresh()` during `swift test`
        // reads and rewrites the user's real usage-cache.json.
        self.persistsToDisk = AppEnv.persistsToUserLocation(injectedFileURL: fileURL)
        self.now = now
        self.codexProbe = codexProbe
    }

    private static let defaultFileURL: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("HeroTokenBar")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("usage-cache.json")
    }()

    // MARK: Roots

    // The folders each reader scans, one source for the reading and for the live watch (`UsageProvider.watchedRoots`).

    func claudeScanRoots() -> [URL] { claudeRoots ?? claudeRoot.map { [$0] } ?? LocalUsageReader.claudeProjectRoots }

    func codexScanRoots() -> [URL] {
        codexRoots ?? codexRoot.map { [$0] } ?? LocalUsageReader.codexSessionRoots(
            customRootsValue: CustomScanRoots.storedValue(for: "codex"))
    }

    func geminiScanRoots() -> [URL] {
        geminiRoots ?? geminiRoot.map { [$0] } ?? LocalUsageReader.geminiScanRoots(
            customRootsValue: CustomScanRoots.storedValue(for: "gemini"))
    }

    func grokScanRoots() -> [URL] {
        grokRoots ?? grokRoot.map { [$0] } ?? LocalUsageReader.grokSessionRoots(
            customRootsValue: CustomScanRoots.storedValue(for: "grok"))
    }

    func piScanRoots() -> [URL] {
        piRoots ?? CustomScanRoots.union(defaults: LocalUsageReader.piSessionRoots,
                                         extraRaw: CustomScanRoots.storedValue(for: "pi"))
    }

    func ompScanRoots() -> [URL] {
        ompRoots ?? CustomScanRoots.union(defaults: LocalUsageReader.ompSessionRoots,
                                          extraRaw: CustomScanRoots.storedValue(for: "omp"))
    }

    func kimiScanRoots() -> [URL] {
        kimiRoots ?? CustomScanRoots.union(defaults: LocalUsageReader.kimiSessionRoots,
                                           extraRaw: CustomScanRoots.storedValue(for: "kimi_code"))
    }

    // MARK: Entries

    func claudeEntries(modifiedSince: Date) -> [LocalUsageReader.Entry] {
        ensureLoaded()
        let fmt = LocalUsageReader.localDayFormatter()
        // There are several roots (CLI default location + CLAUDE_CONFIG_DIR + Claude Desktop embedded sessions).
        // Blob cache keys are absolute paths, so the cache is still reused as roots are added, and even if the same turn is
        // copied into several roots, the global dedup counts it once.
        let roots = claudeScanRoots()
        var all: [LocalUsageReader.Entry] = []
        for root in roots {
            // Blobs cached before `Entry.sessionID` existed get it from their path, without a re-parse.
            all += collect(root: root, since: modifiedSince, cache: &claudeCache,
                           incremental: { url, offset in
                LocalUsageReader.parseClaudeFile(url, fromOffset: offset, fmt: fmt)
            }, annotate: { url, entries in
                guard entries.contains(where: { $0.sessionID == nil }) else { return entries }
                let session = LocalUsageReader.claudeSessionID(forTranscript: url)
                return entries.map { entry in
                    var entry = entry
                    if entry.sessionID == nil { entry.sessionID = session }
                    return entry
                }
            }) {
                LocalUsageReader.parseClaudeFile($0, fmt: fmt)
            }
        }
        saveIfNeeded()
        return LocalUsageReader.dedupKeepMax(all)
    }

    func codexEntries(modifiedSince: Date) -> [LocalUsageReader.Entry] {
        ensureLoaded()
        let fmt = LocalUsageReader.localDayFormatter()
        let roots = codexScanRoots()
        let (rollouts, includedPaths) = collectCodexRollouts(
            roots: roots,
            since: modifiedSince,
            fmt: fmt
        )
        let entries = LocalUsageReader.resolveCodexRollouts(rollouts, includedPaths: includedPaths)
        saveIfNeeded()
        return entries
    }

    /// For test observation: checks that entries of deleted rollouts do not pile up in the index forever.
    func codexSessionIndexCount() -> Int {
        ensureLoaded()
        return codexSessionIDs.count
    }

    func geminiEntries(modifiedSince: Date) -> [LocalUsageReader.Entry] {
        ensureLoaded()
        let fmt = LocalUsageReader.localDayFormatter()
        let roots = geminiScanRoots()
        var all: [LocalUsageReader.Entry] = []
        for root in roots {
            all += collect(root: root, since: modifiedSince,
                           cache: &geminiCache, allowJSON: true) {
                LocalUsageReader.parseGeminiFile($0, fmt: fmt)
            }
        }
        saveIfNeeded()
        return LocalUsageReader.dedupKeepMax(all)
    }

    func grokEntries(modifiedSince: Date) -> [LocalUsageReader.Entry] {
        ensureLoaded()
        let fmt = LocalUsageReader.localDayFormatter()
        // Only updates.jsonl, and subagent sessions are excluded (already included in the parent turn). This check
        // must come **before** the parse cache: the blob is invalidated only by updates.jsonl mtime and size, but the subagent
        // decision relies on a neighbor file (summary.json), so filtering inside the parse would freeze a late-written
        // session_kind into the blob and make double counting permanent.
        let roots = grokScanRoots()
        var all: [LocalUsageReader.Entry] = []
        for root in roots {
            all += collect(root: root, since: modifiedSince,
                           cache: &grokCache, include: LocalUsageReader.isGrokUsageFile) {
                LocalUsageReader.parseGrokFile($0, fmt: fmt)
            }
        }
        saveIfNeeded()
        // Even if a fork session copies the parent's updates, the same turn counts only once (global dedup).
        return LocalUsageReader.dedupKeepMax(all)
    }

    func piEntries(modifiedSince: Date) -> [LocalUsageReader.Entry] {
        ensureLoaded()
        let fmt = LocalUsageReader.localDayFormatter()
        let roots = piScanRoots()
        var all: [LocalUsageReader.Entry] = []
        for root in roots {
            all += collect(root: root, since: modifiedSince, cache: &piCache) {
                LocalUsageReader.parsePiFile($0, fmt: fmt)
            }
        }
        saveIfNeeded()
        return LocalUsageReader.dedupKeepMax(all)
    }

    func ompEntries(modifiedSince: Date) -> [LocalUsageReader.Entry] {
        ensureLoaded()
        let fmt = LocalUsageReader.localDayFormatter()
        let roots = ompScanRoots()
        var all: [LocalUsageReader.Entry] = []
        for root in roots {
            all += collect(root: root, since: modifiedSince, cache: &ompCache,
                           include: LocalUsageReader.isOmpUsageFile) {
                LocalUsageReader.parseOmpFile($0, fmt: fmt)
            }
        }
        saveIfNeeded()
        return LocalUsageReader.dedupKeepMax(all)
    }

    func omoEntries(modifiedSince: Date) -> [LocalUsageReader.Entry] {
        ensureLoaded()
        let fmt = LocalUsageReader.localDayFormatter()
        let roots = omoRoots ?? CustomScanRoots.union(
            defaults: LocalUsageReader.omoSessionRoots,
            extraRaw: CustomScanRoots.storedValue(for: "omo"))
        var all: [LocalUsageReader.Entry] = []
        for root in roots {
            all += collect(root: root, since: modifiedSince, cache: &omoCache) {
                LocalUsageReader.parseOmoFile($0, fmt: fmt)
            }
        }
        saveIfNeeded()
        return LocalUsageReader.dedupKeepMax(all)
    }

    func kimiEntries(modifiedSince: Date) -> [LocalUsageReader.Entry] {
        ensureLoaded()
        let fmt = LocalUsageReader.localDayFormatter()
        let roots = kimiScanRoots()
        var all: [LocalUsageReader.Entry] = []
        for root in roots {
            all += collect(root: root, since: modifiedSince, cache: &kimiCache,
                           include: LocalUsageReader.isKimiUsageFile) {
                LocalUsageReader.parseKimiWireFile($0, fmt: fmt)
            }
        }
        saveIfNeeded()
        // A forked session copies its records; the content-based id folds the copy (global dedup).
        return LocalUsageReader.dedupKeepMax(all)
    }

    /// `include` is evaluated **before** the blob cache lookup, so a decision that depends on state outside the file
    /// (a neighbor file etc.) is not frozen into the cache.
    /// `incremental` parses from a byte offset for append-only logs. When the cached blob has an
    /// offset and the file grew, only the new tail is read and merged with the cached entries;
    /// otherwise the file is parsed from the start and the resulting offset recorded.
    /// `annotate` adjusts what is returned for a file, never what is cached.
    private func collect(root: URL, since: Date, cache: inout [String: Blob],
                         allowJSON: Bool = false, include: ((URL) -> Bool)? = nil,
                         incremental: ((URL, Int) -> (entries: [LocalUsageReader.Entry], newOffset: Int,
                                                      costState: LocalUsageReader.ClaudeCostState?)?)? = nil,
                         annotate: ((URL, [LocalUsageReader.Entry]) -> [LocalUsageReader.Entry])? = nil,
                         parse: (URL) -> [LocalUsageReader.Entry]?) -> [LocalUsageReader.Entry] {
        let fm = FileManager.default
        guard let en = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey],
            options: [.skipsHiddenFiles]) else { return [] }
        var result: [LocalUsageReader.Entry] = []
        for case let url as URL in en {
            // Default .jsonl. .json only under a Gemini root (allowJSON): scope-limited so the many
            // .meta.json etc. under a Claude root are not scanned or cached as empty blobs.
            guard url.pathExtension == "jsonl" || (allowJSON && url.pathExtension == "json") else { continue }
            if let include, !include(url) { continue }
            guard let v = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]),
                  let mtime = v.contentModificationDate, mtime >= since else { continue }
            let size = v.fileSize ?? 0
            let key = url.path
            let fileEntries: [LocalUsageReader.Entry]
            if let blob = cache[key], blob.mtime == mtime, blob.size == size {
                fileEntries = blob.attributedEntries            // unchanged: no re-parse
            } else if let incremental {
                let prior = cache[key]
                // Tail-parse only when the file strictly grew; a same-size rewrite or a
                // truncation is re-read from the start.
                let from = prior.flatMap { p in size > p.size ? p.offset : nil } ?? 0
                if let tail = incremental(url, from) {
                    let entries = from > 0
                        ? LocalUsageReader.dedupKeepMax((prior?.entries ?? []) + tail.entries)
                        : tail.entries
                    let costState = tail.costState ?? (from > 0 ? prior?.claudeCostState : nil)
                    let blob = Blob(mtime: mtime, size: size, entries: entries, offset: tail.newOffset,
                                    claudeCostState: costState)
                    cache[key] = blob
                    dirty = true
                    fileEntries = blob.attributedEntries
                } else if let prior {
                    fileEntries = prior.attributedEntries
                } else {
                    continue
                }
            } else if let entries = parse(url) {
                cache[key] = Blob(mtime: mtime, size: size, entries: entries)
                dirty = true
                fileEntries = entries
            } else if let blob = cache[key] {
                // A transient read failure is not frozen into the current signature. Use the previous blob but
                // leave the signature at the old state, so the next refresh reads it again.
                fileEntries = blob.attributedEntries
            } else {
                continue
            }
            result.append(contentsOf: annotate?(url, fileEntries) ?? fileEntries)
        }
        return result
    }

    /// Codex cannot finalize a fork file on its own, so the parsed rollout is cached instead of the final Entry.
    /// A parent outside the lookup range is still needed for the replay decision, so it is found by session id and returned as a dependency.
    private func collectCodexRollouts(
        roots: [URL],
        since: Date,
        fmt: DateFormatter
    ) -> (rollouts: [LocalUsageReader.CodexParsedRollout], includedPaths: Set<String>) {
        let files = LocalUsageReader.codexRolloutFiles(in: roots)

        func rememberSessionID(_ id: String?, of file: LocalUsageReader.CodexRolloutFile) {
            codexSessionIDs[file.path] = CodexSessionProbe(
                mtime: file.mtime,
                size: file.size,
                sessionID: id
            )
            dirty = true
        }

        // Only parsing reuses the cache blob. The expansion rules themselves are shared with the reader (LocalUsageReader).
        func load(_ file: LocalUsageReader.CodexRolloutFile) -> LocalUsageReader.CodexParsedRollout {
            if let blob = codexCache[file.path], blob.mtime == file.mtime, blob.size == file.size {
                if codexSessionIDs[file.path]?.mtime != file.mtime
                    || codexSessionIDs[file.path]?.size != file.size {
                    rememberSessionID(blob.rollout.sessionID, of: file)
                }
                return blob.rollout
            }
            guard let rollout = LocalUsageReader.readCodexRollout(file.url, fmt: fmt) else {
                // A failed read is not cached under the current signature: the previous blob (or nothing) stands in,
                // under its old signature, and the next refresh reads the file again (Antigravity's rule).
                return codexCache[file.path]?.rollout ?? LocalUsageReader.emptyCodexRollout(file.url)
            }
            codexCache[file.path] = CodexBlob(
                mtime: file.mtime,
                size: file.size,
                rollout: rollout
            )
            dirty = true
            // Blobs are pruned after 40 days, so an old parent soon disappears. Keep only the session id in the index
            // so candidates can still be picked later without reopening the file.
            rememberSessionID(rollout.sessionID, of: file)
            return rollout
        }

        /// Session id known without opening the file: a valid blob first, then the index. `known(nil)` is also a valid result.
        func sessionIDKnowledge(
            _ file: LocalUsageReader.CodexRolloutFile
        ) -> LocalUsageReader.CodexSessionIDKnowledge {
            if let blob = codexCache[file.path], blob.mtime == file.mtime, blob.size == file.size {
                return .known(blob.rollout.sessionID)
            }
            if let probe = codexSessionIDs[file.path], probe.mtime == file.mtime, probe.size == file.size {
                return .known(probe.sessionID)
            }
            return .unknown
        }

        // Files whose read failed in this call. They are not kept in the index (retried on the next refresh), so this only
        // prevents reopening the same file for each parent id when there are several orphan parents.
        var temporarilyFailedPaths: Set<String> = []

        // Extend the closure so a parent that is too old for the lookup mtime range can still be matched against the child replay.
        let result = LocalUsageReader.expandCodexParentClosure(
            windowFiles: files.filter { $0.mtime >= since },
            allFiles: files,
            load: load,
            sessionIDKnowledge: sessionIDKnowledge,
            probeSessionID: { file in
                if temporarilyFailedPaths.contains(file.path) { return nil }
                do {
                    let id = try codexProbe(file.url)
                    rememberSessionID(id, of: file)   // nil = "this file has no session id" (confirmed)
                    return id
                } catch {
                    temporarilyFailedPaths.insert(file.path)
                    return nil
                }
            }
        )

        // Cleans index entries of rollouts that disappeared. The criterion is **file existence**, not time (the index exists to find
        // old parents, so tying it to the 40-day prune would defeat its purpose). If the enumeration fails as a whole
        // (missing root, a transient permission failure), skip it so 0 files is not mistaken for "all deleted".
        if !files.isEmpty {
            let existing = Set(files.map(\.path))
            let survivors = codexSessionIDs.filter { existing.contains($0.key) }
            if survivors.count != codexSessionIDs.count {
                codexSessionIDs = survivors
                dirty = true
            }
        }
        return result
    }

    // MARK: Persistence

    /// Number of loaded blobs, used to observe the read gate: if a default-path cache read the user's
    /// real file, hundreds of their blobs would show up next to a single fixture.
    var cachedBlobCount: Int {
        ensureLoaded()
        return claudeCache.count + codexCache.count + geminiCache.count
            + grokCache.count + piCache.count + ompCache.count + omoCache.count + kimiCache.count
    }

    private func ensureLoaded() {
        guard !loaded else { return }
        loaded = true
        // Reads are gated too: a test that read the user's real cache would assert on fixtures mixed
        // with live data.
        guard persistsToDisk, let raw = try? Data(contentsOf: fileURL) else { return }
        // zlib-compressed snapshot (current), falling back to plain JSON (old cache) on failure
        let data = (try? (raw as NSData).decompressed(using: .zlib) as Data) ?? raw
        guard let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        claudeCache = snap.claude
        codexCache = snap.codex
        codexSessionIDs = snap.codexSessionIDs
        geminiCache = snap.gemini
        grokCache = snap.grok
        piCache = snap.pi
        ompCache = snap.omp
        omoCache = snap.omo
        kimiCache = snap.kimi

        if snap.claudeParserVersion != Self.claudeParserVersion {
            claudeCache = [:]
            dirty = true
        }
        if snap.codexParserVersion != Self.codexParserVersion {
            codexCache = [:]
            dirty = true
        }
        if snap.codexSessionIndexVersion != Self.codexSessionIndexVersion {
            codexSessionIDs = [:]
            dirty = true
        }
        if snap.grokParserVersion != Self.grokParserVersion {
            grokCache = [:]
            dirty = true
        }
        if snap.piParserVersion != Self.piParserVersion {
            piCache = [:]
            dirty = true
        }
        if snap.ompParserVersion != Self.ompParserVersion {
            ompCache = [:]
            dirty = true
        }
        if snap.omoParserVersion != Self.omoParserVersion {
            omoCache = [:]
            dirty = true
        }
        if snap.kimiParserVersion != Self.kimiParserVersion {
            kimiCache = [:]
            dirty = true
        }
    }

    /// Removes old file blobs that fall in no query window (today/week/month) so the cache cannot grow forever.
    /// (The widest window starts at the month or week start, so 40 days leaves plenty of margin. Blobs of deleted session files are cleaned too.)
    /// `codexSessionIDs` is not touched here: finding parents older than 40 days is the very purpose of that index.
    private func prune() {
        let cutoff = now().addingTimeInterval(-40 * 86400)
        claudeCache = claudeCache.filter { $0.value.mtime >= cutoff }
        codexCache = codexCache.filter { $0.value.mtime >= cutoff }
        geminiCache = geminiCache.filter { $0.value.mtime >= cutoff }
        grokCache = grokCache.filter { $0.value.mtime >= cutoff }
        piCache = piCache.filter { $0.value.mtime >= cutoff }
        ompCache = ompCache.filter { $0.value.mtime >= cutoff }
        omoCache = omoCache.filter { $0.value.mtime >= cutoff }
        kimiCache = kimiCache.filter { $0.value.mtime >= cutoff }
    }

    /// How often a changed cache is written at most. It is a parse cache only: what a quit loses since its last write
    /// is parsed again at the next launch. It used to be every minute: a heavy user's cache is about
    /// 20 MB of JSON, encoded and compressed again each minute Claude was used, the app's main CPU cost.
    static let saveInterval: TimeInterval = 600

    /// Saves to disk if changed (throttled to at most one write per `saveInterval`, to avoid frequent writes).
    private func saveIfNeeded() {
        guard dirty else { return }
        guard persistsToDisk else { dirty = false; return }
        if let last = lastSave, now().timeIntervalSince(last) < Self.saveInterval { return }
        prune()
        let snap = Snapshot(
            claude: claudeCache,
            codex: codexCache,
            codexSessionIDs: codexSessionIDs,
            gemini: geminiCache,
            grok: grokCache,
            pi: piCache,
            omp: ompCache,
            omo: omoCache,
            kimi: kimiCache,
            claudeParserVersion: Self.claudeParserVersion,
            codexParserVersion: Self.codexParserVersion,
            codexSessionIndexVersion: Self.codexSessionIndexVersion,
            grokParserVersion: Self.grokParserVersion,
            piParserVersion: Self.piParserVersion,
            ompParserVersion: Self.ompParserVersion,
            omoParserVersion: Self.omoParserVersion,
            kimiParserVersion: Self.kimiParserVersion)
        if let data = try? JSONEncoder().encode(snap) {
            // JSON compresses a lot with zlib (several MB to a few hundred KB). On failure, save plain text (loading handles both).
            let out = (try? (data as NSData).compressed(using: .zlib) as Data) ?? data
            try? out.write(to: fileURL, options: .atomic)
            dirty = false
            lastSave = now()
        }
    }
}
