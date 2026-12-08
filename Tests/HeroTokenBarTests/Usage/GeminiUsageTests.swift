import XCTest
@testable import HeroTokenBar

/// Gemini CLI session parsing: new .jsonl (chatRecordingService) + legacy .json, token mapping and pricing.
final class GeminiUsageTests: XCTestCase {
    private var root: URL!
    private var cacheFile: URL!

    override func setUpWithError() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("ptb-gemini-\(UUID().uuidString)")
        root = base.appendingPathComponent("tmp")
        try FileManager.default.createDirectory(
            at: root.appendingPathComponent("hash1/chats"), withIntermediateDirectories: true)
        cacheFile = base.appendingPathComponent("usage-cache.json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: root.deletingLastPathComponent())
    }

    private let newJSONL = """
    {"type":"session_metadata","sessionId":"s1","startTime":"2026-07-03T01:00:00.000Z"}
    {"type":"user","id":"m1","timestamp":"2026-07-03T01:00:05.000Z","content":[{"text":"hi"}]}
    {"type":"gemini","id":"m2","timestamp":"2026-07-03T01:00:10.000Z","model":"gemini-2.5-pro","tokens":{"input":1000,"output":50,"cached":600,"thoughts":30,"tool":20,"total":1100}}
    {"type":"gemini","id":"m3","timestamp":"2026-07-03T01:01:00.000Z","model":"gemini-2.5-flash","tokens":{"input":10,"output":5,"cached":0,"thoughts":0,"tool":0,"total":15}}
    {"type":"message_update","id":"m3","tokens":{"input":10,"output":8,"cached":0,"thoughts":2,"tool":0,"total":20}}
    """

    private let legacyJSON = """
    {"sessionId":"s0","startTime":"2026-07-02T00:00:00.000Z","messages":[
      {"id":"a1","type":"gemini","timestamp":"2026-07-02T00:10:00.000Z","model":"gemini-2.5-pro","tokens":{"input":100,"output":10,"cached":0,"thoughts":0,"tool":0,"total":110}},
      {"id":"a2","type":"user","content":[{"text":"x"}]}
    ]}
    """

    /// New .jsonl: usageMetadata mapped with its meaning preserved, and message_update gives the final value.
    func testParseNewJSONLMappingAndUpdate() throws {
        let url = root.appendingPathComponent("hash1/chats/session-2026-07-03T01-00-abcd1234.jsonl")
        try newJSONL.write(to: url, atomically: true, encoding: .utf8)
        let entries = LocalUsageReader.parseGeminiFile(url, fmt: LocalUsageReader.localDayFormatter())
        XCTAssertEqual(entries.count, 2, "2 messages with tokens (user/metadata excluded)")

        let m2 = entries[0]
        XCTAssertEqual(m2.model, "gemini-2.5-pro")
        XCTAssertEqual(m2.input, 420, "input = (1000-600 non-cached) + 20 tool")
        XCTAssertEqual(m2.cacheRead, 600)
        XCTAssertEqual(m2.output, 80, "output = 50 + 30 thoughts")
        XCTAssertEqual(m2.cacheWrite, 0)
        XCTAssertEqual(m2.total, 1100, "Entry.total preserves totalTokenCount")

        let m3 = entries[1]
        XCTAssertEqual(m3.output, 10, "message_update (output 8 + thoughts 2) is the final value")
        XCTAssertEqual(m3.total, 20)
    }

    /// Legacy .json: only tokens inside messages[] are collected.
    func testParseLegacyJSON() throws {
        let url = root.appendingPathComponent("hash1/chats/checkpoint-old.json")
        try legacyJSON.write(to: url, atomically: true, encoding: .utf8)
        let entries = LocalUsageReader.parseGeminiFile(url, fmt: LocalUsageReader.localDayFormatter())
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].input, 100)
        XCTAssertEqual(entries[0].output, 10)
        XCTAssertEqual(entries[0].total, 110)
    }

    /// Cache path: both .jsonl and .json are collected and (path,mtime,size) reuse works.
    func testCacheCollectsBothExtensions() async throws {
        try newJSONL.write(to: root.appendingPathComponent("hash1/chats/session-a.jsonl"),
                           atomically: true, encoding: .utf8)
        try legacyJSON.write(to: root.appendingPathComponent("hash1/chats/checkpoint-b.json"),
                             atomically: true, encoding: .utf8)
        let cache = LocalUsageCache(geminiRoot: root, fileURL: cacheFile)
        let entries = await cache.geminiEntries(modifiedSince: Date(timeIntervalSince1970: 0))
        XCTAssertEqual(entries.count, 3, "2 from jsonl + 1 from json")
        XCTAssertEqual(entries.map(\.total).reduce(0, +), 1100 + 20 + 110)
        // the gemini cache is persisted in the snapshot (round trip)
        let again = await LocalUsageCache(geminiRoot: root, fileURL: cacheFile)
            .geminiEntries(modifiedSince: Date(timeIntervalSince1970: 0))
        XCTAssertEqual(again.count, 3)
    }

    /// A file without tokens (such as a prompt log) silently yields nothing.
    func testFileWithoutTokensYieldsNothing() throws {
        let url = root.appendingPathComponent("hash1/logs.json")
        try #"{"entries":[{"sessionId":"x","type":"user","message":"hello"}]}"#
            .write(to: url, atomically: true, encoding: .utf8)
        let entries = LocalUsageReader.parseGeminiFile(url, fmt: LocalUsageReader.localDayFormatter())
        XCTAssertTrue(entries.isEmpty)
    }

    /// Gemini pricing: exact match + pro/flash family fallback + unknown variants price at 0.
    func testGeminiPricing() {
        XCTAssertEqual(ModelPricing.rate(for: "gemini-2.5-pro"), .perMillion(1.25, 10, 0, 0.125))
        XCTAssertEqual(ModelPricing.rate(for: "gemini-2.5-flash"), .perMillion(0.30, 2.5, 0, 0.03))
        XCTAssertEqual(ModelPricing.rate(for: "gemini-3.1-pro-preview"), .zero)
        XCTAssertEqual(ModelPricing.rate(for: "gemini-3-flash-lite"), .zero)
        XCTAssertEqual(ModelPricing.rate(for: "gemini-nano-banana"), .zero, "unknown variants price at 0 to avoid showing a wrong amount")
        // actual cost arithmetic (the m2 case): 420 in + 80 out + 600 cacheR @2.5-pro
        let c = ModelPricing.cost(model: "gemini-2.5-pro", input: 420, output: 80, cacheWrite: 0, cacheRead: 600)
        XCTAssertEqual(c, 420 * 1.25e-6 + 80 * 10e-6 + 600 * 0.125e-6, accuracy: 1e-12)
    }
}
