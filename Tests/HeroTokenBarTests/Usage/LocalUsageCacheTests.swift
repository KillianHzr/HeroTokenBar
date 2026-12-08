import XCTest
@testable import HeroTokenBar

/// Probe call counter: "how many ms it took" varies per machine, so the contract is "was the file reopened".
private final class ProbeCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    var count: Int { lock.lock(); defer { lock.unlock() }; return value }
    func bump() { lock.lock(); value += 1; lock.unlock() }
}

/// Seam that fails only the first probe of the given file, to reproduce a transient I/O error deterministically.
private final class FlakyProbe: @unchecked Sendable {
    private let lock = NSLock()
    private var pendingFailures: Set<String>
    private var counts: [String: Int] = [:]

    init(failOnceFor names: Set<String>) { pendingFailures = names }

    func callCount(_ name: String) -> Int {
        lock.lock(); defer { lock.unlock() }
        return counts[name] ?? 0
    }

    func probe(_ url: URL) throws -> String? {
        let name = url.lastPathComponent
        lock.lock()
        counts[name, default: 0] += 1
        let shouldFail = pendingFailures.remove(name) != nil
        lock.unlock()
        if shouldFail { throw CocoaError(.fileReadUnknown) }
        return try LocalUsageReader.probeCodexRolloutSessionID(at: url)
    }
}

/// Controllable clock to cross the save throttle (60 s) and prune (40 days) deterministically.
private final class Clock: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Date
    init(_ start: Date) { value = start }
    var now: Date { lock.lock(); defer { lock.unlock() }; return value }
    func advance(_ seconds: TimeInterval) { lock.lock(); value += seconds; lock.unlock() }
}

/// LocalUsageCache: checks the core contract of the per-file incremental cache against a fixture directory.
/// (reuse/reparse decision, disk persistence and round trip, 40-day prune, save throttle)
final class LocalUsageCacheTests: XCTestCase {
    private var root: URL!
    private var archivedRoot: URL!
    private var cacheFile: URL!

