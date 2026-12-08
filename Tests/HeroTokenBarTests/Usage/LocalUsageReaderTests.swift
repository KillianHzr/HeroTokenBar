import XCTest
@testable import HeroTokenBar

// Parsing, dedup, date and cost logic of LocalUsageReader / ModelPricing, verified deterministically with temp-directory fixtures.
final class LocalUsageReaderTests: XCTestCase {

    private func tempDir() -> URL {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("ptb-local-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    private func write(_ lines: [String], to dir: URL, name: String = "s.jsonl", sub: String? = nil) {
        let folder = sub.map { dir.appendingPathComponent($0) } ?? dir
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? lines.joined(separator: "\n").write(to: folder.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }
    private func copyCodexForkFixture(_ name: String, to dir: URL) throws -> URL {
        let source = try XCTUnwrap(
            Bundle.module.url(forResource: name, withExtension: "jsonl", subdirectory: "CodexFork")
        )
        let destination = dir.appendingPathComponent("\(name).jsonl")
        try FileManager.default.copyItem(at: source, to: destination)
        return destination
    }
    private func copyCodexSubagentFixture(_ name: String, to dir: URL) throws -> URL {
        let source = try XCTUnwrap(
            Bundle.module.url(forResource: name, withExtension: "jsonl", subdirectory: "CodexSubagent")
        )
        let destination = dir.appendingPathComponent("\(name).jsonl")
        try FileManager.default.copyItem(at: source, to: destination)
        return destination
    }

    func testCodexScanRootsShareInjectableDefaultHome() {
        let home = URL(fileURLWithPath: "/Users/testhome")
        let roots = LocalUsageReader.computeCodexScanRoots(home: home).map(\.path)

        XCTAssertEqual(roots, [
            home.appendingPathComponent(LocalUsageReader.codexSessionsRelativePath).path,
            home.appendingPathComponent(LocalUsageReader.codexArchivedSessionsRelativePath).path,
        ])
        XCTAssertEqual(Set(roots).count, roots.count)
    }

    func testCodexRolloutFilesNormalizeSymlinkedRoots() throws {
        let base = tempDir()
        let real = base.appendingPathComponent("real")
        try FileManager.default.createDirectory(at: real, withIntermediateDirectories: true)
        write(["{}"], to: real, name: "rollout.jsonl")

        let link = base.appendingPathComponent("linked")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)

        let files = LocalUsageReader.codexRolloutFiles(in: [real, link])
        XCTAssertEqual(files.count, 1, "the same Codex root must not be scanned twice through a symlink")
    }

    // MARK: ModelPricing

    func testPricingExactAndFallbackAndZero() {
        XCTAssertEqual(ModelPricing.cost(model: "claude-opus-4-8", input: 1_000_000, output: 0, cacheWrite: 0, cacheRead: 0), 5.0, accuracy: 1e-6)
        XCTAssertEqual(ModelPricing.cost(model: "claude-opus-4-8", input: 0, output: 1_000_000, cacheWrite: 0, cacheRead: 0), 25.0, accuracy: 1e-6)
        XCTAssertEqual(ModelPricing.cost(model: "claude-haiku-4-5-20251001", input: 1_000_000, output: 0, cacheWrite: 0, cacheRead: 0), 1.0, accuracy: 1e-6)
        XCTAssertEqual(ModelPricing.cost(model: "claude-fable-5", input: 1_000_000, output: 1_000_000, cacheWrite: 1_000_000, cacheRead: 1_000_000), 73.5, accuracy: 1e-6)
        // Fable 5.1 keeps Fable 5 base rates but cuts cache reads to $0.25/MTok.
        XCTAssertEqual(ModelPricing.rate(for: "claude-fable-5-1"), .perMillion(10, 50, 12.5, 0.25))
        XCTAssertEqual(
            ModelPricing.cost(model: "claude-fable-5-1", input: 0, output: 0, cacheWrite: 0, cacheRead: 1_000_000),
            0.25, accuracy: 1e-6
        )
        // Unknown model names must not borrow family prices.
        XCTAssertEqual(ModelPricing.cost(model: "claude-opus-4-99", input: 1_000_000, output: 0, cacheWrite: 0, cacheRead: 0), 0, accuracy: 1e-6)
        XCTAssertEqual(ModelPricing.cost(model: "claude-fable-6", input: 1_000_000, output: 0, cacheWrite: 0, cacheRead: 0), 0, accuracy: 1e-6)
        // The Claude 5 family is the current generation and must carry exact rows: this
        // assertion previously pinned `claude-opus-5` to `.zero`, which locked the blank cost
        // row in as intended behaviour.
        XCTAssertEqual(ModelPricing.rate(for: "claude-opus-5"), .perMillion(5, 25, 6.25, 0.5))
        XCTAssertEqual(ModelPricing.rate(for: "claude-sonnet-5"), .perMillion(2, 10, 2.5, 0.2))
        // An unverified future model remains unpriced.
        XCTAssertEqual(ModelPricing.rate(for: "claude-opus-6"), .zero)
        XCTAssertEqual(ModelPricing.cost(model: "totally-unknown", input: 1_000_000, output: 0, cacheWrite: 0, cacheRead: 0), 0, accuracy: 1e-9)
    }

    // MARK: Claude parsing + dedup (keep-max) + dates

    private func claudeLine(id: String, req: String, model: String, ts: String, i: Int, o: Int, cw: Int, cr: Int) -> String {
        """
        {"type":"assistant","requestId":"\(req)","timestamp":"\(ts)","message":{"id":"\(id)","model":"\(model)","usage":{"input_tokens":\(i),"output_tokens":\(o),"cache_creation_input_tokens":\(cw),"cache_read_input_tokens":\(cr)}}}
        """
    }

    func testClaudeDedupKeepsMaxOutput() {
        let dir = tempDir()
        let ts = "2026-06-30T10:00:00.000Z"
        // The same (id, req) streamed twice: output 5 then 200. cacheRead stays 1000.
        write([
            claudeLine(id: "A", req: "R1", model: "claude-opus-4-8", ts: ts, i: 100, o: 5, cw: 0, cr: 1000),
            claudeLine(id: "A", req: "R1", model: "claude-opus-4-8", ts: ts, i: 100, o: 200, cw: 0, cr: 1000),
            claudeLine(id: "B", req: "R2", model: "claude-sonnet-4-6", ts: ts, i: 50, o: 10, cw: 0, cr: 0),
        ], to: dir, sub: "proj/sub")

        let entries = LocalUsageReader.claudeEntries(modifiedSince: .distantPast, root: dir)
        XCTAssertEqual(entries.count, 2)   // A(dedup), B
        let a = entries.first { $0.id.hasPrefix("A|") }
        XCTAssertEqual(a?.output, 200)     // keep-max: the completed output
        XCTAssertEqual(a?.cacheRead, 1000)
    }

    func testClaudeDailyAndCost() {
        let dir = tempDir()
        let ts = "2026-06-30T10:00:00.000Z"
        let day = LocalUsageReader.localDayFormatter().string(from: ISO8601Parser.date(from: ts)!)
        write([
            claudeLine(id: "A", req: "R1", model: "claude-opus-4-8", ts: ts, i: 1_000_000, o: 0, cw: 0, cr: 0),
        ], to: dir, sub: "p")
        let entries = LocalUsageReader.claudeEntries(modifiedSince: .distantPast, root: dir)
        let d = LocalUsageReader.daily(entries: entries, localDay: day)
        XCTAssertEqual(d?.totalTokens, 1_000_000)
        XCTAssertEqual(d?.totalCost ?? 0, 5.0, accuracy: 1e-6)   // opus input 5/Mtok
        XCTAssertNil(LocalUsageReader.daily(entries: entries, localDay: "2000-01-01"))
    }

    // MARK: Claude scan roots (CLI default + CLAUDE_CONFIG_DIR + Claude Desktop embedded sessions)

    /// The Desktop session store nests several UUID levels, as in `<store>/<uuid>/<uuid>/local_<uuid>/.claude/projects`,
    /// so a fixed path cannot find it. Also `.claude` is **hidden**, so a walk using `skipsHiddenFiles`
    /// finds nothing: this test exercises exactly that branch.
    func testEmbeddedRootsFindHiddenClaudeProjectsDirs() {
        let base = tempDir()
        let session = base.appendingPathComponent("2eb6d133/a3a236da/local_35a9f8a7")
        let projects = session.appendingPathComponent(".claude/projects")
        try? FileManager.default.createDirectory(at: projects, withIntermediateDirectories: true)
        // Audit logs and uploads of the same session are not usage logs, so they are not root candidates.
        try? FileManager.default.createDirectory(
            at: session.appendingPathComponent("uploads"), withIntermediateDirectories: true)

        let found = LocalUsageReader.embeddedClaudeProjectRoots(under: base)
        XCTAssertEqual(found.map(\.standardizedFileURL.path), [projects.standardizedFileURL.path])
    }

    func testEmbeddedRootsIgnoreMissingBaseAndDepthLimit() {
        XCTAssertEqual(
            LocalUsageReader.embeddedClaudeProjectRoots(
                under: URL(fileURLWithPath: "/nonexistent-\(UUID().uuidString)")).count, 0)

        let base = tempDir()
        let deep = base.appendingPathComponent("a/b/c/d/e/f/g/.claude/projects")
        try? FileManager.default.createDirectory(at: deep, withIntermediateDirectories: true)
        XCTAssertEqual(LocalUsageReader.embeddedClaudeProjectRoots(under: base, maxDepth: 4).count, 0)
    }

    /// The real Desktop layout (`<uuid>/<uuid>/local_<uuid>/.claude/projects`) is **depth 5** from the base.
    /// If the default `maxDepth` sat right on that edge, one more level of nesting in Desktop would silently yield zero results.
    /// This test pins both the real edge and some headroom.
    func testEmbeddedRootsDepthBoundaryMatchesRealLayoutWithHeadroom() {
        let base = tempDir()
        let real = base.appendingPathComponent("2eb6d133/a3a236da/local_35a9f8a7/.claude/projects")
        try? FileManager.default.createDirectory(at: real, withIntermediateDirectories: true)

        XCTAssertEqual(LocalUsageReader.embeddedClaudeProjectRoots(under: base, maxDepth: 4).count, 0,
                       "a depth 5 layout must not be found with maxDepth 4 (edge check)")
        XCTAssertEqual(LocalUsageReader.embeddedClaudeProjectRoots(under: base, maxDepth: 5).count, 1)
        // The default must leave headroom for future nesting.
        XCTAssertEqual(LocalUsageReader.embeddedClaudeProjectRoots(under: base).count, 1)

        // A repository under the session working directory (depth 7) must also be found with the default: this shape appears
        // when a Desktop session clones and works in it. It sets the real lower bound of the default depth.
        let nested = base.appendingPathComponent("2eb6d133/a3a236da/local_35a9f8a7/outputs/myrepo/.claude/projects")
        try? FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
        XCTAssertEqual(LocalUsageReader.embeddedClaudeProjectRoots(under: base).count, 2)
        XCTAssertEqual(LocalUsageReader.embeddedClaudeProjectRoots(under: base, maxDepth: 6).count, 1,
                       "depth 6 would miss a repository under the working directory (basis for the lower bound)")
    }

    /// Limiting depth alone does not bound breadth: a session sandbox holding a workspace can walk tens of thousands of entries.
    func testEmbeddedRootsDoNotDescendIntoBulkDirectories() {
        let base = tempDir()
        let session = base.appendingPathComponent("s1/s2/local_x")
        try? FileManager.default.createDirectory(
            at: session.appendingPathComponent(".claude/projects"), withIntermediateDirectories: true)
        // A .claude/projects shape inside node_modules is not followed (pruning check).
        try? FileManager.default.createDirectory(
            at: session.appendingPathComponent("node_modules/pkg/.claude/projects"),
            withIntermediateDirectories: true)

        let found = LocalUsageReader.embeddedClaudeProjectRoots(under: base)
        XCTAssertEqual(found.count, 1)
        XCTAssertFalse(found[0].path.contains("node_modules"))
    }

    /// Name-based pruning cuts everything under one *ancestor* name. If `uploads` and `outputs`, which exist in real session layouts,
    /// or common project names such as `build` and `target` were in the list, legitimate Claude sessions run inside them
    /// would vanish entirely: the "silent zero results" this change was meant to remove.
    /// The previous test only checked the *positive* direction of pruning, so it let this regression through.
    func testEmbeddedRootsFindRootsUnderWorkDirectoryNames() {
        let base = tempDir()
        let session = base.appendingPathComponent("u1/u2/local_x")
        for work in ["outputs/myrepo", "uploads/repo2", "build", "target"] {
            try? FileManager.default.createDirectory(
                at: session.appendingPathComponent("\(work)/.claude/projects"),
                withIntermediateDirectories: true)
        }
        let found = LocalUsageReader.embeddedClaudeProjectRoots(under: base).map(\.path)
        for work in ["outputs", "uploads", "build", "target"] {
            XCTAssertTrue(found.contains { $0.contains("/\(work)/") || $0.contains("/\(work)/.claude") },
                          "a legitimate root under \(work) was pruned")
        }
    }

    /// `CLAUDE_CONFIG_DIR` parsing: comma split, whitespace trim, empty pieces ignored, tilde expansion.
    func testConfigDirParsingHandlesCommasWhitespaceAndTilde() {
        let home = URL(fileURLWithPath: "/Users/testhome")
        let roots = LocalUsageReader.computeClaudeProjectRoots(
            configDirValue: " /a/one , ,~/two ", home: home).map(\.path)

        XCTAssertTrue(roots.contains("/a/one/projects"))
        XCTAssertTrue(roots.contains(NSString(string: "~/two").expandingTildeInPath + "/projects"))
        XCTAssertFalse(roots.contains { $0 == "/projects" })          // an empty piece does not leak in as a root
        XCTAssertTrue(roots.contains("/Users/testhome/.claude/projects"))
        XCTAssertTrue(roots.contains("/Users/testhome/.config/claude/projects"))
        // Without a value only the CLI default location remains.
        let none = LocalUsageReader.computeClaudeProjectRoots(configDirValue: nil, home: home).map(\.path)
        XCTAssertFalse(none.contains { $0.hasPrefix("/a/one") })
    }

    /// Pointing at the same tree twice through a symlink must scan it once (totals are protected by dedup, the cost is not).
    func testNormalizedRootsFoldSymlinkedDuplicates() {
        let base = tempDir()
        let real = base.appendingPathComponent("real/projects")
        try? FileManager.default.createDirectory(at: real, withIntermediateDirectories: true)
        let link = base.appendingPathComponent("linked")
        try? FileManager.default.createSymbolicLink(at: link, withDestinationURL: base.appendingPathComponent("real"))

        let folded = LocalUsageReader.normalizedRoots([real, link.appendingPathComponent("projects")])
        XCTAssertEqual(folded.count, 1, "roots duplicated through a symlink must be folded")
    }

    /// A `CLAUDE_CONFIG_DIR=~/.claude` that overlaps the default root would scan the same tree twice.
    /// Global dedup fixes the totals, but the scan cost doubles, so roots must be folded at the root stage.
    func testNormalizedRootsDropsDuplicatesAndNestedRootsKeepingOrder() {
        let roots = [
            URL(fileURLWithPath: "/Users/x/.claude/projects"),
            URL(fileURLWithPath: "/Users/x/.config/claude/projects"),
            URL(fileURLWithPath: "/Users/x/.claude/projects"),           // exact duplicate
            URL(fileURLWithPath: "/Users/x/.claude/projects/sub"),       // nested
            URL(fileURLWithPath: "/Users/x/.claude/projects-other"),     // same prefix only: must remain
        ]
        XCTAssertEqual(LocalUsageReader.normalizedRoots(roots).map(\.path), [
            "/Users/x/.claude/projects",
            "/Users/x/.config/claude/projects",
            "/Users/x/.claude/projects-other",
        ])
    }

    /// With several roots they are summed, but a turn copied into two roots (Desktop sharing a CLI session)
    /// is counted once by the global `(message.id, requestId)` dedup.
    func testMultipleRootsSumButShareGlobalDedup() {
        let cli = tempDir(), desktop = tempDir()
        let ts = "2026-06-30T10:00:00.000Z"
        write([claudeLine(id: "A", req: "R1", model: "claude-opus-4-8", ts: ts, i: 100, o: 10, cw: 0, cr: 0)],
              to: cli, sub: "p")
        write([
            claudeLine(id: "A", req: "R1", model: "claude-opus-4-8", ts: ts, i: 100, o: 10, cw: 0, cr: 0),
            claudeLine(id: "B", req: "R2", model: "claude-opus-4-8", ts: ts, i: 7, o: 3, cw: 0, cr: 0),
        ], to: desktop, sub: "p")

        let entries = LocalUsageReader.claudeEntries(modifiedSince: .distantPast, roots: [cli, desktop])
        XCTAssertEqual(entries.count, 2)                                  // A only once
        XCTAssertEqual(entries.reduce(0) { $0 + $1.total }, 110 + 10)

        // Control: without the Desktop root, B disappears, which proves this test really exercises several roots.
        XCTAssertEqual(LocalUsageReader.claudeEntries(modifiedSince: .distantPast, roots: [cli]).count, 1)
    }

    /// The default root list always contains the CLI default location, without duplicates (configuration-mistake guard).
    /// Using `claudeProjectRoots` directly would spawn a login shell, run the developer's `.zshrc`, and make the result
    /// depend on that machine's `CLAUDE_CONFIG_DIR`. Unit tests judge through the hermetic seam instead.
    func testDefaultRootsContainCLIPathAndAreUnique() {
        let home = URL(fileURLWithPath: "/Users/testhome")
        let roots = LocalUsageReader.computeClaudeProjectRoots(configDirValue: nil, home: home).map(\.path)
        XCTAssertTrue(roots.contains(home.appendingPathComponent(
            LocalUsageReader.defaultRelativeProjectsPath).path))
        XCTAssertEqual(Set(roots).count, roots.count)
    }

    /// The CLI default location must share one constant between `claudeProjectsDir` and the root list
    /// (with separate literals on each side, a change to only one would go unnoticed).
    func testDefaultProjectsPathHasSingleSource() {
        XCTAssertTrue(LocalUsageReader.claudeProjectsDir.path
            .hasSuffix("/" + LocalUsageReader.defaultRelativeProjectsPath))
    }

    // MARK: Codex parsing (input=total−cached, cacheRead=cached, output, cacheWrite=0)

    private func codexLine(ts: String, input: Int = 1_000, cached: Int = 200,
                           output: Int = 50, reasoning: Int = 10, cacheWrite: Int = 0) -> String {
        return """
        {"type":"event_msg","timestamp":"\(ts)","payload":{"type":"token_count","info":{"last_token_usage":{"input_tokens":\(input),"cached_input_tokens":\(cached),"cache_write_input_tokens":\(cacheWrite),"output_tokens":\(output),"reasoning_output_tokens":\(reasoning),"total_tokens":\(input + output)}}}}
        """
    }

    private func codexSessionMeta(id: String, ts: String) -> String {
        """
        {"type":"session_meta","timestamp":"\(ts)","payload":{"id":"\(id)","session_id":"\(id)"}}
        """
    }

    private func codexStateLine(
        ts: String,
        cumulativeInput: Int,
        cumulativeCached: Int = 0,
        cumulativeOutput: Int,
        cumulativeReasoning: Int = 0,
        lastInput: Int,
        lastCached: Int = 0,
        lastOutput: Int,
        lastReasoning: Int = 0,
        lastTotal: Int? = nil,
        cacheWrite: Int? = nil
    ) -> String {
        let cumulativeTotal = cumulativeInput + cumulativeOutput
        let reportedLastTotal = lastTotal ?? (lastInput + lastOutput)
        // Older CLIs never write this key at all: when nil, drop the key itself to reproduce that shape.
        let cacheWriteField = cacheWrite.map { ",\"cache_write_input_tokens\":\($0)" } ?? ""
        return """
        {"type":"event_msg","timestamp":"\(ts)","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":\(cumulativeInput),"cached_input_tokens":\(cumulativeCached)\(cacheWriteField),"output_tokens":\(cumulativeOutput),"reasoning_output_tokens":\(cumulativeReasoning),"total_tokens":\(cumulativeTotal)},"last_token_usage":{"input_tokens":\(lastInput),"cached_input_tokens":\(lastCached)\(cacheWriteField),"output_tokens":\(lastOutput),"reasoning_output_tokens":\(lastReasoning),"total_tokens":\(reportedLastTotal)}}}}
        """
    }

    private func forkedSessionMeta(ts: String) -> String {
        """
        {"type":"session_meta","timestamp":"\(ts)","payload":{"id":"child","forked_from_id":"parent","parent_thread_id":"parent","thread_source":"user"}}
        """
    }

    private func forkedSessionMeta(id: String, parentID: String, ts: String) -> String {
        """
        {"type":"session_meta","timestamp":"\(ts)","payload":{"id":"\(id)","session_id":"\(parentID)","forked_from_id":"\(parentID)","parent_thread_id":"\(parentID)","thread_source":"subagent"}}
        """
    }

    func testCodexParsing() {
        let dir = tempDir()
        let line = codexLine(ts: "2026-06-30T11:00:00.000Z")
        write([line], to: dir, name: "rollout-x.jsonl", sub: "2026/06/30")
        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)
        XCTAssertEqual(entries.count, 1)
        let e = entries[0]
        XCTAssertEqual(e.input, 800)       // 1000 - 200
        XCTAssertEqual(e.cacheRead, 200)
        XCTAssertEqual(e.output, 50)
        XCTAssertEqual(e.cacheWrite, 0)
    }

