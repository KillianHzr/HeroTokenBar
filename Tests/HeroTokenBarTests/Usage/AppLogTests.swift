import XCTest
@testable import HeroTokenBar

/// `AppLog.write` is async, so a line written on the way out of the
/// process races `exit(0)` and is frequently lost. `flush` (`queue.sync {}`)
/// is the exit-path pair. `write` is gated on `AppEnv.isBundledApp`, so a
/// test that opens the production log file would pass with or without the
/// fix. These tests inject the sink so
/// the drain is visible without touching `~/Library/Logs`.
final class AppLogTests: XCTestCase {

    /// The leak: `write` returns before the sink runs. Without `flush`
    /// the line has not landed; after `flush` it has. Dropping `flush` from
    /// the test (or making `write` skip the queue) fails the second assert.
    func testFlushDrainsAQueuedWriteBeforeReturning() {
        let queue = DispatchQueue(label: "herotokenbar.log.test")
        let landed = LineSink()
        let log = AsyncLineLog(queue: queue) { line in
            Thread.sleep(forTimeInterval: 0.03)
            landed.append(line)
        }

        log.write("clean shutdown")
        XCTAssertTrue(landed.lines.isEmpty, "write must return before the sink runs, otherwise flush is untestable")
        log.flush()
        XCTAssertEqual(landed.lines, ["clean shutdown"], "flush must wait for the queued write, not return while it is still in flight")
    }

    /// A second write queued ahead of flush must both land, in order.
    /// `queue.sync {}` is a barrier behind every earlier `async`, not a
    /// drain of only the most recent line.
    func testFlushDrainsEveryWriteQueuedBeforeIt() {
        let queue = DispatchQueue(label: "herotokenbar.log.test.multi")
        let landed = LineSink()
        let log = AsyncLineLog(queue: queue) { landed.append($0) }

        log.write("launch: start")
        log.write("clean shutdown")
        log.flush()
        XCTAssertEqual(landed.lines, ["launch: start", "clean shutdown"])
    }

    /// `writeAndFlush` is the call-site pair every exit path must use. A caller that reaches `exit()` after `write`
    /// alone is the defect.
    func testWriteAndFlushLandsTheLineBeforeReturning() {
        let queue = DispatchQueue(label: "herotokenbar.log.test.pair")
        let landed = LineSink()
        let log = AsyncLineLog(queue: queue) { line in
            Thread.sleep(forTimeInterval: 0.03)
            landed.append(line)
        }

        log.writeAndFlush("clean shutdown")
        XCTAssertEqual(landed.lines, ["clean shutdown"])
    }

    /// Production `AppLog.writeAndFlush` must go through the tested
    /// `backend.writeAndFlush`. `write()`+`flush()` is a second, untested
    /// pair, dropping `flush()` there reintroduces the leak with a green suite.
    func testAppLogWriteAndFlushRoutesThroughBackend() throws {
        let source = try String(contentsOf: repositoryFile("Sources/HeroTokenBar/Usage/AppLog.swift"))
        let body = try XCTUnwrap(
            functionBody(named: "writeAndFlush", in: source),
            "AppLog.writeAndFlush is the production exit-path pair")
        XCTAssertTrue(
            body.contains("backend.writeAndFlush("),
            "the shipped writeAndFlush must call the tested drain, not a second pair")
        XCTAssertTrue(
            body.contains("AppEnv.isBundledApp"),
            "bypassing write() without the bundled-app guard lets swift test pollute the real log")
        XCTAssertFalse(
            body.contains("write(message)"),
            "write()+flush() is the untested pair that would leave the suite green")
    }

    // MARK: - Helpers

    /// Sink box so the `@Sendable` log closure can append without capturing a
    /// mutable `var`. Reads happen only after `flush`, so the queue is idle.
    private final class LineSink: @unchecked Sendable {
        private(set) var lines: [String] = []
        func append(_ line: String) { lines.append(line) }
    }

    private func repositoryFile(_ relative: String) -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // Usage
            .deletingLastPathComponent() // HeroTokenBarTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // repo root
            .appendingPathComponent(relative)
    }

    /// Body of `func <name>` up to the next top-level `func` / `///` type doc
    /// at the same indent, or end of file. Enough to pin a call inside one
    /// method without matching a comment elsewhere in the file.
    private func functionBody(named name: String, in source: String) -> String? {
        let marker = "func \(name)("
        guard let start = source.range(of: marker) else { return nil }
        let rest = source[start.lowerBound...]
        let next = rest.range(of: "\n    func ", options: [], range: rest.index(after: start.lowerBound)..<rest.endIndex)
            ?? rest.range(of: "\n    ///", options: [], range: rest.index(after: start.lowerBound)..<rest.endIndex)
        return String(rest[..<(next?.lowerBound ?? rest.endIndex)])
    }
}
