import XCTest
@testable import HeroTokenBar

/// Official xAI Grok CLI session parsing: `turn_completed.usage` in `~/.grok/sessions/<id>/updates.jsonl`.
/// The schema comes from the grok-build source (the SessionUpdate/PromptUsage serde contract in `extensions/notification.rs`).
final class GrokUsageTests: XCTestCase {
    private var base: URL!
    private var root: URL!          // = <base>/sessions
    private var cacheFile: URL!

    override func setUpWithError() throws {
        base = FileManager.default.temporaryDirectory
            .appendingPathComponent("ptb-grok-\(UUID().uuidString)")
        root = base.appendingPathComponent("sessions")
        cacheFile = base.appendingPathComponent("usage-cache.json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: base)
    }

    // MARK: Fixtures

    /// Streaming chunk line (no tokens); most of a real updates.jsonl looks like this.
    /// The envelope matches the real on-disk format: `{timestamp:<seconds>, method, params:{sessionId, update, _meta}}`.
    /// (`_meta.totalTokens` is the context window size and must not be counted as usage.)
    private let chunkLine = """
    {"timestamp":1785000000,"method":"_x.ai/session/update","params":{"sessionId":"s1","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"hi"}},"_meta":{"totalTokens":100,"eventId":"e0","agentTimestampMs":1785000000000,"chunkId":0}}}
    """

    /// Turn-end line, ACP durable wire (camelCase): inputTokens **includes** cache reads.
    private func turnLine(
        promptID: String,
        input: Int = 41_203,
        output: Int = 812,
        cachedRead: Int = 38_400,
        total: Int = 42_015,
        costTicks: Int? = 12_000_000_000,
        costIsPartial: Bool = false,
        usageIsIncomplete: Bool = false,
        model: String? = "grok-build-1",
        envelopeSeconds: Int? = 1_785_000_010,
        agentTimestampMs: Int? = 1_785_000_010_000,
        isReplay: Bool = false
    ) -> String {
        var usage: [String] = [
            "\"inputTokens\":\(input)", "\"outputTokens\":\(output)", "\"totalTokens\":\(total)",
            "\"cachedReadTokens\":\(cachedRead)", "\"reasoningTokens\":260", "\"modelCalls\":3",
            "\"numTurns\":1",
        ]
        if let costTicks { usage.append("\"costUsdTicks\":\(costTicks)") }
        if costIsPartial { usage.append("\"costIsPartial\":true") }
        if usageIsIncomplete { usage.append("\"usageIsIncomplete\":true") }
        if let model {
            usage.append("""
            "modelUsage":{"\(model)":{"inputTokens":\(input),"outputTokens":\(output),"totalTokens":\(total),"cachedReadTokens":\(cachedRead)}}
            """)
        }
        var meta = ["\"totalTokens\":\(total)", "\"eventId\":\"ev-\(promptID)\"",
                    "\"promptId\":\"\(promptID)\""]
        if let agentTimestampMs { meta.append("\"agentTimestampMs\":\(agentTimestampMs)") }
        if isReplay { meta.append("\"isReplay\":true") }
        let ts = envelopeSeconds.map { "\"timestamp\":\($0)," } ?? ""
        return """
        {\(ts)"method":"_x.ai/session/update","params":{"sessionId":"s1","update":{"sessionUpdate":"turn_completed","prompt_id":"\(promptID)","stop_reason":"end_turn","usage":{\(usage.joined(separator: ","))}},"_meta":{\(meta.joined(separator: ","))}}}
        """
    }

    /// Creates one session directory. The real layout is `sessions/<encoded-cwd>/<session-id>/`,
    /// one level deeper; the same depth is used here so the test also checks that the scan recurses.
    @discardableResult
    private func writeSession(_ id: String, lines: [String], sessionKind: String? = nil,
                              summary: Bool = true, mtime: Date? = nil) throws -> URL {
        let dir = root.appendingPathComponent("cwd-group/\(id)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let updates = dir.appendingPathComponent("updates.jsonl")
        try lines.joined(separator: "\n").write(to: updates, atomically: true, encoding: .utf8)
        if summary { try writeSummary(id, sessionKind: sessionKind) }
        if let mtime {
            try FileManager.default.setAttributes([.modificationDate: mtime], ofItemAtPath: updates.path)
        }
        return updates
    }

    private func writeSummary(_ id: String, sessionKind: String? = nil) throws {
        var summary = "{\"session_summary\":\"x\""
        if let sessionKind { summary += ",\"session_kind\":\"\(sessionKind)\"" }
        summary += "}"
        try summary.write(to: root.appendingPathComponent("cwd-group/\(id)/summary.json"),
                          atomically: true, encoding: .utf8)
    }

    private func parse(_ url: URL) -> [LocalUsageReader.Entry] {
        LocalUsageReader.parseGrokFile(url, fmt: LocalUsageReader.localDayFormatter())
    }

    // MARK: Token mapping

    /// camelCase (durable ACP wire): inputTokens includes the cache, so the cached part must be
    /// subtracted, and Entry.total must equal usage.totalTokens exactly.
    func testTurnCompletedTokenMappingPreservesTotalIdentity() throws {
        let url = try writeSession("s1", lines: [chunkLine, turnLine(promptID: "p-1")])
        let entries = parse(url)
        XCTAssertEqual(entries.count, 1, "chunk lines carry no tokens and are not counted")
        let e = try XCTUnwrap(entries.first)
        XCTAssertEqual(e.input, 2_803, "input = inputTokens(41203) - cachedReadTokens(38400)")
        XCTAssertEqual(e.cacheRead, 38_400)
        XCTAssertEqual(e.output, 812, "reasoning is part of output and is not added separately")
        XCTAssertEqual(e.cacheWrite, 0, "Grok folds cache writes into the prompt tokens")
        XCTAssertEqual(e.total, 42_015, "Entry.total == usage.totalTokens")
        XCTAssertEqual(e.model, "grok-build-1")
        XCTAssertEqual(try XCTUnwrap(e.explicitCost), 1.2, accuracy: 1e-9, "12e9 ticks = $1.2")
    }

    /// [Trigger branch] In the headless projection (snake_case), `input_tokens` **already excludes the cache**.
    /// Treating it like the camelCase value subtracts the cache twice and input drifts from 60 to 20.
    /// (Durable lines on disk are camelCase. This shape is a defensive path for tools that copy
    /// headless result JSON, so the test pins that two spellings with opposite meanings are each read correctly.)
    func testHeadlessSnakeCaseInputIsNotCacheAdjustedAgain() throws {
        let line = """
        {"timestamp":1785000020,"method":"_x.ai/session/update","params":{"sessionId":"s2","update":{"sessionUpdate":"turn_completed","prompt_id":"p-snake","stop_reason":"end_turn","usage":{"input_tokens":60,"output_tokens":10,"total_tokens":110,"cached_read_tokens":40}},"_meta":{"eventId":"ev-snake","agentTimestampMs":1785000020000}}}
        """
        let url = try writeSession("s2", lines: [line])
        let e = try XCTUnwrap(parse(url).first)
        XCTAssertEqual(e.input, 60, "snake_case input_tokens already excludes the cache and must not be reduced again")
        XCTAssertEqual(e.cacheRead, 40)
        XCTAssertEqual(e.output, 10)
        XCTAssertEqual(e.total, 110)
    }

    /// Sums several turns and ignores the many chunk lines.
    func testMultipleTurnsAggregate() throws {
        let url = try writeSession("s3", lines: [
            chunkLine, turnLine(promptID: "p-1"), chunkLine,
            turnLine(promptID: "p-2", input: 100, output: 20, cachedRead: 0, total: 120, costTicks: nil),
        ])
        let entries = parse(url)
        XCTAssertEqual(entries.count, 2)
        XCTAssertEqual(entries.map(\.total).reduce(0, +), 42_015 + 120)
        let day = try XCTUnwrap(entries.first?.localDay)
        let daily = try XCTUnwrap(LocalUsageReader.daily(entries: entries, localDay: day))
        XCTAssertEqual(daily.totalTokens, 42_015 + 120)
        XCTAssertEqual(daily.totalCost, 1.2, accuracy: 1e-9, "cost comes only from the server-provided ticks; the second turn is 0")
    }

    // MARK: Double-count protection

    /// A turn line appended again by a replay would count the same turn twice.
    /// Two protections overlap, so each is exercised separately: dedup stops a repeated id, and the
    /// isReplay check stops replayed lines with a different id. (Testing only with the same id lets
    /// dedup pass it through and leaves the isReplay branch unverified.)
    func testReplayLinesAreNotCountedTwice() throws {
        let deduped = try writeSession("s4", lines: [
            turnLine(promptID: "p-1"),
            turnLine(promptID: "p-1", isReplay: true),
        ])
        let byID = parse(deduped)
        XCTAssertEqual(byID.count, 1, "the same turn id counts once")
        XCTAssertEqual(byID.first?.total, 42_015)

        // isReplay branch alone: a replayed line with a different id that dedup cannot stop.
        let replayOnly = try writeSession("s4-replay", lines: [
            turnLine(promptID: "p-live"),
            turnLine(promptID: "p-replayed", isReplay: true),
        ])
        XCTAssertEqual(parse(replayOnly).map(\.id), ["grok|p-live"],
                       "isReplay lines are not counted even with a different id")
    }

    /// [Trigger branch] When a fork session copies the parent's updates, the same turn exists in two files.
    /// The turn id must not include the session path, so global dedup counts it once.
    func testForkedSessionCopyDoesNotDoubleCount() throws {
        try writeSession("parent", lines: [turnLine(promptID: "p-1")])
        try writeSession("child-fork", lines: [turnLine(promptID: "p-1")], sessionKind: "fork")
        let entries = LocalUsageReader.grokEntries(modifiedSince: Date(timeIntervalSince1970: 0), root: root)
        XCTAssertEqual(entries.count, 1, "the same prompt_id is one turn even across files")
        XCTAssertEqual(entries.first?.total, 42_015)
    }

    /// [Trigger branch] Subagent tokens are already folded into the parent turn's usage (RecordSubagentUsage),
    /// so counting the subagent session again double-counts. User sessions such as worktree/fork must be kept.
    func testSubagentSessionsAreSkippedButUserSessionsKept() throws {
        try writeSession("main", lines: [turnLine(promptID: "p-main")])
        try writeSession("sub", lines: [turnLine(promptID: "p-sub")], sessionKind: "subagent")
        try writeSession("sub2", lines: [turnLine(promptID: "p-sub2")], sessionKind: "subagent_fork")
        try writeSession("wt", lines: [turnLine(promptID: "p-wt")], sessionKind: "worktree")

        let entries = LocalUsageReader.grokEntries(modifiedSince: Date(timeIntervalSince1970: 0), root: root)
        XCTAssertEqual(Set(entries.map(\.id)), Set(["grok|p-main", "grok|p-wt"]))
    }

    // MARK: Cost trust conditions

    /// A partial or incomplete aggregate discards the server cost. There is no Grok price table, so the resulting cost is 0 (no estimating).
    func testUntrustworthyCostsAreDropped() throws {
        let partial = try writeSession("cost-partial", lines: [
            turnLine(promptID: "p-partial", costIsPartial: true)])
        XCTAssertNil(parse(partial).first?.explicitCost, "costIsPartial: not trustworthy")

        let incomplete = try writeSession("cost-incomplete", lines: [
            turnLine(promptID: "p-incomplete", usageIsIncomplete: true)])
        XCTAssertNil(parse(incomplete).first?.explicitCost, "usageIsIncomplete: not trustworthy")

        let entries = parse(partial)
        let day = try XCTUnwrap(entries.first?.localDay)
        let daily = try XCTUnwrap(LocalUsageReader.daily(entries: entries, localDay: day))
        XCTAssertEqual(daily.totalCost, 0, "a model missing from the price table gives 0 (avoids showing a wrong amount)")
    }

    /// [Trigger branch] Grok names must resolve to 0 before reaching the family fallback: `grok-codex-*` and
    /// `grok-4o-*` would match the `codex`/`o4` substrings and produce a fake amount at GPT rates ($5/$30).
    func testGrokNamesNeverInheritOtherFamilyPricing() {
        for name in ["grok-build-1", "grok-4-fast", "grok-code-fast-1", "grok-codex-next", "grok-4o-mini"] {
            XCTAssertEqual(ModelPricing.rate(for: name), .zero, "\(name) must be priced at 0")
        }
        XCTAssertEqual(ModelPricing.cost(model: "grok-codex-next", input: 1_000_000, output: 1_000_000,
                                         cacheWrite: 0, cacheRead: 0), 0)
        // An undocumented Codex variant must not borrow another model's price.
        XCTAssertEqual(ModelPricing.rate(for: "gpt-5.6-codex"), .zero)
    }

    /// Checks the same aggregation path the provider uses (block, week, month) against real files.
    /// (`LocalGrokProvider` calls these three helpers directly, so the arithmetic is pinned here.)
    func testBlockWeekMonthAggregatesFromRealFiles() throws {
        let now = Date()
        // Ten minutes ago is inside the 5h block. But if the test runs within 10 minutes after local midnight,
        // that instant is **yesterday** and the final `todayKey()` daily assertion fails with nil (production is
        // fine; it just puts the entry on its own date). Reproduced by running with TZ=UTC between 00:00 and 00:10.
        // Clamp into today to remove the wall-clock dependency.
        let tenMinutesAgo = now.addingTimeInterval(-600)
        let recent = Int(max(tenMinutesAgo, Calendar.current.startOfDay(for: now).addingTimeInterval(1))
                            .timeIntervalSince1970)
        try writeSession("agg", lines: [
            turnLine(promptID: "p-block", input: 1_000, output: 100, cachedRead: 0, total: 1_100,
                     costTicks: nil, envelopeSeconds: recent, agentTimestampMs: recent * 1_000)])
        let entries = LocalUsageReader.grokEntries(modifiedSince: epoch, root: root)
        XCTAssertEqual(entries.count, 1)

        let block = try XCTUnwrap(LocalUsageReader.activeBlock(entries: entries, now: now))
        XCTAssertEqual(block.totalTokens, 1_100)
        XCTAssertTrue(block.isActive)
        let fmt = LocalUsageReader.localDayFormatter()
        let weekStart = LocalUsageReader.startOfWeek(now)
        let week = LocalUsageReader.period(entries: entries, periodKey: "W",
                                          fromDay: fmt.string(from: weekStart), toDay: fmt.string(from: now))
        XCTAssertEqual(week.totalTokens, 1_100)
        let month = LocalUsageReader.period(entries: entries, periodKey: LocalUsageReader.monthKey(now),
                                            fromDay: fmt.string(from: LocalUsageReader.startOfMonth(now)),
                                            toDay: fmt.string(from: now))
        XCTAssertEqual(month.totalTokens, 1_100)
        XCTAssertEqual(LocalUsageReader.daily(entries: entries,
                                              localDay: LocalUsageReader.todayKey())?.totalTokens, 1_100)
    }

    // MARK: Edge cases and fallbacks

    /// A zero-token turn (for example a cancellation) creates no entry; the mere presence of `usage` is not enough.
    func testZeroUsageTurnProducesNoEntry() throws {
        let url = try writeSession("zero", lines: [
            turnLine(promptID: "p-zero", input: 0, output: 0, cachedRead: 0, total: 0, costTicks: nil)])
        XCTAssertTrue(parse(url).isEmpty)
    }

    /// [Trigger branch] The envelope `timestamp` is the *write* time and is stamped anew when a fork copies it.
    /// Preferring it would re-date all past usage of a forked session to the fork time.
    /// `_meta.agentTimestampMs` (the turn time, preserved on copy) must win.
    func testAgentTimestampWinsOverEnvelopeWriteTime() throws {
        let forkWriteTime = 1_785_600_000              // about 6.9 days after the original turn
        let url = try writeSession("forked", lines: [
            turnLine(promptID: "p-old", envelopeSeconds: forkWriteTime,
                     agentTimestampMs: 1_785_000_010_000)])
        let e = try XCTUnwrap(parse(url).first)
        XCTAssertEqual(e.date.timeIntervalSince1970, 1_785_000_010, accuracy: 0.001,
                       "must use the turn time, not the fork write time (\(forkWriteTime))")
    }

    /// Without `_meta.agentTimestampMs`, fall back to the envelope `timestamp` (Unix seconds).
    /// The envelope holds a number, not an ISO string; reading it only as a string silently drops every turn.
    func testEnvelopeSecondsUsedWhenAgentTimestampMissing() throws {
        let url = try writeSession("ts", lines: [
            turnLine(promptID: "p-ts", envelopeSeconds: 1_785_000_010, agentTimestampMs: nil)])
        let e = try XCTUnwrap(parse(url).first)
        XCTAssertEqual(e.date.timeIntervalSince1970, 1_785_000_010, accuracy: 0.001)
    }

    /// [Trigger branch] JSON `null` does not mean "has a value". If the camelCase key is null, the snake_case
    /// value must be used; reading null as 0 and subtracting the cache would erase the input tokens entirely.
    func testNullTokenFieldsDoNotZeroTheTurn() throws {
        let line = """
        {"timestamp":1785000030,"method":"_x.ai/session/update","params":{"sessionId":"s5","update":{"sessionUpdate":"turn_completed","prompt_id":"p-null","stop_reason":"end_turn","usage":{"inputTokens":null,"input_tokens":60,"outputTokens":null,"output_tokens":10,"cachedReadTokens":40,"totalTokens":110}},"_meta":{"eventId":"ev-null","agentTimestampMs":1785000030000}}}
        """
        let url = try writeSession("nulls", lines: [line])
        let e = try XCTUnwrap(parse(url).first)
        XCTAssertEqual(e.input, 60, "a null inputTokens falls back to the snake_case value")
        XCTAssertEqual(e.output, 10)
        XCTAssertEqual(e.cacheRead, 40)
        XCTAssertEqual(e.total, 110)
    }

    /// [Trigger branch] Cache reads are a subset of the prompt and cannot exceed it. With an inconsistent payload,
    /// collapsing with `max(0, full - cache)` lets input+cacheRead exceed the prompt and silently inflates the total.
    func testCacheReadIsClampedToPromptTotal() throws {
        let url = try writeSession("clamp", lines: [
            turnLine(promptID: "p-clamp", input: 1_000, output: 50, cachedRead: 1_200,
                     total: 1_050, costTicks: nil)])
        let e = try XCTUnwrap(parse(url).first)
        XCTAssertEqual(e.input, 0)
        XCTAssertEqual(e.cacheRead, 1_000, "cache reads clamp to the whole prompt (1000)")
        XCTAssertEqual(e.total, 1_050, "must match the totalTokens reported by the source")
    }

    /// If the partial fields sum to less than the source's `totalTokens`, the remainder goes to output so the total matches the source.
    func testResidualAgainstReportedTotalGoesToOutput() throws {
        let url = try writeSession("residual", lines: [
            turnLine(promptID: "p-res", input: 500, output: 10, cachedRead: 100,
                     total: 700, costTicks: nil)])
        let e = try XCTUnwrap(parse(url).first)
        XCTAssertEqual(e.total, 700)
        XCTAssertEqual(e.input, 400)
        XCTAssertEqual(e.cacheRead, 100)
        XCTAssertEqual(e.output, 200, "10 + (700 - 510) remainder")
    }

    /// Without modelUsage, aggregate from the totals alone and use the fallback model name.
    func testMissingModelUsageFallsBackToGenericModel() throws {
        let url = try writeSession("nomodel", lines: [turnLine(promptID: "p-nm", model: nil)])
        let e = try XCTUnwrap(parse(url).first)
        XCTAssertEqual(e.model, "grok")
        XCTAssertEqual(e.total, 42_015)
    }

    /// A file without turn_completed (chunks only) silently yields nothing; it is filtered by string match before JSON parsing.
    func testFileWithoutTurnCompletedYieldsNothing() throws {
        let url = try writeSession("chunks", lines: [chunkLine, chunkLine, chunkLine])
        XCTAssertTrue(parse(url).isEmpty)
    }

    /// Scale accuracy: a real updates.jsonl is mostly streaming chunks (tens of thousands of lines per session),
    /// each carrying a *context window* number such as `_meta.totalTokens`. Of 20k lines, only the 50 turn-end
    /// lines must be counted (if a chunk's token field leaks, the total inflates tens of times).
    /// (No wall-clock limit is set: measured, the prefilter makes little difference, so a limit would be a formality.)
    func testLargeUpdatesFileAggregatesOnlyTurnEndings() throws {
        var lines: [String] = []
        for turn in 0..<50 {
            lines.append(contentsOf: Array(repeating: chunkLine, count: 400))
            lines.append(turnLine(promptID: "p-\(turn)", input: 1_000, output: 100,
                                  cachedRead: 400, total: 1_100, costTicks: nil))
        }
        let url = try writeSession("big", lines: lines)
        let entries = parse(url)
        XCTAssertEqual(entries.count, 50)
        XCTAssertEqual(entries.map(\.total).reduce(0, +), 50 * 1_100)
    }

    // MARK: Cache path

    private var epoch: Date { Date(timeIntervalSince1970: 0) }

    /// The cache reads only updates.jsonl. chat_history/events in the same directory carry no tokens,
    /// and parsing them would produce phantom usage or empty blobs that bloat the snapshot.
    func testCacheReadsOnlyTheUpdatesFile() async throws {
        let dir = root.appendingPathComponent("cwd-group/s-cache")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try [chunkLine, turnLine(promptID: "p-1")].joined(separator: "\n")
            .write(to: dir.appendingPathComponent("updates.jsonl"), atomically: true, encoding: .utf8)
        try turnLine(promptID: "p-should-not-count")
            .write(to: dir.appendingPathComponent("chat_history.jsonl"), atomically: true, encoding: .utf8)
        try turnLine(promptID: "p-events")
            .write(to: dir.appendingPathComponent("events.jsonl"), atomically: true, encoding: .utf8)
        try writeSummary("s-cache")

        let entries = await LocalUsageCache(grokRoot: root, fileURL: cacheFile).grokEntries(modifiedSince: epoch)
        XCTAssertEqual(entries.map(\.id), ["grok|p-1"])
    }

    /// Proves blob reuse: if the content is swapped while mtime and size are kept, a cache hit must
    /// return the **old values** (checking only that the result is the same cannot be told apart from a re-parse).
    func testCacheHitReusesBlobForUnchangedFileStamp() async throws {
        let stamp = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970) - 3_600)
        let first = turnLine(promptID: "p-aaaa", input: 1_000, output: 100, cachedRead: 0,
                             total: 1_100, costTicks: nil)
        try writeSession("hit", lines: [first], mtime: stamp)
        _ = await LocalUsageCache(grokRoot: root, fileURL: cacheFile).grokEntries(modifiedSince: epoch)

        // Replace with the same length and mtime (only the id differs): if the cache is used, the old id comes back.
        let swapped = turnLine(promptID: "p-bbbb", input: 1_000, output: 100, cachedRead: 0,
                              total: 1_100, costTicks: nil)
        XCTAssertEqual(swapped.count, first.count, "the swapped line must keep the same length so the cache key holds")
        try writeSession("hit", lines: [swapped], mtime: stamp)

        let cached = await LocalUsageCache(grokRoot: root, fileURL: cacheFile).grokEntries(modifiedSince: epoch)
        XCTAssertEqual(cached.map(\.id), ["grok|p-aaaa"], "the on-disk snapshot must be reused")
    }