    func testCodexNonForkResolverPreservesParsedEntriesExceptCanonicalIDs() {
        let dir = tempDir()
        write([
            codexSessionMeta(id: "session-a", ts: "2026-07-29T01:00:00.000Z"),
            codexStateLine(
                ts: "2026-07-29T01:00:01.000Z",
                cumulativeInput: 100, cumulativeCached: 20, cumulativeOutput: 10,
                lastInput: 100, lastCached: 20, lastOutput: 10),
            codexStateLine(
                ts: "2026-07-29T01:00:02.000Z",
                cumulativeInput: 300, cumulativeCached: 120, cumulativeOutput: 30,
                lastInput: 200, lastCached: 100, lastOutput: 20),
            codexStateLine(
                ts: "2026-07-29T01:00:03.000Z",
                cumulativeInput: 450, cumulativeCached: 170, cumulativeOutput: 45,
                lastInput: 150, lastCached: 50, lastOutput: 15),
        ], to: dir, name: "rollout.jsonl")
        let file = dir.appendingPathComponent("rollout.jsonl")
        let rollout = LocalUsageReader.parseCodexRollout(
            file,
            fmt: LocalUsageReader.localDayFormatter()
        )
        let parsed = rollout.events.map(\.entry)
        XCTAssertEqual(parsed.count, 3)

        let resolved = LocalUsageReader.resolveCodexRollouts(
            [rollout],
            includedPaths: [rollout.path]
        )

        XCTAssertEqual(resolved.count, parsed.count)
        for (before, after) in zip(parsed, resolved) {
            XCTAssertNotEqual(after.id, before.id)
            XCTAssertTrue(after.id.hasPrefix("codex|session-a|0|"))
            XCTAssertEqual(after.date, before.date)
            XCTAssertEqual(after.localDay, before.localDay)
            XCTAssertEqual(after.model, before.model)
            XCTAssertEqual(after.input, before.input)
            XCTAssertEqual(after.output, before.output)
            XCTAssertEqual(after.cacheWrite, before.cacheWrite)
            XCTAssertEqual(after.cacheRead, before.cacheRead)
            XCTAssertEqual(after.explicitCost, before.explicitCost)
        }
    }

