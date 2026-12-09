import Foundation

/// The config folders Claude Code is logged in to besides the default one (`CLAUDE_CONFIG_DIR` logins). People often
/// set the variable inside a shell alias only, which the app never sees, hence the folder scan.
enum ClaudeAccountRoots {
    /// The folders the player added by hand, one a line.
    static let addedKey = "claudeFolders"

    static func added(defaults: UserDefaults = .standard) -> [URL] { roots(from: defaults.string(forKey: addedKey)) }

    /// Those, then what the login shell exports.
    static func configured(shell: String?, defaults: UserDefaults = .standard) -> String? {
        let parts = [defaults.string(forKey: addedKey), shell].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: "\n")
    }

    /// Comma or newline separated, tilde expanded, standardized. Keeps existing directories only, drops the default
    /// roots (they are read anyway) and folds duplicates.
    static func roots(from raw: String?,
                      home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [URL] {
        guard let raw else { return [] }
        let excluded = defaultRootPaths(home: home)
        var seen = Set<String>()
        var out: [URL] = []
        for part in raw.split(whereSeparator: { $0 == "," || $0.isNewline }) {
            let trimmed = part.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            let expanded = trimmed == "~" || trimmed.hasPrefix("~/")
                ? home.path + trimmed.dropFirst()
                : NSString(string: trimmed).expandingTildeInPath
            guard expanded.hasPrefix("/") else { continue }
            let url = URL(fileURLWithPath: expanded, isDirectory: true).standardizedFileURL
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
                  isDirectory.boolValue, !excluded.contains(url.path),
                  seen.insert(url.path).inserted else { continue }
            out.append(url)
        }
        return out
    }

    /// The `CLAUDE_CONFIG_DIR` entries the login shell exports, then the `~/.claude-*` and `~/.claude_*` folders that
    /// hold conversation logs.
    static func discovered(home: URL, configDirValue: String?) -> [URL] {
        let excluded = defaultRootPaths(home: home)
        var seen = Set<String>()
        var out = roots(from: configDirValue, home: home).filter { seen.insert($0.path).inserted }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: home.path)) ?? []
        for name in names.sorted() where name.hasPrefix(".claude-") || name.hasPrefix(".claude_") {
            let url = home.appendingPathComponent(name, isDirectory: true).standardizedFileURL
            var isDirectory: ObjCBool = false
            let logs = url.appendingPathComponent("projects").path
            guard !excluded.contains(url.path),
                  FileManager.default.fileExists(atPath: logs, isDirectory: &isDirectory), isDirectory.boolValue,
                  seen.insert(url.path).inserted else { continue }
            out.append(url)
        }
        return out
    }

    /// Every additional folder the running app reads. The app bundle only: a test never reads the developer's own logs.
    static func installedAccountRoots(isBundledApp: Bool = AppEnv.isBundledApp,
                                      home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [URL] {
        guard isBundledApp else { return [] }
        return discovered(home: home, configDirValue: configured(shell: LocalUsageReader.shellAwareClaudeConfigDir()))
    }

    private static func defaultRootPaths(home: URL) -> Set<String> {
        [home.appendingPathComponent(".claude").standardizedFileURL.path,
         home.appendingPathComponent(".config/claude").standardizedFileURL.path]
    }
}