    /// When the parser version changes, only the Grok blob is discarded and re-parsed (so a token mapping change does not stay frozen in an old cache).
    func testGrokParserVersionInvalidatesCachedBlobs() async throws {
        let stamp = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970) - 3_600)
        let first = turnLine(promptID: "p-aaaa", input: 1_000, output: 100, cachedRead: 0,
                             total: 1_100, costTicks: nil)
        try writeSession("ver", lines: [first], mtime: stamp)
        _ = await LocalUsageCache(grokRoot: root, fileURL: cacheFile).grokEntries(modifiedSince: epoch)

        try rewriteSnapshot { snapshot in snapshot["grokParserVersion"] = 0 }

        let swapped = turnLine(promptID: "p-bbbb", input: 1_000, output: 100, cachedRead: 0,
                              total: 1_100, costTicks: nil)
        try writeSession("ver", lines: [swapped], mtime: stamp)
        let entries = await LocalUsageCache(grokRoot: root, fileURL: cacheFile).grokEntries(modifiedSince: epoch)
        XCTAssertEqual(entries.map(\.id), ["grok|p-bbbb"], "a version mismatch must trigger a re-parse")
    }

    /// An older snapshot without a grok key still loads. A throw here would abort `ensureLoaded`
    /// and push Claude/Codex/Gemini into a full cold re-parse (hundreds of MB).
    func testSnapshotWithoutGrokKeysStillLoads() async throws {
        let stamp = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970) - 3_600)
        try writeSession("legacy", lines: [turnLine(promptID: "p-legacy")], mtime: stamp)
        _ = await LocalUsageCache(grokRoot: root, fileURL: cacheFile).grokEntries(modifiedSince: epoch)

        try rewriteSnapshot { snapshot in
            snapshot.removeValue(forKey: "grok")
            snapshot.removeValue(forKey: "grokParserVersion")
        }

        let entries = await LocalUsageCache(grokRoot: root, fileURL: cacheFile).grokEntries(modifiedSince: epoch)
        XCTAssertEqual(entries.map(\.id), ["grok|p-legacy"], "an older snapshot must recover through a re-parse")
    }

    /// [Regression] The evidence for the subagent decision (summary.json) is a different file from the cache key
    /// (mtime and size of updates.jsonl). Deciding inside the parse freezes the result from when "summary has not
    /// yet written session_kind" into the blob and makes the double count permanent; deciding at file selection
    /// recovers naturally on the next refresh.
    func testLateWrittenSessionKindStopsCountingOnNextRefresh() async throws {
        let stamp = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970) - 3_600)
        try writeSession("sub-late", lines: [turnLine(promptID: "p-sub-late")],
                         summary: false, mtime: stamp)
        let cache = LocalUsageCache(grokRoot: root, fileURL: cacheFile)
        let before = await cache.grokEntries(modifiedSince: epoch)
        XCTAssertEqual(before.map(\.id), ["grok|p-sub-late"], "without a summary it counts as a user session")

        // When the session ends, summary gets its session_kind. updates.jsonl no longer changes.
        try writeSummary("sub-late", sessionKind: "subagent")

        let after = await cache.grokEntries(modifiedSince: epoch)
        XCTAssertTrue(after.isEmpty, "the next refresh must exclude it as a subagent (already included in the parent turn)")
    }

    private func rewriteSnapshot(_ mutate: (inout [String: Any]) throws -> Void) throws {
        let raw = try Data(contentsOf: cacheFile)
        let plain = (try? (raw as NSData).decompressed(using: .zlib) as Data) ?? raw
        var snapshot = try XCTUnwrap(JSONSerialization.jsonObject(with: plain) as? [String: Any])
        try mutate(&snapshot)
        let data = try JSONSerialization.data(withJSONObject: snapshot)
        try ((data as NSData).compressed(using: .zlib) as Data).write(to: cacheFile, options: .atomic)
    }

    /// For a user who does not use Grok (no session directory), the provider must stay silently empty:
    /// throwing would taint the whole refresh as an error, and returning 0 would raise a tab for an unused provider.
    /// (Smoke test: only the no-path case is checked; parsing and aggregation are covered by the fixture tests above.)
    func testProviderIsSilentWhenNoGrokDataExists() async throws {
        guard !FileManager.default.fileExists(atPath: LocalUsageReader.grokSessionsDir.path) else {
            throw XCTSkip("this machine has Grok sessions, so the absent path cannot be exercised")
        }
        let daily = try await LocalGrokProvider().fetchDaily()
        XCTAssertNil(daily, "without a session directory no snapshot must be produced")
        let enrichment = await LocalGrokProvider().fetchEnrichment()
        XCTAssertNil(enrichment.activeBlock)
        XCTAssertEqual(enrichment.weekTotal?.totalTokens, 0)
    }

    /// The default session root is `~/.grok/sessions`, the same path the CLI uses without `$GROK_HOME`.
    /// (When run in a shell with the variable set, that path is the truth, so the default check is skipped.)
    func testSessionsDirDefaultsToDotGrokUnderHome() throws {
        let env = ProcessInfo.processInfo.environment["GROK_HOME"]?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let dir = LocalUsageReader.grokSessionsDir
        if let env, !env.isEmpty {
            XCTAssertTrue(dir.path.hasPrefix(URL(fileURLWithPath: env).path),
                          "when $GROK_HOME is set, the reader must look under it: \(dir.path)")
        } else {
            let home = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent(".grok/sessions")
            XCTAssertEqual(dir.standardizedFileURL.path, home.standardizedFileURL.path)
        }
        XCTAssertEqual(dir.lastPathComponent, "sessions")
    }
}
