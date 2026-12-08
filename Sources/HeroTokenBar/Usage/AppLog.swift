import Foundation

/// Simple append-only logger writing to ~/Library/Logs/HeroTokenBar.log (for debugging and failure tracing).
enum AppLog {
    /// Log file path, e.g. for revealing the file in Finder.
    static var logFileURL: URL { url }

    private static let url: URL = {
        let dir = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Logs")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("HeroTokenBar.log")
    }()

    /// Size cap: past it the log rotates once to .old (bounds disk use to about 2 x maxBytes = 4 MB).
    /// A long-running app rotates often, so a small cap made diagnostic history vanish quickly; keeping more
    /// preserves the context just before a failure. Size-capped rotation was chosen over per-day folders, which grow unbounded and need cleanup.
    private static let maxBytes = 2 * 1024 * 1024

    private static let backend = AsyncLineLog(queue: DispatchQueue(label: "herotokenbar.log")) { line in
        if let size = try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int,
           size > maxBytes {
            let old = url.deletingPathExtension().appendingPathExtension("old.log")
            try? FileManager.default.removeItem(at: old)
            try? FileManager.default.moveItem(at: url, to: old)
        }
        if let data = line.data(using: .utf8) {
            if let handle = try? FileHandle(forWritingTo: url) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
            } else {
                try? data.write(to: url)
            }
        }
    }

    /// Waits until queued entries have reached the file. Use it **only right before the process exits**.
    /// `write` is async, so if `NSApp.terminate` reaches `exit(0)` right after logging, that line is lost entirely.
    /// The queue is serial, so submitting an empty block with sync returns only after all earlier entries are done.
    static func flush() {
        backend.flush()
    }

    /// Exit-path pair: enqueue, then wait until the line has been sunk.
    /// Routes through the tested `backend.writeAndFlush`, a second
    /// `write()`+`flush()` pair is untested and would reintroduce lost lines on exit.
    static func writeAndFlush(_ message: String) {
        guard AppEnv.isBundledApp else { return }
        backend.writeAndFlush(formatted(message))
    }

    /// `write` for status lines repeated on every poll: an unchanged state is suppressed (reaffirmed
    /// once per `repeatAfter`), a changed one is written at once. The decision lives in
    /// `LogRepeatSuppressor`; this only adds the lock. Do not use it for lines whose values change
    /// every tick (token counts, totals) or for events: nothing would be suppressed, or an event
    /// would be lost.
    static func writeIfChanged(_ key: String, _ message: String, repeatAfter: TimeInterval = 3600) {
        guard AppEnv.isBundledApp else { return }
        suppressorLock.lock()
        let shouldWrite = suppressor.shouldWrite(key: key, message: message, repeatAfter: repeatAfter)
        suppressorLock.unlock()
        guard shouldWrite else { return }
        backend.write(formatted(message))
    }

    /// A dictionary mutated from several threads (unlike a Bool flag), so it needs the lock.
    nonisolated(unsafe) private static var suppressor = LogRepeatSuppressor()
    private static let suppressorLock = NSLock()

    static func write(_ message: String) {
        // Only log from a real .app run, so `swift test` or a raw binary cannot pollute the production log
        // (same guard as the other write paths). Without it, tests left fixture values in the crash diagnostic log
        // and rotation pushed out real history.
        guard AppEnv.isBundledApp else { return }
        backend.write(formatted(message))
    }

    private static func formatted(_ message: String) -> String {
        "[\(ISO8601DateFormatter().string(from: Date()))] \(message)\n"
    }
}

/// Serial line sink. `write` enqueues; `flush` waits until every earlier write
/// has been sunk. An async logger is not a logger on an exit path:
/// any caller that reaches `exit()` in the same turn must flush.
///
/// The sink is injected so tests can prove the drain without opening the
/// production log (`AppLog.write` is a no-op under `swift test`).
struct AsyncLineLog: Sendable {
    let queue: DispatchQueue
    let sink: @Sendable (String) -> Void

    func write(_ line: String) {
        queue.async { self.sink(line) }
    }

    func flush() {
        queue.sync {}
    }

    func writeAndFlush(_ line: String) {
        write(line)
        flush()
    }
}