    override func setUpWithError() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("ptb-cache-\(UUID().uuidString)")
        root = base.appendingPathComponent("projects")
        archivedRoot = base.appendingPathComponent("archived")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: archivedRoot, withIntermediateDirectories: true)
        cacheFile = base.appendingPathComponent("usage-cache.json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: root.deletingLastPathComponent())
    }

    /// Fixture for one Claude log line (assistant + usage).
    private func claudeLine(id: String, output: Int, ts: String = "2026-07-02T01:00:00.000Z") -> String {
        """
        {"type":"assistant","requestId":"r-\(id)","timestamp":"\(ts)","message":{"id":"m-\(id)","model":"claude-opus-4-8","usage":{"input_tokens":10,"output_tokens":\(output),"cache_creation_input_tokens":5,"cache_read_input_tokens":100}}}
        """
    }

    private func codexLine(ts: String, output: Int = 50) -> String {
        """
        {"type":"event_msg","timestamp":"\(ts)","payload":{"type":"token_count","info":{"last_token_usage":{"input_tokens":1000,"cached_input_tokens":200,"cache_write_input_tokens":0,"output_tokens":\(output),"reasoning_output_tokens":10,"total_tokens":\(1000 + output)}}}}
        """
    }

    private func piLine(id: String, output: Int, ts: String = "2026-07-02T01:00:00.000Z") -> String {
        let milliseconds = (ISO8601Parser.date(from: ts)?.timeIntervalSince1970 ?? 0) * 1_000
        return """
        {"type":"message","id":"\(id)","parentId":null,"timestamp":"\(ts)","message":{"role":"assistant","provider":"test","model":"model","timestamp":\(milliseconds),"usage":{"input":10,"output":\(output),"cacheRead":20,"cacheWrite":0,"reasoning":1,"totalTokens":\(30 + output)}}}
        """
    }

    private func codexStateLine(ts: String, cumulativeInput: Int, cumulativeOutput: Int,
                                lastInput: Int, lastOutput: Int) -> String {
        """
        {"type":"event_msg","timestamp":"\(ts)","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":\(cumulativeInput),"cached_input_tokens":0,"output_tokens":\(cumulativeOutput),"reasoning_output_tokens":0,"total_tokens":\(cumulativeInput + cumulativeOutput)},"last_token_usage":{"input_tokens":\(lastInput),"cached_input_tokens":0,"output_tokens":\(lastOutput),"reasoning_output_tokens":0,"total_tokens":\(lastInput + lastOutput)}}}}
        """
    }

    private func forkedSessionMeta(ts: String) -> String {
        """
        {"type":"session_meta","timestamp":"\(ts)","payload":{"id":"child","forked_from_id":"parent","parent_thread_id":"parent","thread_source":"user"}}
        """
    }

    private func subagentSessionMeta(ts: String) -> String {
        """
        {"type":"session_meta","timestamp":"\(ts)","payload":{"id":"child","session_id":"parent","forked_from_id":"parent","parent_thread_id":"parent","thread_source":"subagent","source":{"subagent":{"thread_spawn":{"parent_thread_id":"parent","depth":1}}}}}
        """
    }

    private func sessionMeta(id: String, ts: String) -> String {
        """
        {"type":"session_meta","timestamp":"\(ts)","payload":{"id":"\(id)","session_id":"\(id)"}}
        """
    }

    private func forkedCodexLines() -> [String] {
        [
            forkedSessionMeta(ts: "2026-07-29T01:00:00.000Z"),
            codexLine(ts: "2026-07-29T01:00:00.010Z", output: 50),
            codexLine(ts: "2026-07-29T01:00:00.020Z", output: 51),
            codexLine(ts: "2026-07-29T01:00:03.000Z", output: 52),
        ]
    }

    @discardableResult
    private func writeFile(_ name: String, lines: [String], mtime: Date? = nil) throws -> URL {
        let url = root.appendingPathComponent(name)
        try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        if let mtime {
            try FileManager.default.setAttributes([.modificationDate: mtime], ofItemAtPath: url.path)
        }
        return url
    }

    // MARK: User file isolation (regression)

    /// A cache on the default path must neither read nor write the user's real usage-cache.json.
    ///
    /// Every test that touches `LocalUsageCache` injects a `fileURL`, but that only covers that test:
    /// `LocalUsageProvider` uses `.shared`, so any `refresh()` that runs the real providers during
    /// `swift test` (a store built with default providers, a detached Task outliving its test) reaches
    /// the default path. Measured: one full suite run rewrote the real file. So the guard is the store's
    /// own gate, not "tests inject a path".
    func testDefaultPathCacheNeitherReadsNorWritesUserFile() async throws {
        _ = try writeFile("a.jsonl", lines: [claudeLine(id: "1", output: 42)])
        let cache = LocalUsageCache(claudeRoot: root)   // no fileURL: the default (user) path

        XCTAssertFalse(cache.persistsToDisk, "swift test is not an app bundle, so the default path stays inert")

        // Sample the mtime before the *first* scan: a second call returns early (dirty == false) before
        // the save throttle, so sampling after it would pass even with the write gate removed.
        let userFile = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("HeroTokenBar/usage-cache.json")
        func userFileMtime() -> Date? {
            (try? FileManager.default.attributesOfItem(atPath: userFile.path))?[.modificationDate] as? Date
        }
        let before = userFileMtime()

        // The gate only stops IO: parsing and totals still work.
        let entries = await cache.claudeEntries(modifiedSince: Date(timeIntervalSince1970: 0))
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.output, 42, "only the fixture root counts, not the user's real cache")

        let blobs = await cache.cachedBlobCount
        XCTAssertEqual(blobs, 1, "with the read gate open, the user's real blobs would show up here")
        XCTAssertEqual(before, userFileMtime(), "the user's usage-cache.json was rewritten")
    }

    /// The opposite direction: an injected path must still persist, or every persistence test is void.
    func testInjectedPathCacheStillPersists() async throws {
        _ = try writeFile("a.jsonl", lines: [claudeLine(id: "1", output: 7)])
        let cache = LocalUsageCache(claudeRoot: root, fileURL: cacheFile)
        XCTAssertTrue(cache.persistsToDisk)
        _ = await cache.claudeEntries(modifiedSince: Date(timeIntervalSince1970: 0))
        XCTAssertTrue(FileManager.default.fileExists(atPath: cacheFile.path), "the injected path stays live")
    }

    private func makeCache(now: @escaping @Sendable () -> Date = Date.init,
                           probes: ProbeCounter? = nil,
                           probe: (@Sendable (URL) throws -> String?)? = nil,
                           codexRoots: [URL]? = nil, piRoots: [URL]? = nil) -> LocalUsageCache {
        LocalUsageCache(claudeRoot: root,
                        codexRoot: codexRoots == nil ? root : nil,
                        codexRoots: codexRoots, piRoots: piRoots,
                        fileURL: cacheFile, now: now,
                        codexProbe: { url in
                            probes?.bump()
                            if let probe { return try probe(url) }
                            return try LocalUsageReader.probeCodexRolloutSessionID(at: url)
                        })
    }

    private func writeLines(_ lines: [String], to directory: URL, name: String) throws -> URL {
        let url = directory.appendingPathComponent(name)
        try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func forkMeta(id: String, parentID: String, ts: String) -> String {
        """
        {"type":"session_meta","timestamp":"\(ts)","payload":{"id":"\(id)","forked_from_id":"\(parentID)","parent_thread_id":"\(parentID)","thread_source":"user"}}
        """
    }

    /// One fork whose parent is gone, plus two rollouts outside the query window (candidates that can only be judged by opening them).
    private func writeOrphanedForkTree() throws {
        try writeFile("rollout-alpha.jsonl", lines: [
            sessionMeta(id: "alpha", ts: "2026-07-29T01:00:00.000Z"),
            codexStateLine(ts: "2026-07-29T01:00:01.000Z",
                           cumulativeInput: 10, cumulativeOutput: 1, lastInput: 10, lastOutput: 1),
        ], mtime: Date(timeIntervalSince1970: 1_000))
        try writeFile("rollout-beta.jsonl", lines: [
            sessionMeta(id: "beta", ts: "2026-07-29T02:00:00.000Z"),
            codexStateLine(ts: "2026-07-29T02:00:01.000Z",
                           cumulativeInput: 20, cumulativeOutput: 2, lastInput: 20, lastOutput: 2),
        ], mtime: Date(timeIntervalSince1970: 1_000))
        try writeFile("rollout-child.jsonl", lines: orphanedForkLines(lastOutput: 20),
                      mtime: Date(timeIntervalSince1970: 3_000))
    }

    /// A fork without a parent: the time fallback treats only the first event as replay and keeps the second.
    /// (`lastOutput` changes by two digits only so the file size stays the same; blob invalidation is based on mtime and size.)
    private func orphanedForkLines(lastOutput: Int) -> [String] {
        [
            forkMeta(id: "child", parentID: "gone-parent", ts: "2026-07-30T01:00:00.000Z"),
            codexStateLine(ts: "2026-07-30T01:00:05.000Z",
                           cumulativeInput: 100, cumulativeOutput: 10, lastInput: 100, lastOutput: 10),
            codexStateLine(ts: "2026-07-30T01:00:10.000Z",
                           cumulativeInput: 300, cumulativeOutput: 30,
                           lastInput: 200, lastOutput: lastOutput),
        ]
    }

    private let orphanWindow = Date(timeIntervalSince1970: 2_000)

    private let since = Date(timeIntervalSince1970: 0)

    /// With unchanged mtime and size nothing is reparsed: even secretly changed content (same length, same mtime) yields the cached value.
    /// mtime is pinned to whole seconds: sub-second precision differs between attributesOfItem and resourceValues and would break the comparison.
    func testUnchangedFileIsNotReparsed() async throws {
        let t = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970) - 3600)
        try writeFile("a.jsonl", lines: [claudeLine(id: "1", output: 111)], mtime: t)

        let cache = makeCache()
        let first = await cache.claudeEntries(modifiedSince: since)
        XCTAssertEqual(first.map(\.output), [111])

        // Replace the content with the same length (111 to 222) and the same mtime: on a cache hit it is still 111
        try writeFile("a.jsonl", lines: [claudeLine(id: "1", output: 222)], mtime: t)
        let second = await cache.claudeEntries(modifiedSince: since)
        XCTAssertEqual(second.map(\.output), [111], "must not reparse when mtime and size are unchanged")
    }

    /// Production scans several roots (CLI default + CLAUDE_CONFIG_DIR + Claude Desktop embedded).
    /// A single root short-circuits that loop to one pass and leaves the branch uncovered, so the multi-root seam exercises the real path.
    func testMultipleRootsAreScannedAndDedupedAcrossRoots() async throws {
        let second = root.deletingLastPathComponent().appendingPathComponent("second-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: second, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: second) }

        try writeFile("a.jsonl", lines: [claudeLine(id: "shared", output: 10)])
        try [claudeLine(id: "shared", output: 10), claudeLine(id: "only-second", output: 7)]
            .joined(separator: "\n")
            .write(to: second.appendingPathComponent("b.jsonl"), atomically: true, encoding: .utf8)

        let cache = LocalUsageCache(claudeRoots: [root, second], fileURL: cacheFile)
        let entries = await cache.claudeEntries(modifiedSince: since)

        XCTAssertEqual(Set(entries.map(\.output)), [10, 7], "both roots must be summed")
        XCTAssertEqual(entries.filter { $0.id == "m-shared|r-shared" }.count, 1,
                       "the same turn in both roots must be counted once")

        // Control: dropping the second root removes only-second, which proves the assertions above really walked several roots.
        let single = LocalUsageCache(claudeRoot: root, fileURL: cacheFile.appendingPathExtension("single"))
        let singleEntries = await single.claudeEntries(modifiedSince: since)
        XCTAssertEqual(singleEntries.count, 1)
    }

    /// Reparses when mtime changes.
    func testChangedFileIsReparsed() async throws {
        try writeFile("a.jsonl", lines: [claudeLine(id: "1", output: 111)])
        let cache = makeCache()
        _ = await cache.claudeEntries(modifiedSince: since)

        try writeFile("a.jsonl", lines: [claudeLine(id: "1", output: 999)],
                      mtime: Date().addingTimeInterval(10))
        let second = await cache.claudeEntries(modifiedSince: since)
        XCTAssertEqual(second.map(\.output), [999])
    }

    // MARK: Incremental (append-only) Claude parsing

    private func writeRaw(_ name: String, _ text: String, mtime: Date) throws {
        let url = root.appendingPathComponent(name)
        try text.write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.modificationDate: mtime], ofItemAtPath: url.path)
    }

    /// The active session log is appended to constantly and can be hundreds of MB. When a
    /// cached file has only grown, just the new tail is parsed. Proven the same way as the
    /// unchanged-file test: the already-parsed prefix is rewritten in place at the same length
    /// and must NOT be picked up, while the appended line must be.
    func testAppendedFileParsesOnlyTheNewTail() async throws {
        let t0 = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970) - 3600)
        try writeRaw("a.jsonl", claudeLine(id: "1", output: 111) + "\n", mtime: t0)
        let cache = makeCache()
        let first = await cache.claudeEntries(modifiedSince: since)
        XCTAssertEqual(first.map(\.output), [111])

        try writeRaw("a.jsonl",
                     claudeLine(id: "1", output: 222) + "\n" + claudeLine(id: "2", output: 333) + "\n",
                     mtime: t0.addingTimeInterval(10))
        let second = await cache.claudeEntries(modifiedSince: since)
        XCTAssertEqual(Set(second.map(\.output)), [111, 333],
                       "prefix must come from the cache (111, not 222); only the tail is parsed")
    }

    /// A shrunk file is not append-only growth: it is re-read from the start.
    func testTruncatedFileIsReparsedFromStart() async throws {
        let t0 = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970) - 3600)
        try writeRaw("a.jsonl",
                     claudeLine(id: "1", output: 111) + "\n" + claudeLine(id: "2", output: 222) + "\n",
                     mtime: t0)
        let cache = makeCache()
        _ = await cache.claudeEntries(modifiedSince: since)

        try writeRaw("a.jsonl", claudeLine(id: "3", output: 333) + "\n", mtime: t0.addingTimeInterval(10))
        let second = await cache.claudeEntries(modifiedSince: since)
        XCTAssertEqual(second.map(\.output), [333])
    }

    /// A record still being written (no trailing newline) is parsed if complete, but the offset
    /// stops before it so the next refresh re-reads it once it is finished.
    func testHalfWrittenTrailingLineIsRetriedOnNextRefresh() async throws {
        let t0 = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970) - 3600)
        let full = claudeLine(id: "2", output: 222)
        let partial = String(full.prefix(full.count / 2))
        try writeRaw("a.jsonl", claudeLine(id: "1", output: 111) + "\n" + partial, mtime: t0)
        let cache = makeCache()
        let first = await cache.claudeEntries(modifiedSince: since)
        XCTAssertEqual(first.map(\.output), [111], "a truncated JSON line is not an entry")

        try writeRaw("a.jsonl", claudeLine(id: "1", output: 111) + "\n" + full + "\n",
                     mtime: t0.addingTimeInterval(10))
        let second = await cache.claudeEntries(modifiedSince: since)
        XCTAssertEqual(Set(second.map(\.output)), [111, 222])
    }

    /// Cache files written before `offset` existed still load; those blobs fall back to a full
    /// parse the first time their file changes.
    func testBlobWithoutOffsetStillDecodes() async throws {
        let t0 = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970) - 3600)
        try writeRaw("a.jsonl", claudeLine(id: "1", output: 111) + "\n", mtime: t0)
        let cache = makeCache()
        _ = await cache.claudeEntries(modifiedSince: since)   // first save is never debounced

        // Strip the offset from every Claude blob on disk, as an older release would have written.
        let raw = try Data(contentsOf: cacheFile)
        let decompressed = (try? (raw as NSData).decompressed(using: .zlib) as Data) ?? raw
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: decompressed) as? [String: Any])
        var claude = try XCTUnwrap(json["claude"] as? [String: [String: Any]])
        for (k, var blob) in claude { blob.removeValue(forKey: "offset"); claude[k] = blob }
        json["claude"] = claude
        try JSONSerialization.data(withJSONObject: json).write(to: cacheFile, options: .atomic)

        let reloaded = makeCache()
        let entries = await reloaded.claudeEntries(modifiedSince: since)
        XCTAssertEqual(entries.map(\.output), [111])
    }

    func testCodexCacheDropsForkedReplayBurst() async throws {
        try writeFile("rollout-child.jsonl", lines: forkedCodexLines())

        let entries = await makeCache().codexEntries(modifiedSince: since)

        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].output, 52)
    }

    func testCodexCacheDropsSameStateRerecord() async throws {
        try writeFile("rollout-session.jsonl", lines: [
            #"{"type":"session_meta","timestamp":"2026-07-29T01:00:00.000Z","payload":{"id":"session-a"}}"#,
            codexStateLine(
                ts: "2026-07-29T01:00:01.000Z",
                cumulativeInput: 100, cumulativeOutput: 10,
                lastInput: 100, lastOutput: 10),
            codexStateLine(
                ts: "2026-07-29T01:00:02.000Z",
                cumulativeInput: 100, cumulativeOutput: 10,
                lastInput: 100, lastOutput: 10),
        ])

        let entries = await makeCache().codexEntries(modifiedSince: since)

        XCTAssertEqual(entries.map(\.total), [110])
    }

    /// [Regression] A Codex rollout that cannot be read is not cached as empty under its current signature: its
    /// tokens stayed out until the file changed again. The previous read stands in, and the next one reads the file.
    func testCodexReadFailureIsNotCachedAsEmpty() async throws {
        let first = [
            sessionMeta(id: "s", ts: "2026-07-29T01:00:00.000Z"),
            codexStateLine(ts: "2026-07-29T01:00:01.000Z", cumulativeInput: 100, cumulativeOutput: 10,
                           lastInput: 100, lastOutput: 10),
        ]
        let url = try writeFile("rollout.jsonl", lines: first)
        let cache = makeCache()
        let before = await cache.codexEntries(modifiedSince: since)
        XCTAssertEqual(before.map(\.total), [110])

        try writeFile("rollout.jsonl", lines: first + [
            codexStateLine(ts: "2026-07-29T01:00:02.000Z", cumulativeInput: 300, cumulativeOutput: 30,
                           lastInput: 200, lastOutput: 20),
        ])
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: url.path)
        addTeardownBlock { try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: url.path) }
        let failed = await cache.codexEntries(modifiedSince: since)
        XCTAssertEqual(failed.map(\.total), [110], "the previous read stands in")

        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: url.path)
        let after = await cache.codexEntries(modifiedSince: since)
        XCTAssertEqual(after.map(\.total).reduce(0, +), 330, "readable again: read under the same signature")
    }

    /// Even in the in-between state where an active and an archived session show the same rollout at once,
    /// it must be counted once by session/state ID, not by file path.
    func testCodexCacheDeduplicatesRolloutAcrossActiveAndArchivedRoots() async throws {
        let lines = [
            sessionMeta(id: "moved-session", ts: "2026-07-29T01:00:00.000Z"),
            codexStateLine(
                ts: "2026-07-29T01:00:01.000Z",
                cumulativeInput: 100, cumulativeOutput: 10,
                lastInput: 100, lastOutput: 10),
        ]
        try writeFile("rollout.jsonl", lines: lines)
        _ = try writeLines(lines, to: archivedRoot, name: "rollout.jsonl")

        let entries = await makeCache(codexRoots: [root, archivedRoot])
            .codexEntries(modifiedSince: since)

        XCTAssertEqual(entries.map(\.total), [110], "the same rollout in both roots must be counted once")
    }

    /// The same cache instance must follow Codex's normal move from sessions to archived_sessions.
    /// Even if a cache blob remains for the old path, it must read the new file at the archived path
    /// and not add it to the old one.
    func testCodexCacheFollowsRolloutWhenMovedToArchivedRoot() async throws {
        let lines = [
            sessionMeta(id: "archived-session", ts: "2026-07-29T01:00:00.000Z"),
            codexStateLine(
                ts: "2026-07-29T01:00:01.000Z",
                cumulativeInput: 100, cumulativeOutput: 10,
                lastInput: 100, lastOutput: 10),
        ]
        let activeFile = try writeFile("rollout.jsonl", lines: lines)
        let archivedFile = archivedRoot.appendingPathComponent("rollout.jsonl")
        let cache = makeCache(codexRoots: [root, archivedRoot])

        let beforeMove = await cache.codexEntries(modifiedSince: since)
        XCTAssertEqual(beforeMove.map(\.total), [110])

        try FileManager.default.moveItem(at: activeFile, to: archivedFile)

        let afterMove = await cache.codexEntries(modifiedSince: since)
        XCTAssertEqual(afterMove.map(\.total), [110], "the existing total must be kept after the rollout moves")
    }

    func testCodexCacheKeepsSubagentFirstTurnWhenParentIsMissing() async throws {
        try writeFile("rollout-subagent.jsonl", lines: [
            subagentSessionMeta(ts: "2026-07-30T01:00:00.000Z"),
            codexStateLine(
                ts: "2026-07-30T01:00:01.000Z",
                cumulativeInput: 50, cumulativeOutput: 5,
                lastInput: 50, lastOutput: 5),
            codexStateLine(
                ts: "2026-07-30T01:00:03.000Z",
                cumulativeInput: 110, cumulativeOutput: 10,
                lastInput: 60, lastOutput: 5),
        ])

        let entries = await makeCache().codexEntries(modifiedSince: since)

        XCTAssertEqual(entries.map(\.total), [55, 65])
        XCTAssertTrue(entries.allSatisfy { $0.id.hasPrefix("codex|child|") })
    }

    func testCodexCacheInvalidatesOutdatedParserVersion() async throws {
        try writeFile("rollout-child.jsonl", lines: forkedCodexLines())

        _ = await makeCache().codexEntries(modifiedSince: since)
        try rewriteCodexCacheAsPriorParserVersion()

        let entries = await makeCache().codexEntries(modifiedSince: since)

        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].output, 52)
    }

    private func rewriteCodexCacheAsPriorParserVersion() throws {
        let raw = try Data(contentsOf: cacheFile)
        let plain = (try? (raw as NSData).decompressed(using: .zlib) as Data) ?? raw
        var snapshot = try XCTUnwrap(JSONSerialization.jsonObject(with: plain) as? [String: Any])
        var codex = try XCTUnwrap(snapshot["codex"] as? [String: Any])

        for (path, value) in codex {
            var blob = try XCTUnwrap(value as? [String: Any])
            var rollout = try XCTUnwrap(blob["rollout"] as? [String: Any])
            var events = try XCTUnwrap(rollout["events"] as? [[String: Any]])
            let last = try XCTUnwrap(events.indices.last)
            var event = events[last]
            var entry = try XCTUnwrap(event["entry"] as? [String: Any])
            entry["output"] = 999
            event["entry"] = entry
            events[last] = event
            rollout["events"] = events
            blob["rollout"] = rollout
            codex[path] = blob
        }
        snapshot["codex"] = codex
        snapshot["codexParserVersion"] = 3

        let data = try JSONSerialization.data(withJSONObject: snapshot)
        let compressed = try (data as NSData).compressed(using: .zlib) as Data
        try compressed.write(to: cacheFile, options: .atomic)
    }

    func testCodexCacheLoadsParentOutsideModifiedSinceForSubagentResolution() async throws {
        let old = Date(timeIntervalSince1970: 1_000)
        let recent = Date(timeIntervalSince1970: 3_000)
        try writeFile("old-parent.jsonl", lines: [
            sessionMeta(id: "parent", ts: "2026-07-29T01:00:00.000Z"),
            codexStateLine(
                ts: "2026-07-29T01:00:01.000Z",
                cumulativeInput: 100, cumulativeOutput: 10,
                lastInput: 100, lastOutput: 10),
        ], mtime: old)
        try writeFile("recent-child.jsonl", lines: [
            subagentSessionMeta(ts: "2026-07-30T01:00:00.000Z"),
            sessionMeta(id: "parent", ts: "2026-07-30T01:00:00.001Z"),
            // The prefix differs from the parent, so both are real subagent usage.
            codexStateLine(
                ts: "2026-07-30T01:00:01.000Z",
                cumulativeInput: 50, cumulativeOutput: 5,
                lastInput: 50, lastOutput: 5),
            codexStateLine(
                ts: "2026-07-30T01:00:03.000Z",
                cumulativeInput: 110, cumulativeOutput: 10,
                lastInput: 60, lastOutput: 5),
        ], mtime: recent)

        let entries = await makeCache().codexEntries(
            modifiedSince: Date(timeIntervalSince1970: 2_000)
        )

        XCTAssertEqual(entries.map(\.total), [55, 65])
        XCTAssertTrue(entries.allSatisfy { $0.id.hasPrefix("codex|child|") })
    }

    // MARK: Session id index (so a fork whose parent is gone does not trigger a full scan every time)

    /// Not finding the parent is state too: the second refresh on the same instance does not reopen the files.
    func testCodexOrphanedParentIsNotRescannedOnEveryRefresh() async throws {
        try writeOrphanedForkTree()
        let probes = ProbeCounter()
        let cache = makeCache(probes: probes)

        _ = await cache.codexEntries(modifiedSince: orphanWindow)
        let first = probes.count
        XCTAssertEqual(first, 2, "the first lookup must open the two rollouts outside the window")

        _ = await cache.codexEntries(modifiedSince: orphanWindow)
        XCTAssertEqual(probes.count, first, "the second refresh must not reopen the same files")
    }

    /// The index is carried in the snapshot, so a cold start (new instance) also avoids a full scan.
    func testCodexSessionIndexPersistsAcrossInstances() async throws {
        try writeOrphanedForkTree()
        _ = await makeCache(probes: ProbeCounter()).codexEntries(modifiedSince: orphanWindow)

        let probes = ProbeCounter()
        _ = await makeCache(probes: probes).codexEntries(modifiedSince: orphanWindow)

        XCTAssertEqual(probes.count, 0, "candidates must be narrowed by the snapshot session id index")
    }

    /// `sessionID == nil` is also a completed probe result: confusing it with "not yet probed" reopens the file every time.
    func testCodexNegativeSessionIDProbePersistsAcrossRefreshesAndInstances() async throws {
        try writeOrphanedForkTree()
        try writeFile("rollout-without-session-meta.jsonl", lines: [
            #"{"type":"response_item","timestamp":"2026-07-29T00:00:00.000Z","payload":{"type":"message"}}"#,
        ], mtime: Date(timeIntervalSince1970: 1_000))

        let probes = ProbeCounter()
        let cache = makeCache(probes: probes)
        _ = await cache.codexEntries(modifiedSince: orphanWindow)
        let first = probes.count
        XCTAssertEqual(first, 3)

        _ = await cache.codexEntries(modifiedSince: orphanWindow)
        XCTAssertEqual(probes.count, first, "the negative probe result must be reused on the same instance")

        let restoredProbes = ProbeCounter()
        _ = await makeCache(probes: restoredProbes).codexEntries(modifiedSince: orphanWindow)
        XCTAssertEqual(restoredProbes.count, 0, "the negative probe result must also be restored from the snapshot")
    }

    /// A read failure is not the same as "no session id": it is not frozen into the index and is retried on the next refresh.
    /// Within one refresh, however, the file is opened only once even if there are several orphan parents.
    func testCodexProbeReadFailureIsRetriedInsteadOfPersisted() async throws {
        try writeOrphanedForkTree()
        // A second orphan parent, to check that the failed file is not reopened for every parent id.
        try writeFile("rollout-child2.jsonl", lines: [
            forkMeta(id: "child2", parentID: "gone-parent-2", ts: "2026-07-30T02:00:00.000Z"),
            codexStateLine(ts: "2026-07-30T02:00:05.000Z",
                           cumulativeInput: 10, cumulativeOutput: 1, lastInput: 10, lastOutput: 1),
        ], mtime: Date(timeIntervalSince1970: 3_000))

        let flaky = FlakyProbe(failOnceFor: ["rollout-alpha.jsonl"])
        let cache = makeCache(probe: flaky.probe)

        _ = await cache.codexEntries(modifiedSince: orphanWindow)
        XCTAssertEqual(flaky.callCount("rollout-alpha.jsonl"), 1,
                       "a failed file must not be reopened within the same refresh")

        _ = await cache.codexEntries(modifiedSince: orphanWindow)
        XCTAssertEqual(flaky.callCount("rollout-alpha.jsonl"), 2,
                       "a read failure must not be frozen into the index: retry on the next refresh")
        XCTAssertEqual(flaky.callCount("rollout-beta.jsonl"), 1,
                       "a successful result is reused from the index")

        _ = await cache.codexEntries(modifiedSince: orphanWindow)
        XCTAssertEqual(flaky.callCount("rollout-alpha.jsonl"), 2,
                       "once the retry has succeeded it is not reopened")
    }

    /// A failed probe result is not left in the disk snapshot either: a new instance reopens that file.
    func testCodexProbeReadFailureIsNotPersistedToSnapshot() async throws {
        try writeOrphanedForkTree()

        let flaky = FlakyProbe(failOnceFor: ["rollout-alpha.jsonl"])
        _ = await makeCache(probe: flaky.probe).codexEntries(modifiedSince: orphanWindow)

        // A new instance reading the same snapshot (cold start). This time the probe does not fail.
        let restored = FlakyProbe(failOnceFor: [])
        _ = await makeCache(probe: restored.probe).codexEntries(modifiedSince: orphanWindow)

        XCTAssertEqual(restored.callCount("rollout-alpha.jsonl"), 1,
                       "a failure must not stay in the snapshot: the new instance must retry")
        XCTAssertEqual(restored.callCount("rollout-beta.jsonl"), 0,
                       "a successful result is restored from the snapshot")
    }

    /// When the index version goes up only the index is rebuilt: the parsed rollout blob is reused as is.
    func testCodexSessionIndexVersionBumpRebuildsIndexWithoutReparsingBlobs() async throws {
        // Use a recent mtime so prune (40 days) does not catch it, but keep alpha outside the query window.
        let second = floor(Date().timeIntervalSince1970)
        let outsideWindow = Date(timeIntervalSince1970: second - 7_200)
        let insideWindow = Date(timeIntervalSince1970: second - 3_600)
        let window = Date(timeIntervalSince1970: second - 5_400)
        try writeFile("rollout-alpha.jsonl", lines: [
            sessionMeta(id: "alpha", ts: "2026-07-29T01:00:00.000Z"),
            codexStateLine(ts: "2026-07-29T01:00:01.000Z",
                           cumulativeInput: 10, cumulativeOutput: 1, lastInput: 10, lastOutput: 1),
        ], mtime: outsideWindow)
        try writeFile("rollout-child.jsonl", lines: orphanedForkLines(lastOutput: 20),
                      mtime: insideWindow)

        _ = await makeCache().codexEntries(modifiedSince: window)
        try downgradeCodexSessionIndexVersion()

        // If the blob is alive, this replacement with the same mtime and size is ignored (stays 220).
        try writeFile("rollout-child.jsonl", lines: orphanedForkLines(lastOutput: 30),
                      mtime: insideWindow)

        let probes = ProbeCounter()
        let entries = await makeCache(probes: probes).codexEntries(modifiedSince: window)

        XCTAssertEqual(probes.count, 1, "old-version index entries cannot be trusted, so probe again")
        XCTAssertEqual(entries.map(\.total), [220], "the blob is reused: this is not a full reparse")
    }

    private func downgradeCodexSessionIndexVersion() throws {
        let raw = try Data(contentsOf: cacheFile)
        let plain = (try? (raw as NSData).decompressed(using: .zlib) as Data) ?? raw
        var snapshot = try XCTUnwrap(JSONSerialization.jsonObject(with: plain) as? [String: Any])
        XCTAssertFalse(
            (snapshot["codexSessionIDs"] as? [String: Any] ?? [:]).isEmpty,
            "if the index to downgrade is empty the test verifies nothing")
        snapshot["codexSessionIndexVersion"] = 1

        let data = try JSONSerialization.data(withJSONObject: snapshot)
        let compressed = try (data as NSData).compressed(using: .zlib) as Data
        try compressed.write(to: cacheFile, options: .atomic)
    }

    /// The index is invalidated only by the same `(path, mtime, size)` as the blob: only the changed file is reopened.
    func testCodexSessionIndexReprobesOnlyChangedFile() async throws {
        try writeOrphanedForkTree()
        _ = await makeCache(probes: ProbeCounter()).codexEntries(modifiedSince: orphanWindow)

        // Keep mtime in the past so it stays outside the window, and change only the content (size).
        try writeFile("rollout-alpha.jsonl", lines: [
            sessionMeta(id: "alpha-renamed-session", ts: "2026-07-29T01:00:00.000Z"),
            codexStateLine(ts: "2026-07-29T01:00:01.000Z",
                           cumulativeInput: 10, cumulativeOutput: 1, lastInput: 10, lastOutput: 1),
        ], mtime: Date(timeIntervalSince1970: 1_500))

        let probes = ProbeCounter()
        _ = await makeCache(probes: probes).codexEntries(modifiedSince: orphanWindow)

        XCTAssertEqual(probes.count, 1, "only the file whose content changed must be reopened")
    }

    /// A blob is subject to the 40-day prune but the index is not: the index exists to find old parents.
    /// (The fixture mtime is 1970, so every Codex blob is pruned on the first save.)
    func testCodexSessionIndexOutlivesBlobPrune() async throws {
        try writeOrphanedForkTree()
        _ = await makeCache(probes: ProbeCounter()).codexEntries(modifiedSince: orphanWindow)

        // If the blob were alive, this replacement with the same mtime and size would be ignored (stays 220). A changed value means it was pruned.
        try writeFile("rollout-child.jsonl", lines: orphanedForkLines(lastOutput: 30),
                      mtime: Date(timeIntervalSince1970: 3_000))

        let probes = ProbeCounter()
        let entries = await makeCache(probes: probes).codexEntries(modifiedSince: orphanWindow)

        XCTAssertEqual(entries.map(\.total), [230], "the blob must be pruned and reparsed")
        XCTAssertEqual(probes.count, 0, "candidates must be narrowed by the index alone even after the blob is gone")
    }

    /// The index entry of a vanished rollout is removed, and the removal is also written to disk (dirty handling).
    func testCodexSessionIndexDropsDeletedFiles() async throws {
        try writeOrphanedForkTree()
        let clock = Clock(Date(timeIntervalSince1970: 10_000_000))
        let cache = makeCache(now: { clock.now })
        _ = await cache.codexEntries(modifiedSince: orphanWindow)
        let indexed = await cache.codexSessionIndexCount()
        XCTAssertEqual(indexed, 3)

        try FileManager.default.removeItem(at: root.appendingPathComponent("rollout-alpha.jsonl"))
        clock.advance(LocalUsageCache.saveInterval + 60)   // past the save throttle
        _ = await cache.codexEntries(modifiedSince: orphanWindow)

        let afterDelete = await cache.codexSessionIndexCount()
        XCTAssertEqual(afterDelete, 2)
        let persisted = await makeCache(now: { clock.now }).codexSessionIndexCount()
        XCTAssertEqual(persisted, 2, "the removal must also be reflected in the snapshot")
    }

    /// A fork that copies both parent turns verbatim. The time fallback treats only the first event as replay (5 s gap),
    /// so only when the parent is actually found is the second replay cut too, leaving a single own turn (330).
    private func writeReplayingFork(name: String = "rollout-fork.jsonl") throws {
        try writeFile(name, lines: [
            forkMeta(id: "fork", parentID: "P-123", ts: "2026-07-30T01:00:00.000Z"),
            codexStateLine(ts: "2026-07-30T01:00:05.000Z",
                           cumulativeInput: 100, cumulativeOutput: 10, lastInput: 100, lastOutput: 10),
            codexStateLine(ts: "2026-07-30T01:00:10.000Z",
                           cumulativeInput: 300, cumulativeOutput: 30, lastInput: 200, lastOutput: 20),
            codexStateLine(ts: "2026-07-30T01:00:15.000Z",
                           cumulativeInput: 600, cumulativeOutput: 60, lastInput: 300, lastOutput: 30),
        ], mtime: Date(timeIntervalSince1970: 3_000))
    }

    private func writeReplayedParent(name: String) throws {
        try writeFile(name, lines: [
            sessionMeta(id: "P-123", ts: "2026-07-29T01:00:00.000Z"),
            codexStateLine(ts: "2026-07-29T01:00:01.000Z",
                           cumulativeInput: 100, cumulativeOutput: 10, lastInput: 100, lastOutput: 10),
            codexStateLine(ts: "2026-07-29T01:00:03.000Z",
                           cumulativeInput: 300, cumulativeOutput: 30, lastInput: 200, lastOutput: 20),
        ], mtime: Date(timeIntervalSince1970: 1_000))
    }

    /// Even if the file name hint misses (the name carries the parent id but the content is another session), the search for the real parent must not stop.
    func testCodexStaleFilenameHintDoesNotBlockContentProbe() async throws {
        try writeFile("rollout-P-123.jsonl", lines: [   // a decoy whose name alone carries the parent id
            sessionMeta(id: "decoy-session", ts: "2026-07-29T00:00:00.000Z"),
        ], mtime: Date(timeIntervalSince1970: 1_000))
        try writeReplayedParent(name: "rollout-real.jsonl")   // the real parent: its name has no id
        try writeReplayingFork()

        let entries = await makeCache().codexEntries(modifiedSince: orphanWindow)

        XCTAssertEqual(entries.map(\.total), [330], "stopping at the decoy would leave replay 220 in place")
    }

    /// It must be found even if the parent is restored later: this is why a negative result must not be frozen per parent id.
    func testCodexRestoredParentIsFoundAfterNegativeProbe() async throws {
        let clock = Clock(Date(timeIntervalSince1970: 10_000_000))
        try writeReplayingFork()
        let cache = makeCache(now: { clock.now })

        let beforeRestore = await cache.codexEntries(modifiedSince: orphanWindow)
        XCTAssertEqual(beforeRestore.map(\.total).sorted(), [220, 330], "time fallback when the parent is missing")

        try writeReplayedParent(name: "rollout-real.jsonl")
        clock.advance(LocalUsageCache.saveInterval + 60)

        let afterRestore = await cache.codexEntries(modifiedSince: orphanWindow)
        XCTAssertEqual(afterRestore.map(\.total), [330], "the restored parent must be found again")
    }

    func testCodexParsedRolloutCacheRoundTripsAcrossInstances() async throws {
        let mtime = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970) - 3_600)
        let lines = [
            sessionMeta(id: "session-a", ts: "2026-07-30T01:00:00.000Z"),
            codexStateLine(
                ts: "2026-07-30T01:00:01.000Z",
                cumulativeInput: 100, cumulativeOutput: 10,
                lastInput: 100, lastOutput: 10),
        ]
        try writeFile("rollout-session.jsonl", lines: lines, mtime: mtime)

        let first = await makeCache().codexEntries(modifiedSince: since)
        XCTAssertEqual(first.map(\.total), [110])

        // Even if the content changes 10 to 20 with the same length and mtime, a new instance uses the persisted rollout.
        let changed = [
            sessionMeta(id: "session-a", ts: "2026-07-30T01:00:00.000Z"),
            codexStateLine(
                ts: "2026-07-30T01:00:01.000Z",
                cumulativeInput: 100, cumulativeOutput: 20,
                lastInput: 100, lastOutput: 20),
        ]
        try writeFile("rollout-session.jsonl", lines: changed, mtime: mtime)

        let second = await makeCache().codexEntries(modifiedSince: since)
        XCTAssertEqual(second.map(\.total), [110])
    }

    /// Disk persistence: a new instance (cold start simulation) loads the snapshot and gives the same result.
    func testDiskRoundTripAcrossInstances() async throws {
        let t = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970) - 3600)
        try writeFile("a.jsonl", lines: [claudeLine(id: "1", output: 42)], mtime: t)
        let c1 = makeCache()
        _ = await c1.claudeEntries(modifiedSince: since)
        XCTAssertTrue(FileManager.default.fileExists(atPath: cacheFile.path), "the snapshot must be saved")

        // Even if the content is secretly changed (same length and mtime), it stays 42 if the new instance uses the disk cache
        try writeFile("a.jsonl", lines: [claudeLine(id: "1", output: 43)], mtime: t)
        let c2 = makeCache()
        let entries = await c2.claudeEntries(modifiedSince: since)
        XCTAssertEqual(entries.map(\.output), [42], "the new instance must reuse the disk snapshot")
    }

    /// Blobs older than 40 days are pruned on save and dropped from the snapshot.
    func testPruneDropsBlobsOlderThan40Days() async throws {
        let old = Date().addingTimeInterval(-45 * 86400)
        try writeFile("old.jsonl", lines: [claudeLine(id: "o", output: 1)], mtime: old)
        try writeFile("new.jsonl", lines: [claudeLine(id: "n", output: 2)])

        let cache = makeCache()
        let entries = await cache.claudeEntries(modifiedSince: since)
        XCTAssertEqual(Set(entries.map(\.output)), [1, 2], "the lookup itself returns both")

        let raw = try Data(contentsOf: cacheFile)
        let plain = (try? (raw as NSData).decompressed(using: .zlib) as Data) ?? raw
        let snap = String(decoding: plain, as: UTF8.self)
        XCTAssertFalse(snap.contains("old.jsonl"), "a blob older than 45 days is pruned from the snapshot")
        XCTAssertTrue(snap.contains("new.jsonl"))
    }

    /// Save throttle: a re-save within `saveInterval` (10 minutes) is skipped and happens after it elapses (deterministic with the injected clock).
    func testSaveThrottle() async throws {
        nonisolated(unsafe) var fakeNow = Date(timeIntervalSince1970: 1_700_000_000)
        let cache = makeCache(now: { fakeNow })

        try writeFile("a.jsonl", lines: [claudeLine(id: "1", output: 1)], mtime: fakeNow)
        _ = await cache.claudeEntries(modifiedSince: since)   // first save
        let firstSnap = try Data(contentsOf: cacheFile)

        // File changes 9 minutes later: dirty, but the save is skipped by the throttle (it would have been saved with a 1 minute throttle)
        fakeNow = fakeNow.addingTimeInterval(540)
        try writeFile("a.jsonl", lines: [claudeLine(id: "1", output: 2)], mtime: fakeNow)
        _ = await cache.claudeEntries(modifiedSince: since)
        XCTAssertEqual(try Data(contentsOf: cacheFile), firstSnap, "a re-save within saveInterval is skipped")

        // saveInterval elapsed: saved
        fakeNow = fakeNow.addingTimeInterval(61)
        _ = await cache.claudeEntries(modifiedSince: since)
        XCTAssertNotEqual(try Data(contentsOf: cacheFile), firstSnap, "saved once the throttle is released")
    }

    /// Files older than modifiedSince are not collected at all.
    func testModifiedSinceFilters() async throws {
        try writeFile("old.jsonl", lines: [claudeLine(id: "o", output: 1)],
                      mtime: Date().addingTimeInterval(-10 * 86400))
        try writeFile("new.jsonl", lines: [claudeLine(id: "n", output: 2)])
        let cache = makeCache()
        let entries = await cache.claudeEntries(modifiedSince: Date().addingTimeInterval(-86400))
        XCTAssertEqual(entries.map(\.output), [2])
    }

    /// An old plain JSON cache (before compression was introduced) also loads: avoids a cold start again after an upgrade.
    func testLegacyPlainJSONCacheLoads() async throws {
        let t = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970) - 3600)
        try writeFile("a.jsonl", lines: [claudeLine(id: "1", output: 42)], mtime: t)
        _ = await makeCache().claudeEntries(modifiedSince: since)   // save the compressed snapshot

        // Decompress and downgrade to plain text (simulates an old cache file)
        let raw = try Data(contentsOf: cacheFile)
        let plain = try (raw as NSData).decompressed(using: .zlib) as Data
        try plain.write(to: cacheFile)

        // Even if the content is secretly changed (same length and mtime), it stays 42 if the plain snapshot loads
        try writeFile("a.jsonl", lines: [claudeLine(id: "1", output: 43)], mtime: t)
        let entries = await makeCache().claudeEntries(modifiedSince: since)
        XCTAssertEqual(entries.map(\.output), [42], "the plain (old-version) cache must load")
    }

    /// Compressed storage: the snapshot is really zlib and smaller than the plain text.
    func testSnapshotIsCompressed() async throws {
        let t = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970) - 3600)
        try writeFile("a.jsonl", lines: (1...50).map { claudeLine(id: "\($0)", output: $0) }, mtime: t)
        _ = await makeCache().claudeEntries(modifiedSince: since)
        let raw = try Data(contentsOf: cacheFile)
        let plain = try (raw as NSData).decompressed(using: .zlib) as Data   // throws if not zlib
        XCTAssertLessThan(raw.count, plain.count, "the compressed form must be smaller than the plain text")
    }

    /// Date utilities: week/month boundaries and monthKey (the basis of the aggregation window).
    func testDateHelpers() {
        var c = Calendar.current
        c.timeZone = .current
        let d = c.date(from: DateComponents(year: 2026, month: 7, day: 2, hour: 15))!
        let som = LocalUsageReader.startOfMonth(d)
        XCTAssertEqual(c.dateComponents([.year, .month, .day], from: som).day, 1)
        XCTAssertEqual(c.dateComponents([.month], from: som).month, 7)
        let sow = LocalUsageReader.startOfWeek(d)
        XCTAssertLessThanOrEqual(sow, d)
        XCTAssertLessThan(d.timeIntervalSince(sow), 7 * 86400)
        XCTAssertEqual(LocalUsageReader.monthKey(d), "2026-07")
    }

    /// Codex parsing path + session model detection (turn_context.model): cacheRead = cached, input = total minus cache.
    func testCodexEntriesParseModelAndCachedInput() async throws {
        let lines = [
            #"{"timestamp":"2026-07-02T01:00:00.000Z","payload":{"type":"turn_context","model":"gpt-5.5-codex"}}"#,
            #"{"timestamp":"2026-07-02T01:01:00.000Z","payload":{"type":"token_count","info":{"last_token_usage":{"input_tokens":100,"cached_input_tokens":80,"output_tokens":7}}}}"#,
        ]
        try writeFile("rollout-1.jsonl", lines: lines)
        let cache = makeCache()
        let entries = await cache.codexEntries(modifiedSince: since)
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].model, "gpt-5.5-codex")
        XCTAssertEqual(entries[0].input, 20)      // 100 - 80
        XCTAssertEqual(entries[0].cacheRead, 80)
        XCTAssertEqual(entries[0].output, 7)
        XCTAssertEqual(entries[0].cacheWrite, 0)
    }

    /// Start-of-month boundary regression: when this week spills into the previous month (11 of 12 months in 2026), if the lower bound of the enrichment scan
    /// is monthStart, a "this week" session file modified last month is dropped by the mtime filter and the weekly total
    /// is undercounted. The lower bound must be enrichmentScanStart (an earlier start such as weekStart).
    /// (An integration test that exercises the real mtime filter: it reproduces a defect condition a pure-path test would have missed.)
    func testEnrichmentScanStartCatchesWeekStraddlingMonthBoundary() async throws {
        let cal = Calendar.current
        // Find a start-of-month moment where the start of this week falls in the previous month (deterministic regardless of the locale firstWeekday).
        let base = cal.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 12))!
        var straddle: Date?
        for offset in 0..<14 {
            guard let candidate = cal.date(byAdding: .month, value: offset, to: base) else { continue }
            if LocalUsageReader.startOfWeek(candidate) < LocalUsageReader.startOfMonth(candidate) {
                straddle = candidate; break
            }
        }
        let now = try XCTUnwrap(straddle, "could not find a start of month where this week straddles the previous month")
        let monthStart = LocalUsageReader.startOfMonth(now)
        let weekStart = LocalUsageReader.startOfWeek(now)
        XCTAssertLessThan(weekStart, monthStart, "precondition: this week spills into the previous month")

        // A session on a day that belongs to this week but to the previous month, not modified since (file mtime = that day).
        let fmt = LocalUsageReader.localDayFormatter()
        let straddleDay = weekStart.addingTimeInterval(3600)   // just after weekStart (previous month, this week)
        let ts = ISO8601DateFormatter().string(from: straddleDay)
        try writeFile("straddle.jsonl", lines: [claudeLine(id: "s", output: 500, ts: ts)], mtime: straddleDay)

        let cache = makeCache(now: { now })
        // (bug condition) monthStart lower bound: the file with last month's mtime is dropped by the filter.
        let monthScoped = await cache.claudeEntries(modifiedSince: monthStart)
        XCTAssertTrue(monthScoped.isEmpty, "a monthStart lower bound misses this week's session modified last month")

        // (fix) enrichmentScanStart lower bound: it is included and reflected in this week's total.
        let fixed = await cache.claudeEntries(
            modifiedSince: LocalUsageReader.enrichmentScanStart(now: now))
        XCTAssertEqual(fixed.count, 1, "enrichmentScanStart must include this week's session")
        let week = LocalUsageReader.period(
            entries: fixed, periodKey: "w",
            fromDay: fmt.string(from: weekStart), toDay: fmt.string(from: now))
        XCTAssertGreaterThan(week.totalTokens, 0, "must be reflected in this week's total")
    }

    func testPiCacheInvalidatesGrowingFilesAndDedupsAcrossRoots() async throws {
        let second = root.deletingLastPathComponent().appendingPathComponent("pi-second")
        try FileManager.default.createDirectory(at: second, withIntermediateDirectories: true)
        let shared = piLine(id: "shared", output: 10)
        try writeFile("pi-a.jsonl", lines: [shared, piLine(id: "a", output: 20)])
        try [shared, piLine(id: "b", output: 30)].joined(separator: "\n")
            .write(to: second.appendingPathComponent("pi-b.jsonl"), atomically: true, encoding: .utf8)

        let cache = makeCache(piRoots: [root, second])
        let first = await cache.piEntries(modifiedSince: since)
        XCTAssertEqual(Set(first.map(\.id)), ["shared", "a", "b"])

        try writeFile("pi-a.jsonl", lines: [
            shared, piLine(id: "a", output: 20), piLine(id: "grown", output: 40),
        ])
        let grown = await cache.piEntries(modifiedSince: since)
        XCTAssertEqual(Set(grown.map(\.id)), ["shared", "a", "b", "grown"])
    }

    func testPiCacheRoundTripsAcrossInstances() async throws {
        let mtime = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970) - 3_600)
        try writeFile("pi.jsonl", lines: [piLine(id: "turn", output: 11)], mtime: mtime)
        let first = await makeCache(piRoots: [root]).piEntries(modifiedSince: since)
        XCTAssertEqual(first.map(\.output), [11])

        // Same signature, different same-width payload: a new actor must use the persisted blob.
        try writeFile("pi.jsonl", lines: [piLine(id: "turn", output: 22)], mtime: mtime)
        let second = await makeCache(piRoots: [root]).piEntries(modifiedSince: since)
        XCTAssertEqual(second.map(\.output), [11])
    }

    func testPiReadFailureKeepsOldBlobAndRetriesNextRefresh() async throws {
        let file = try writeFile("pi.jsonl", lines: [piLine(id: "turn", output: 10)])
        let cache = makeCache(piRoots: [root])
        let initial = await cache.piEntries(modifiedSince: since)
        XCTAssertEqual(initial.map(\.output), [10])

        try FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        let duringFailure = await cache.piEntries(modifiedSince: since)
        XCTAssertEqual(duringFailure.map(\.output), [10],
                       "transient read failure should retain the previous blob")

        try FileManager.default.removeItem(at: file)
        try writeFile("pi.jsonl", lines: [piLine(id: "turn", output: 20)])
        let restored = await cache.piEntries(modifiedSince: since)
        XCTAssertEqual(restored.map(\.output), [20],
                       "failed signature must not be cached; the restored file should be retried")
    }

    func testPiCacheInvalidatesOutdatedOrMissingParserVersion() async throws {
        try writeFile("pi.jsonl", lines: [piLine(id: "turn", output: 10)])
        _ = await makeCache(piRoots: [root]).piEntries(modifiedSince: since)

        let raw = try Data(contentsOf: cacheFile)
        let plain = (try? (raw as NSData).decompressed(using: .zlib) as Data) ?? raw
        var snapshot = try XCTUnwrap(JSONSerialization.jsonObject(with: plain) as? [String: Any])
        var pi = try XCTUnwrap(snapshot["pi"] as? [String: Any])
        for (path, value) in pi {
            var blob = try XCTUnwrap(value as? [String: Any])
            var entries = try XCTUnwrap(blob["entries"] as? [[String: Any]])
            entries[0]["output"] = 999
            blob["entries"] = entries
            pi[path] = blob
        }
        snapshot["pi"] = pi
        snapshot["piParserVersion"] = 1 // v1 added reasoning to output; v2 must reparse this blob.
        let changed = try JSONSerialization.data(withJSONObject: snapshot)
        let compressed = try (changed as NSData).compressed(using: .zlib) as Data
        try compressed.write(to: cacheFile, options: .atomic)

        let entries = await makeCache(piRoots: [root]).piEntries(modifiedSince: since)
        XCTAssertEqual(entries.map(\.output), [10], "v1 Pi blobs must be invalidated and reparsed")
    }
}