    func testCodexDropsConsecutiveSameStateRerecordsAndMatchesCumulativeTotal() {
        let dir = tempDir()
        write([
            codexSessionMeta(id: "session-a", ts: "2026-07-29T01:00:00.000Z"),
            codexStateLine(
                ts: "2026-07-29T01:00:01.000Z",
                cumulativeInput: 100, cumulativeCached: 20, cumulativeOutput: 10,
                lastInput: 100, lastCached: 20, lastOutput: 10),
            // A plain rewrite of the same snapshot.
            codexStateLine(
                ts: "2026-07-29T01:00:02.000Z",
                cumulativeInput: 100, cumulativeCached: 20, cumulativeOutput: 10,
                lastInput: 100, lastCached: 20, lastOutput: 10),
            codexStateLine(
                ts: "2026-07-29T01:00:03.000Z",
                cumulativeInput: 300, cumulativeCached: 120, cumulativeOutput: 30,
                lastInput: 200, lastCached: 100, lastOutput: 20),
            // Even if the same session_meta is written again, token_count state continuity is kept.
            codexSessionMeta(id: "session-a", ts: "2026-07-29T01:00:04.000Z"),
            codexStateLine(
                ts: "2026-07-29T01:00:05.000Z",
                cumulativeInput: 300, cumulativeCached: 120, cumulativeOutput: 30,
                lastInput: 200, lastCached: 100, lastOutput: 20),
        ], to: dir)

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.map(\.total), [110, 220])
        XCTAssertEqual(entries.reduce(0) { $0 + $1.total }, 330)
    }

    func testCodexSameScalarTotalsWithDifferentFullVectorsArePreserved() {
        let dir = tempDir()
        write([
            codexSessionMeta(id: "session-a", ts: "2026-07-29T01:00:00.000Z"),
            codexStateLine(
                ts: "2026-07-29T01:00:01.000Z",
                cumulativeInput: 100, cumulativeCached: 20, cumulativeOutput: 10,
                lastInput: 100, lastCached: 20, lastOutput: 10),
            // Cumulative/last totals are both 110, but the input/cache/output breakdown differs.
            codexStateLine(
                ts: "2026-07-29T01:00:02.000Z",
                cumulativeInput: 90, cumulativeCached: 10, cumulativeOutput: 20,
                lastInput: 90, lastCached: 10, lastOutput: 20),
        ], to: dir)

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.count, 2)
        XCTAssertEqual(entries.map(\.total), [110, 110])
    }

    func testCodexUnchangedCumulativeWithDifferentLastVectorIsPreserved() {
        let dir = tempDir()
        write([
            codexSessionMeta(id: "session-a", ts: "2026-07-29T01:00:00.000Z"),
            codexStateLine(
                ts: "2026-07-29T01:00:01.000Z",
                cumulativeInput: 100, cumulativeOutput: 10,
                lastInput: 100, lastOutput: 10),
            // Real fork post-replay shape (Fixtures/CodexFork/child.jsonl L11): cumulative
            // unchanged, last components all 0, only last.total_tokens set. Keep the event for
            // fingerprint uniqueness, but do NOT count those tokens: they are not in Codex's
            // cumulative growth (it must not be inflated into 6_742).
            codexStateLine(
                ts: "2026-07-29T01:00:02.000Z",
                cumulativeInput: 100, cumulativeOutput: 10,
                lastInput: 0, lastOutput: 0, lastTotal: 6_742),
        ], to: dir)

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.map(\.total), [110, 0])
    }

    /// Some Codex turns leave every last_* component at 0 while `total_tokens` is set.
    /// When that total is the whole session total, it is real usage and must not silently vanish.
    func testCodexTotalOnlyLastUsageCountsWhenItMatchesSessionTotal() {
        let dir = tempDir()
        // cumulative.total == last.total with every component field at 0 (as reported).
        let line = #"{"type":"event_msg","timestamp":"2026-09-04T01:29:58.417Z","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":0,"cached_input_tokens":0,"output_tokens":0,"reasoning_output_tokens":0,"total_tokens":51293},"last_token_usage":{"input_tokens":0,"cached_input_tokens":0,"cache_write_input_tokens":0,"output_tokens":0,"reasoning_output_tokens":0,"total_tokens":51293}}}}"#
        write([
            codexSessionMeta(id: "solo", ts: "2026-09-04T01:29:58.000Z"),
            line,
        ], to: dir)

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.map(\.total), [51_293])
        XCTAssertEqual(entries.first?.input, 51_293)
        XCTAssertEqual(entries.first?.output, 0)
        XCTAssertEqual(entries.first?.cacheRead, 0)
    }

    /// Events that omit `total_token_usage` entirely still expose `last.total_tokens`.
    func testCodexTotalOnlyLastUsageCountsWhenCumulativeIsAbsent() {
        let dir = tempDir()
        let line = #"{"type":"event_msg","timestamp":"2026-09-04T01:29:58.417Z","payload":{"type":"token_count","info":{"last_token_usage":{"input_tokens":0,"cached_input_tokens":0,"cache_write_input_tokens":0,"output_tokens":0,"reasoning_output_tokens":0,"total_tokens":51293}}}}"#
        write([
            codexSessionMeta(id: "solo", ts: "2026-09-04T01:29:58.000Z"),
            line,
        ], to: dir)

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.map(\.total), [51_293])
    }

    /// A mid-session turn whose last breakdown is empty but cumulative.total advanced.
    func testCodexTotalOnlyLastUsageCountsWhenCumulativeGrew() {
        let dir = tempDir()
        let first = #"{"type":"event_msg","timestamp":"2026-09-04T01:00:00.000Z","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":1000,"cached_input_tokens":0,"output_tokens":100,"reasoning_output_tokens":0,"total_tokens":1100},"last_token_usage":{"input_tokens":1000,"cached_input_tokens":0,"output_tokens":100,"reasoning_output_tokens":0,"total_tokens":1100}}}}"#
        let second = #"{"type":"event_msg","timestamp":"2026-09-04T01:01:00.000Z","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":1000,"cached_input_tokens":0,"output_tokens":100,"reasoning_output_tokens":0,"total_tokens":6100},"last_token_usage":{"input_tokens":0,"cached_input_tokens":0,"output_tokens":0,"reasoning_output_tokens":0,"total_tokens":5000}}}}"#
        write([
            codexSessionMeta(id: "grow", ts: "2026-09-04T00:59:00.000Z"),
            first,
            second,
        ], to: dir)

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.map(\.total), [1_100, 5_000])
    }

    func testCodexSessionChangeResetsSameStateComparison() {
        let dir = tempDir()
        let stateA = codexStateLine(
            ts: "2026-07-29T01:00:01.000Z",
            cumulativeInput: 100, cumulativeOutput: 10,
            lastInput: 100, lastOutput: 10)
        let stateB = codexStateLine(
            ts: "2026-07-29T01:00:03.000Z",
            cumulativeInput: 100, cumulativeOutput: 10,
            lastInput: 100, lastOutput: 10)
        write([
            codexSessionMeta(id: "session-a", ts: "2026-07-29T01:00:00.000Z"),
            stateA,
            codexSessionMeta(id: "session-b", ts: "2026-07-29T01:00:02.000Z"),
            stateB,
        ], to: dir)

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.map(\.total), [110, 110])
    }

    func testCodexMissingCumulativeUsagePreservesRepeatedRecords() {
        let dir = tempDir()
        write([
            codexSessionMeta(id: "session-a", ts: "2026-07-29T01:00:00.000Z"),
            codexLine(ts: "2026-07-29T01:00:01.000Z"),
            codexLine(ts: "2026-07-29T01:00:02.000Z"),
        ], to: dir)

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.count, 2)
    }

    func testCodexManualForkFallsBackWhenParentUsageStateIsUnavailable() {
        let dir = tempDir()
        write([
            codexSessionMeta(id: "parent", ts: "2026-07-29T01:00:00.000Z"),
            codexLine(ts: "2026-07-29T01:00:00.010Z", output: 50),
            codexLine(ts: "2026-07-29T01:00:00.020Z", output: 51),
        ], to: dir, name: "parent.jsonl")
        write([
            forkedSessionMeta(ts: "2026-07-30T01:00:00.000Z"),
            codexSessionMeta(id: "parent", ts: "2026-07-30T01:00:00.001Z"),
            // An old replay without total_token_usage cannot be structurally compared with the parent, so it falls back to timing.
            codexLine(ts: "2026-07-30T01:00:03.000Z", output: 50),
            codexLine(ts: "2026-07-30T01:00:03.010Z", output: 51),
            codexLine(ts: "2026-07-30T01:00:06.000Z", output: 99),
        ], to: dir, name: "child.jsonl")

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.map(\.output).sorted(), [50, 51, 99])
    }

    /// If the parent is found but diverges from the very first vector (for example a CLI change starts filling `cache_write_input_tokens`),
    /// the overlapping prefix is 0. Treating that as "parent found" would cut nothing and also skip the timing
    /// fallback, which is **worse than not finding the parent**.
    func testCodexManualForkFallsBackWhenFoundParentPrefixDoesNotMatch() {
        let dir = tempDir()
        write([
            codexSessionMeta(id: "parent", ts: "2026-07-29T01:00:00.000Z"),
            codexStateLine(ts: "2026-07-29T01:00:01.000Z",
                           cumulativeInput: 100, cumulativeOutput: 10,
                           lastInput: 100, lastOutput: 10),
            codexStateLine(ts: "2026-07-29T01:00:02.000Z",
                           cumulativeInput: 300, cumulativeOutput: 30,
                           lastInput: 200, lastOutput: 20),
        ], to: dir, name: "parent.jsonl")
        write([
            forkedSessionMeta(ts: "2026-07-30T01:00:00.000Z"),
            codexSessionMeta(id: "parent", ts: "2026-07-30T01:00:00.001Z"),
            // Replays the same two turns as the parent, but the new CLI records cache_write, so the vectors differ.
            codexStateLine(ts: "2026-07-30T01:00:00.010Z",
                           cumulativeInput: 100, cumulativeOutput: 10,
                           lastInput: 100, lastOutput: 10, cacheWrite: 7),
            codexStateLine(ts: "2026-07-30T01:00:00.020Z",
                           cumulativeInput: 300, cumulativeOutput: 30,
                           lastInput: 200, lastOutput: 20, cacheWrite: 7),
            // From here on are the child's own turns (more than 1 second away from the replay burst).
            codexStateLine(ts: "2026-07-30T01:00:03.000Z",
                           cumulativeInput: 1_300, cumulativeOutput: 128,
                           lastInput: 1_000, lastOutput: 98, cacheWrite: 7),
        ], to: dir, name: "child.jsonl")

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.map(\.total).sorted(), [110, 220, 1_098],
                       "two parent turns + one child turn of its own. The replay must be cut by the timing fallback")
    }

    /// Parsing must not trap on abnormally large cumulative values. A trap would leave the file on disk
    /// and kill the app on every launch, so clamping is the safe degradation.
    func testCodexCumulativeUsageClampsOutOfRangeNumber() {
        let dir = tempDir()
        let absurd = """
        {"type":"event_msg","timestamp":"2026-07-30T01:00:01.000Z","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":1e30,"cached_input_tokens":0,"output_tokens":10,"total_tokens":1e30},"last_token_usage":{"input_tokens":100,"cached_input_tokens":0,"output_tokens":10,"total_tokens":110}}}}
        """
        write([
            codexSessionMeta(id: "huge", ts: "2026-07-30T01:00:00.000Z"),
            absurd,
        ], to: dir, name: "rollout-huge.jsonl")

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.map(\.total), [110], "last usage is kept as is, only cumulative is clamped")
    }

    func testCodexForkTrimsReplayBeforeDroppingActualSameStateRerecord() {
        let dir = tempDir()
        write([
            forkedSessionMeta(ts: "2026-07-29T01:00:00.000Z"),
            codexStateLine(
                ts: "2026-07-29T01:00:00.010Z",
                cumulativeInput: 100, cumulativeOutput: 10,
                lastInput: 100, lastOutput: 10),
            codexStateLine(
                ts: "2026-07-29T01:00:03.000Z",
                cumulativeInput: 300, cumulativeOutput: 30,
                lastInput: 200, lastOutput: 20),
            codexStateLine(
                ts: "2026-07-29T01:00:04.000Z",
                cumulativeInput: 300, cumulativeOutput: 30,
                lastInput: 200, lastOutput: 20),
        ], to: dir, name: "rollout-child.jsonl", sub: "child")

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.map(\.total), [220])
    }

    func testCodexForkedRolloutDropsLeadingReplayBurst() {
        let dir = tempDir()
        write([
            forkedSessionMeta(ts: "2026-07-29T01:00:00.000Z"),
            codexLine(ts: "2026-07-29T01:00:00.010Z", output: 50),
            codexLine(ts: "2026-07-29T01:00:00.020Z", output: 51),
            codexLine(ts: "2026-07-29T01:00:03.000Z", output: 52),
        ], to: dir, name: "rollout-child.jsonl", sub: "child")

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].output, 52)
    }

    func testCodexForkDropsReplayBurstThatStartsAfterMetadataDelay() {
        let dir = tempDir()
        write([
            forkedSessionMeta(ts: "2026-07-29T01:00:00.000Z"),
            codexLine(ts: "2026-07-29T01:00:03.000Z", output: 1),
            codexLine(ts: "2026-07-29T01:00:03.010Z", output: 2),
            codexLine(ts: "2026-07-29T01:00:03.020Z", output: 3),
            codexLine(ts: "2026-07-29T01:00:43.000Z", output: 99),
        ], to: dir, name: "rollout-child.jsonl", sub: "child")

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.map(\.output), [99])
    }

    func testCodexForkKeepsRealTurnsAfterReplayBurstWhenTheyAreLessThanTwoSecondsApart() {
        let dir = tempDir()
        write([
            forkedSessionMeta(ts: "2026-07-29T01:00:00.000Z"),
            codexLine(ts: "2026-07-29T01:00:00.010Z", output: 1),
            codexLine(ts: "2026-07-29T01:00:00.020Z", output: 2),
            codexLine(ts: "2026-07-29T01:00:00.030Z", output: 3),
            codexLine(ts: "2026-07-29T01:00:01.530Z", output: 11),
            codexLine(ts: "2026-07-29T01:00:03.030Z", output: 22),
            codexLine(ts: "2026-07-29T01:00:04.530Z", output: 33),
            codexLine(ts: "2026-07-29T01:01:00.000Z", output: 44),
        ], to: dir, name: "rollout-child.jsonl", sub: "child")

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.map(\.output), [11, 22, 33, 44])
    }

    func testCodexForkDetectsMetadataAfterLeadingNonTokenRecord() {
        let dir = tempDir()
        write([
            #"{"type":"turn_context","timestamp":"2026-07-29T01:00:00.000Z","payload":{}}"#,
            forkedSessionMeta(ts: "2026-07-29T01:00:00.001Z"),
            codexLine(ts: "2026-07-29T01:00:00.010Z", output: 1),
            codexLine(ts: "2026-07-29T01:00:03.000Z", output: 99),
        ], to: dir, name: "rollout-child.jsonl", sub: "child")

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.map(\.output), [99])
    }

    // MARK: Codex metadata probe (for parent dependency lookup)

    /// Inflates one `session_meta` line to an arbitrary length (in real files, dynamic_tools and base_instructions make this line grow).
    private func paddedCodexSessionMeta(id: String, totalBytes: Int, tail: String = "") -> String {
        let head = #"{"type":"session_meta","timestamp":"2026-07-29T01:00:00.000Z","payload":{"id":"\#(id)","session_id":"\#(id)","base_instructions":""#
        let close = #""}}"#
        let pad = totalBytes - head.utf8.count - close.utf8.count - tail.utf8.count
        XCTAssertGreaterThan(pad, 0, "padding computed as negative: check the test constants")
        return head + String(repeating: "a", count: max(pad, 0)) + tail + close
    }

    private func writeProbeFile(_ lines: [String]) -> URL {
        let url = tempDir().appendingPathComponent("rollout-probe.jsonl")
        // Like a real rollout, no newline is added to the last line (this also covers the EOF flush path).
        try? lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// The session id must be read even when the first line is longer than the fixed prefix (64KB).
    /// As MCP tools grow, `dynamic_tools` alone exceeds 30KB, so this size is reachable in real use.
    func testCodexProbeReadsSessionIDWhenMetadataLineExceedsChunk() throws {
        let url = writeProbeFile([
            paddedCodexSessionMeta(id: "parent-xl", totalBytes: 200_000),
            codexLine(ts: "2026-07-29T01:00:01.000Z"),
        ])
        let prefix = try XCTUnwrap(FileHandle(forReadingFrom: url).read(upToCount: 64 * 1024))
        XCTAssertFalse(prefix.contains(0x0A),
                       "no complete line may fit in the first 64KB, which is the condition where the fixed-prefix approach fails")

        XCTAssertEqual(LocalUsageReader.codexRolloutSessionID(at: url), "parent-xl")
    }

    /// Even if a 64KB chunk boundary falls in the middle of a multibyte character, lines are decoded whole and the id is obtained.
    /// (Decoding the whole fixed prefix with `String(data:encoding:)` returned nil here.)
    func testCodexProbeDecodesMultibyteStraddlingChunkBoundary() {
        let boundary = 64 * 1024
        // Pad so a 3-byte character starts at byte 65535, putting the boundary (65536) inside the character.
        let meta = paddedCodexSessionMeta(id: "parent-utf8", totalBytes: boundary + 4, tail: "가")
        let bytes = Array(meta.utf8)
        XCTAssertTrue((0x80...0xBF).contains(bytes[boundary]),
                      "if the boundary byte is not a UTF-8 continuation byte, this test cannot catch the regression")
        XCTAssertNil(String(data: Data(bytes[0..<boundary]), encoding: .utf8),
                     "this must be the condition where the fixed-prefix decode fails")

        let url = writeProbeFile([meta, codexLine(ts: "2026-07-29T01:00:01.000Z")])

        XCTAssertEqual(LocalUsageReader.codexRolloutSessionID(at: url), "parent-utf8")
    }

    /// The path that walks completed lines across several chunks: it breaks here if line boundaries disagree with chunk boundaries,
    /// or if the cursor handling that drops the consumed prefix once per chunk goes wrong.
    func testCodexProbeScansManyLinesAcrossChunks() {
        // About 80B per line x 2,000 lines = about 160KB: spans 3 chunks (64KB) and lines cross the boundaries.
        var lines = (0..<2_000).map {
            #"{"type":"response_item","seq":\#($0),"payload":{"text":"filler-filler-filler"}}"#
        }
        lines.append(codexSessionMeta(id: "parent-after-many-lines", ts: "2026-07-29T01:00:00.000Z"))
        let url = writeProbeFile(lines)

        XCTAssertEqual(LocalUsageReader.codexRolloutSessionID(at: url), "parent-after-many-lines")
    }

    /// Beyond the limit it gives up instead of reading forever (guard against corrupt files with neither meta nor token_count).
    func testCodexProbeStopsAtByteLimit() {
        let url = writeProbeFile([paddedCodexSessionMeta(id: "parent-capped", totalBytes: 4_096)])

        XCTAssertNil(LocalUsageReader.codexRolloutSessionID(at: url, byteLimit: 1_024),
                     "nil when no line ends within the limit")
        XCTAssertEqual(LocalUsageReader.codexRolloutSessionID(at: url, byteLimit: 4_096),
                       "parent-capped",
                       "metadata without a newline exactly equal to the limit is handled as a completed last line")
        XCTAssertEqual(LocalUsageReader.codexRolloutSessionID(at: url), "parent-capped",
                       "the same file is read with the default limit (1MiB)")
    }

    /// A corrupt child meta must be skipped without mistaking a later parent meta for the file's own id.
    func testCodexProbeStopsAtInvalidUTF8BeforeSessionMeta() throws {
        let url = tempDir().appendingPathComponent("rollout-invalid-utf8.jsonl")
        var data = Data([0xFF, 0x0A])
        data.append(Data(codexSessionMeta(
            id: "wrong-parent",
            ts: "2026-07-29T01:00:00.001Z"
        ).utf8))
        try data.write(to: url)

        XCTAssertNil(LocalUsageReader.codexRolloutSessionID(at: url))
    }

    /// Keep the existing stop condition: meeting token_count before meta means this file has no usable metadata.
    func testCodexProbeStopsAtTokenCountBeforeSessionMeta() {
        let url = writeProbeFile([
            codexLine(ts: "2026-07-29T01:00:00.000Z"),
            codexSessionMeta(id: "too-late", ts: "2026-07-29T01:00:01.000Z"),
        ])

        XCTAssertNil(LocalUsageReader.codexRolloutSessionID(at: url))
    }

    /// Meta is found even when it is not the first line (leading non-token records), and files not ending in a newline are handled.
    func testCodexProbeFindsMetadataAfterLeadingNonTokenRecord() {
        let url = writeProbeFile([
            #"{"type":"turn_context","timestamp":"2026-07-29T01:00:00.000Z","payload":{}}"#,
            codexSessionMeta(id: "parent-late", ts: "2026-07-29T01:00:00.001Z"),
        ])

        XCTAssertEqual(LocalUsageReader.codexRolloutSessionID(at: url), "parent-late")
    }

    func testCodexManualForkFixtureKeepsOnlyPostReplayUsage() throws {
        let child = try copyCodexForkFixture("child", to: tempDir())
        let entries = LocalUsageReader.parseCodexFile(child, fmt: LocalUsageReader.localDayFormatter())

        // A real `codex fork` file: after the child meta (forked_from_id only), the parent meta and
        // 8 parent token_counts are re-inserted. Later zero-token events are kept and only new turns are counted.
        XCTAssertEqual(entries.map(\.total), [0, 28_138])
    }

    func testCodexManualForkFixtureKeepsParentAndChildUsageOnTheirOwnDays() throws {
        let dir = tempDir()
        let parent = try copyCodexForkFixture("parent", to: dir)
        _ = try copyCodexForkFixture("child", to: dir)
        let fmt = LocalUsageReader.localDayFormatter()
        let parentEntries = LocalUsageReader.parseCodexFile(parent, fmt: fmt)
        let parentDay = try XCTUnwrap(parentEntries.first?.localDay)
        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)
        let childDay = try XCTUnwrap(entries.first { $0.total == 28_138 }?.localDay)

        XCTAssertEqual(LocalUsageReader.daily(entries: entries, localDay: parentDay)?.totalTokens, 312_814)
        XCTAssertEqual(LocalUsageReader.daily(entries: entries, localDay: childDay)?.totalTokens, 28_138)
        XCTAssertEqual(
            LocalUsageReader.period(entries: entries, periodKey: "fixture", fromDay: parentDay, toDay: childDay).totalTokens,
            340_952
        )
        XCTAssertEqual(Set(entries.map(\.id)).count, entries.count)
    }

    func testCodexSiblingForkFixturesKeepIndependentPostReplayUsage() throws {
        let dir = tempDir()
        _ = try copyCodexForkFixture("parent", to: dir)
        _ = try copyCodexForkFixture("child", to: dir)
        _ = try copyCodexForkFixture("sibling", to: dir)

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        let forkTotals = entries.map(\.total).filter { $0 == 28_138 || $0 == 28_263 }
        XCTAssertEqual(forkTotals.sorted(), [28_138, 28_263])
        XCTAssertEqual(entries.reduce(0) { $0 + $1.total }, 369_215)
    }

    func testCodexSubagentFixturesKeepAllOwnUsageWithoutReplayPrefix() throws {
        let fixtures: [(parent: String, child: String, totals: [Int], combined: Int, childID: String)] = [
            (
                "parent", "child",
                [22_992, 23_043, 23_062, 23_219, 23_291],
                115_607,
                "00000000-0000-7000-8000-000000000002"
            ),
            (
                "parent-v145", "child-v145",
                [20_863, 21_175, 21_365, 21_458, 21_722],
                106_583,
                "00000000-0000-7000-8000-000000000146"
            ),
        ]

        for fixture in fixtures {
            let dir = tempDir()
            _ = try copyCodexSubagentFixture(fixture.parent, to: dir)
            _ = try copyCodexSubagentFixture(fixture.child, to: dir)

            let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

            XCTAssertEqual(entries.map(\.total).sorted(), fixture.totals, fixture.child)
            XCTAssertEqual(entries.reduce(0) { $0 + $1.total }, fixture.combined, fixture.child)
            XCTAssertEqual(
                entries.filter { $0.id.hasPrefix("codex|\(fixture.childID)|") }.count,
                2,
                fixture.child
            )
        }
    }

    func testCodexSubagentChildFixturesKeepFirstTurnWhenParentIsMissing() throws {
        let fixtures: [(name: String, childID: String, parentID: String, totals: [Int])] = [
            (
                "child",
                "00000000-0000-7000-8000-000000000002",
                "00000000-0000-7000-8000-000000000001",
                [23_062, 23_291]
            ),
            (
                "child-v145",
                "00000000-0000-7000-8000-000000000146",
                "00000000-0000-7000-8000-000000000145",
                [21_458, 21_722]
            ),
        ]

        for fixture in fixtures {
            let child = try copyCodexSubagentFixture(fixture.name, to: tempDir())
            let rollout = LocalUsageReader.parseCodexRollout(
                child,
                fmt: LocalUsageReader.localDayFormatter()
            )
            let entries = LocalUsageReader.parseCodexFile(
                child,
                fmt: LocalUsageReader.localDayFormatter()
            )

            XCTAssertEqual(rollout.sessionID, fixture.childID, fixture.name)
            XCTAssertEqual(rollout.parentSessionID, fixture.parentID, fixture.name)
            XCTAssertTrue(rollout.isSubagent, fixture.name)
            XCTAssertEqual(entries.map(\.total), fixture.totals, fixture.name)
            XCTAssertTrue(
                entries.allSatisfy { $0.id.hasPrefix("codex|\(fixture.childID)|") },
                fixture.name
            )
        }
    }

    func testCodexForkOfForkReusesResolvedAncestorHistory() {
        let dir = tempDir()
        let first = codexStateLine(
            ts: "2026-07-30T01:00:01.000Z",
            cumulativeInput: 100, cumulativeOutput: 10,
            lastInput: 100, lastOutput: 10)
        let second = codexStateLine(
            ts: "2026-07-30T01:00:02.000Z",
            cumulativeInput: 200, cumulativeOutput: 20,
            lastInput: 100, lastOutput: 10)
        let third = codexStateLine(
            ts: "2026-07-30T01:00:03.000Z",
            cumulativeInput: 300, cumulativeOutput: 30,
            lastInput: 100, lastOutput: 10)
        let fourth = codexStateLine(
            ts: "2026-07-30T01:00:04.000Z",
            cumulativeInput: 400, cumulativeOutput: 40,
            lastInput: 100, lastOutput: 10)

        write([
            codexSessionMeta(id: "root", ts: "2026-07-30T01:00:00.000Z"),
            first, second,
        ], to: dir, name: "root.jsonl")
        write([
            forkedSessionMeta(id: "child", parentID: "root", ts: "2026-07-30T02:00:00.000Z"),
            codexSessionMeta(id: "root", ts: "2026-07-30T02:00:00.001Z"),
            first, second, third,
        ], to: dir, name: "child.jsonl")
        write([
            forkedSessionMeta(id: "grandchild", parentID: "child", ts: "2026-07-30T03:00:00.000Z"),
            codexSessionMeta(id: "child", ts: "2026-07-30T03:00:00.001Z"),
            first, second, third, fourth,
        ], to: dir, name: "grandchild.jsonl")

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.map(\.total), [110, 110, 110, 110])
        XCTAssertEqual(entries.filter { $0.id.hasPrefix("codex|root|") }.count, 2)
        XCTAssertEqual(entries.filter { $0.id.hasPrefix("codex|child|") }.count, 1)
        XCTAssertEqual(entries.filter { $0.id.hasPrefix("codex|grandchild|") }.count, 1)
    }

    func testCodexSiblingForksWithIdenticalOwnUsageKeepDistinctIDs() {
        let dir = tempDir()
        let replay = codexStateLine(
            ts: "2026-07-30T01:00:01.000Z",
            cumulativeInput: 100, cumulativeOutput: 10,
            lastInput: 100, lastOutput: 10)
        let own = codexStateLine(
            ts: "2026-07-30T02:00:01.000Z",
            cumulativeInput: 200, cumulativeOutput: 20,
            lastInput: 100, lastOutput: 10)
        write([
            codexSessionMeta(id: "root", ts: "2026-07-30T01:00:00.000Z"),
            replay,
        ], to: dir, name: "root.jsonl")
        for childID in ["left", "right"] {
            write([
                forkedSessionMeta(id: childID, parentID: "root", ts: "2026-07-30T02:00:00.000Z"),
                codexSessionMeta(id: "root", ts: "2026-07-30T02:00:00.001Z"),
                replay, own,
            ], to: dir, name: "\(childID).jsonl")
        }

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.count, 3)
        XCTAssertEqual(Set(entries.map(\.id)).count, 3)
        XCTAssertEqual(entries.filter { $0.id.hasPrefix("codex|left|") }.count, 1)
        XCTAssertEqual(entries.filter { $0.id.hasPrefix("codex|right|") }.count, 1)
    }

    func testCodexCumulativeResetStartsNewCanonicalEpoch() {
        let dir = tempDir()
        write([
            codexSessionMeta(id: "session-a", ts: "2026-07-30T01:00:00.000Z"),
            codexStateLine(
                ts: "2026-07-30T01:00:01.000Z",
                cumulativeInput: 100, cumulativeOutput: 10,
                lastInput: 100, lastOutput: 10),
            codexStateLine(
                ts: "2026-07-30T01:00:02.000Z",
                cumulativeInput: 10, cumulativeOutput: 1,
                lastInput: 10, lastOutput: 1),
        ], to: dir)

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.count, 2)
        XCTAssertTrue(entries[0].id.hasPrefix("codex|session-a|0|"))
        XCTAssertTrue(entries[1].id.hasPrefix("codex|session-a|1|"))
    }

    func testCodexCanonicalIDCollapsesSameSessionStateAcrossFilesKeepingEarliestDate() {
        let dir = tempDir()
        for (name, timestamp) in [
            ("later.jsonl", "2026-07-30T02:00:00.000Z"),
            ("earlier.jsonl", "2026-07-30T01:00:00.000Z"),
        ] {
            write([
                codexSessionMeta(id: "session-a", ts: timestamp),
                codexStateLine(
                    ts: timestamp,
                    cumulativeInput: 100, cumulativeOutput: 10,
                    lastInput: 100, lastOutput: 10),
            ], to: dir, name: name)
        }

        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)

        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].date, ISO8601Parser.date(from: "2026-07-30T01:00:00.000Z"))
    }

    // MARK: Period aggregation + active block

    func testPeriodAndActiveBlock() {
        // Pin to local noon: with Date(), a run just after midnight pushes now minus 30 minutes into the previous day,
        // outside the period(today, today) range, which made the test flaky (time-dependent, failing only within 30 minutes of midnight).
        let now = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date()) ?? Date()
        let recent = now.addingTimeInterval(-30 * 60)   // 30 minutes ago (same day)
        let old = now.addingTimeInterval(-10 * 3600)    // 10 hours ago (outside the block, same day)
        let fmt = LocalUsageReader.localDayFormatter()
        func entry(_ date: Date, _ tok: Int) -> LocalUsageReader.Entry {
            LocalUsageReader.Entry(id: UUID().uuidString, date: date, localDay: fmt.string(from: date),
                                   model: "claude-opus-4-8", input: tok, output: 0, cacheWrite: 0, cacheRead: 0)
        }
        let entries = [entry(recent, 600_000), entry(old, 999)]
        let block = LocalUsageReader.activeBlock(entries: entries, now: now)
        XCTAssertEqual(block?.totalTokens, 600_000)        // only items inside the 5h window
        XCTAssertEqual(block?.isActive, true)
        XCTAssertGreaterThan(block?.tokensPerMinute ?? 0, 0)
        // period: today's range
        let today = fmt.string(from: now)
        let p = LocalUsageReader.period(entries: entries, periodKey: "w", fromDay: today, toDay: today)
        // recent is today, old may be the same day too (10h ago), so at least recent is included
        XCTAssertGreaterThanOrEqual(p.totalTokens, 600_000)
    }

    /// Claude writes parser-valid `<synthetic>` assistant rows with every usage field set to zero.
    /// They are metadata, not evidence that the provider is active, so they must not create the
    /// active-block carrier snapshot that makes a zero-usage Claude Code tab appear.
    func testActiveBlockIgnoresZeroTokenSyntheticEntries() {
        let now = Date()
        let synthetic = LocalUsageReader.Entry(
            id: "synthetic", date: now.addingTimeInterval(-120),
            localDay: LocalUsageReader.localDayFormatter().string(from: now),
            model: "<synthetic>", input: 0, output: 0, cacheWrite: 0, cacheRead: 0)

        XCTAssertNil(LocalUsageReader.activeBlock(entries: [synthetic], now: now))

        let actual = LocalUsageReader.Entry(
            id: "actual", date: now.addingTimeInterval(-60),
            localDay: LocalUsageReader.localDayFormatter().string(from: now),
            model: "claude-opus", input: 10, output: 5, cacheWrite: 0, cacheRead: 0)
        let block = LocalUsageReader.activeBlock(entries: [synthetic, actual], now: now)
        XCTAssertEqual(block?.totalTokens, 15)
        XCTAssertEqual(block?.id, "block-\(Int(actual.date.timeIntervalSince1970))",
                       "zero-token metadata must not move the active block start earlier")
    }

    // MARK: Enrichment scan lower bound (absorbs the start-of-month edge)

    /// The scan lower bound must cover the start of all three windows: block (now-5h), this week (weekStart) and this month (monthStart),
    /// for the append-only log premise "files before the bound have no entries in range" to hold. At the start of a month weekStart
    /// falls in the previous month, so the bound must be < monthStart (the past monthStart-only regression, pinned on the pure path).
    func testEnrichmentScanStartCoversAllWindows() throws {
        let cal = Calendar.current
        let base = cal.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 2))!
        var straddle: Date?
        for offset in 0..<14 {
            guard let candidate = cal.date(byAdding: .month, value: offset, to: base) else { continue }
            if LocalUsageReader.startOfWeek(candidate) < LocalUsageReader.startOfMonth(candidate) {
                straddle = candidate; break
            }
        }
        let now = try XCTUnwrap(straddle)
        let scan = LocalUsageReader.enrichmentScanStart(now: now)
        XCTAssertLessThanOrEqual(scan, LocalUsageReader.startOfMonth(now))
        XCTAssertLessThanOrEqual(scan, LocalUsageReader.startOfWeek(now))
        XCTAssertLessThanOrEqual(scan, now.addingTimeInterval(-LocalUsageReader.blockWindow))
        XCTAssertLessThanOrEqual(scan, now.addingTimeInterval(-LocalUsageReader.recentUseWindow),
                                 "the recent-use window must not be clipped by the mtime filter")
        XCTAssertLessThan(scan, LocalUsageReader.startOfMonth(now),
                          "at the start of a month weekStart is earlier, so the bound must precede monthStart")

        // Mid-month: monthStart is earliest, so the bound == monthStart (no over-scanning past the edge).
        let mid = cal.date(from: DateComponents(year: 2026, month: 7, day: 20, hour: 12))!
        XCTAssertEqual(LocalUsageReader.enrichmentScanStart(now: mid), LocalUsageReader.startOfMonth(mid))
    }
    // MARK: Parse boundary clamps (crash class)

    /// Usage logs come from outside the app. A value like `1e30` used to trap in `Int(d)` and kill the process,
    /// and the file stayed on disk and killed it **again on every refresh and relaunch** (the app was unusable until it was deleted by hand).
    /// An earlier fix only guarded the Codex cumulative vector, so every other parse path is pinned here.
    /// Each provider is a separate test because a trap ends the process, so later cases would never run.

    func testClaudeParsingClampsAbsurdTokenCountsInsteadOfTrapping() {
        let dir = tempDir()
        let line = #"{"type":"assistant","requestId":"r1","timestamp":"2026-06-30T10:00:00.000Z","message":{"id":"m1","model":"claude","usage":{"input_tokens":1e30,"output_tokens":1e30,"cache_creation_input_tokens":0,"cache_read_input_tokens":0}}}"#
        write([line], to: dir, name: "a.jsonl")
        let entries = LocalUsageReader.claudeEntries(modifiedSince: .distantPast, root: dir)
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.input, LocalUsageReader.maxParsedTokenValue)
        XCTAssertEqual(entries.first?.output, LocalUsageReader.maxParsedTokenValue)
    }

    /// That fix only moved `total_token_usage` to `intOrNil`; `last_token_usage`, which builds the entry values,
    /// was left unchanged.
    func testCodexLastUsageClampsAbsurdTokenCountsInsteadOfTrapping() {
        let dir = tempDir()
        let line = #"{"type":"event_msg","timestamp":"2026-07-29T01:00:00.000Z","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":10,"cached_input_tokens":0,"output_tokens":5,"reasoning_output_tokens":0,"total_tokens":15},"last_token_usage":{"input_tokens":1e30,"cached_input_tokens":0,"output_tokens":1e30,"reasoning_output_tokens":0,"total_tokens":1e30}}}}"#
        write([line], to: dir, name: "rollout-huge.jsonl", sub: "huge")
        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.input, LocalUsageReader.maxParsedTokenValue)
    }

    /// Gemini **adds two values right after parsing** (`output + thoughts`, `input − cached + tool`).
    /// If the cap were `Int.max`, clamping would pass but that addition would trap again, which is why the cap must be sum-safe.
    func testGeminiParsingClampsAndItsAdditionsStayInRange() {
        let dir = tempDir()
        let line = #"{"id":"g1","timestamp":"2026-06-30T10:00:00.000Z","model":"gemini-2.5-pro","tokens":{"input":1e30,"cached":0,"tool":1e30,"output":1e30,"thoughts":1e30}}"#
        write([line], to: dir, name: "session-x.jsonl", sub: "hash/chats")
        let entries = LocalUsageReader.geminiEntries(modifiedSince: .distantPast, root: dir)
        XCTAssertEqual(entries.count, 1)
        let e = entries.first
        XCTAssertEqual(e?.input, LocalUsageReader.maxParsedTokenValue * 2, "input−cached + tool must add up without trapping")
        XCTAssertEqual(e?.output, LocalUsageReader.maxParsedTokenValue * 2, "same for output + thoughts")
    }

    /// Negative numbers, null and strings still fold to 0 as before (introducing the clamp does not change the existing lenient handling).
    func testParsingStillFoldsMissingAndNegativeToZero() {
        let dir = tempDir()
        let line = #"{"type":"assistant","requestId":"r2","timestamp":"2026-06-30T10:00:00.000Z","message":{"id":"m2","model":"claude","usage":{"input_tokens":-5,"output_tokens":null,"cache_read_input_tokens":"nope"}}}"#
        write([line], to: dir, name: "b.jsonl")
        let entries = LocalUsageReader.claudeEntries(modifiedSince: .distantPast, root: dir)
        XCTAssertEqual(entries.first?.input, 0)
        XCTAssertEqual(entries.first?.output, 0)
        XCTAssertEqual(entries.first?.cacheRead, 0)
    }

    // MARK: Codex parsing cost bounds

    /// A degenerate `forked_from_id` matches nearly every rollout by partial filename match,
    /// so the candidate filter rejects nothing and everything is fully parsed (measured: 300 files 0.009s to 18.2s).
    /// It is a cheap pre-filter, so passing it must not change the result: a normal id must still pass.
    func testDegenerateParentHintIsNotUsedToNarrowCandidates() {
        XCTAssertFalse(LocalUsageReader.isUsableFilenameHint("-"), "a lone separator matches every filename")
        XCTAssertFalse(LocalUsageReader.isUsableFilenameHint(""))
        XCTAssertFalse(LocalUsageReader.isUsableFilenameHint("----"), "without alphanumerics the hint has no value")
        XCTAssertTrue(LocalUsageReader.isUsableFilenameHint("parent"))
        XCTAssertTrue(LocalUsageReader.isUsableFilenameHint("00000000-0000-7000-8000-000000000001"))
    }

    /// Even with a degenerate hint the result itself must be correct (the performance guard does not change correctness).
    func testDegenerateParentHintStillResolvesUsageCorrectly() {
        let dir = tempDir()
        write([
            #"{"type":"session_meta","timestamp":"2026-07-29T01:00:00.000Z","payload":{"id":"child","forked_from_id":"-","thread_source":"user"}}"#,
            codexStateLine(ts: "2026-07-29T01:00:00.010Z",
                           cumulativeInput: 100, cumulativeOutput: 10, lastInput: 100, lastOutput: 10),
            codexStateLine(ts: "2026-07-29T01:00:05.000Z",
                           cumulativeInput: 300, cumulativeOutput: 30, lastInput: 200, lastOutput: 20),
        ], to: dir, name: "rollout-child.jsonl", sub: "child")
        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)
        XCTAssertEqual(entries.map(\.total), [220], "fork without a parent: the existing timing trim result is unchanged")
    }

    /// Checks that parent comparison really cuts the replay. Parent links and the subagent decision come from `session_meta`,
    /// so this pins them so that a change touching that line handling (such as introducing a prefilter) cannot silently break them.
    func testForkReplayIsTrimmedAgainstTheParentRollout() {
        let dir = tempDir()
        write([
            #"{"type":"session_meta","timestamp":"2026-07-29T01:00:00.000Z","payload":{"id":"parent","session_id":"parent"}}"#,
            codexStateLine(ts: "2026-07-29T01:00:00.010Z",
                           cumulativeInput: 100, cumulativeOutput: 10, lastInput: 100, lastOutput: 10),
        ], to: dir, name: "rollout-parent.jsonl", sub: "parent")
        write([
            forkedSessionMeta(ts: "2026-07-29T02:00:00.000Z"),
            codexStateLine(ts: "2026-07-29T02:00:00.010Z",
                           cumulativeInput: 100, cumulativeOutput: 10, lastInput: 100, lastOutput: 10),
            codexStateLine(ts: "2026-07-29T02:00:05.000Z",
                           cumulativeInput: 300, cumulativeOutput: 30, lastInput: 200, lastOutput: 20),
        ], to: dir, name: "rollout-child.jsonl", sub: "child")
        let entries = LocalUsageReader.codexEntries(modifiedSince: .distantPast, root: dir)
        XCTAssertEqual(entries.map(\.total).sorted(), [110, 220], "the parent replay is cut by comparison and only its own turns remain")
    }

}
