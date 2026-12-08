import AppKit

/// Until 2.4 the game had another name. The first time it starts under this one, it takes over everything that was the
/// player's: the guild, the settings, the opening at login. The old folder is only read: it stays as it was.
enum FormerName {
    static let identifier = "io.github.killianhzr.tokendelve"
    static let folder = "TokenDelve"
    static let agent = identifier + ".login.plist"

    /// Before anything is read. Never for a visit or another state folder: those have nothing to inherit.
    @MainActor
    static func adopt() {
        guard AppEnv.isBundledApp, Tour.folder == nil, !AppStatePaths.isElsewhere else { return }
        let here = AppStatePaths.directory(), there = here.deletingLastPathComponent().appendingPathComponent(folder, isDirectory: true)
        guard FileManager.default.fileExists(atPath: there.path) else { return }
        // The old one writes its guild as it leaves: it goes first.
        let old = NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
        old.forEach { $0.terminate() }
        for _ in 0..<50 where old.contains(where: { !$0.isTerminated }) { RunLoop.current.run(until: Date().addingTimeInterval(0.1)) }
        do {
            if try inherit(from: there, to: here) { AppLog.write("the guild of \(folder) is taken over") }
            try moveAgent(in: LoginItem.folder)
        } catch { AppLog.write("taking over from \(folder): \(error.localizedDescription)") }
        inherit(UserDefaults.standard.persistentDomain(forName: identifier) ?? [:], into: .standard)
    }

    /// Copies what the old folder holds, unless a guild already lives here. True when there was something to take.
    @discardableResult
    static func inherit(from old: URL, to new: URL) throws -> Bool {
        let files = FileManager.default, guild = "guild.json"
        guard files.fileExists(atPath: old.appendingPathComponent(guild).path), !files.fileExists(atPath: new.appendingPathComponent(guild).path) else { return false }
        try files.createDirectory(at: new, withIntermediateDirectories: true)
        // The guild comes last: if anything fails before it, the next start tries again.
        let names = try files.contentsOfDirectory(atPath: old.path).filter { $0 != guild && !files.fileExists(atPath: new.appendingPathComponent($0).path) }
        for name in names + [guild] { try files.copyItem(at: old.appendingPathComponent(name), to: new.appendingPathComponent(name)) }
        return true
    }

    /// What was never set under this name keeps the old value.
    static func inherit(_ old: [String: Any], into defaults: UserDefaults, domain: String? = Bundle.main.bundleIdentifier) {
        let mine = domain.flatMap { defaults.persistentDomain(forName: $0) } ?? [:]
        guard mine[key] == nil else { return }
        for (name, value) in old where mine[name] == nil { defaults.set(value, forKey: name) }
        defaults.set(true, forKey: key)
    }

    private static let key = "tookOverFormerName"

    /// Opening at login follows: the old agent would look for an app that is gone.
    static func moveAgent(in folder: URL, executable: String? = Bundle.main.executablePath) throws {
        let old = folder.appendingPathComponent(agent)
        guard FileManager.default.fileExists(atPath: old.path) else { return }
        try LoginItem.setEnabled(true, in: folder, executable: executable)
        try FileManager.default.removeItem(at: old)
    }
}
