import Foundation

/// Application Support state directory for HeroTokenBar files.
/// `DELVE_STATE_DIR` overrides the default for development/QA isolation.
enum AppStatePaths {
    private static var override: String {
        (ProcessInfo.processInfo.environment["DELVE_STATE_DIR"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Set aside from the player's own folder.
    static var isElsewhere: Bool { !override.isEmpty }

    static func directory() -> URL {
        let override = override
        let dir: URL
        if !override.isEmpty {
            dir = URL(fileURLWithPath: override, isDirectory: true)
        } else {
            dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("HeroTokenBar")
        }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}
