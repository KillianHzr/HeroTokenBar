import Foundation

/// Finds absolute paths of CLI binaries (codex, brew, ...).
/// A GUI app (launched by launchd) does not inherit the user's shell PATH, so tools installed through a version manager
/// other than Homebrew (mise/nvm/fnm/asdf/volta/bun) cannot be found from hardcoded paths alone.
/// Strategy: manual override (UserDefaults "<binary>Path"), then static paths (fast), then login+interactive shell PATH resolution.
/// Cached once per binary (avoids the cost of spawning a shell).
enum BinaryLocator {
    private static let lock = NSLock()
    private struct Cached { let path: String?; let at: Date }
    private nonisolated(unsafe) static var cache: [String: Cached] = [:]
    /// Re-resolve interval for a cached miss (nil), so a resident app picks up a codex installed while running. Successful results are cached for good (re-resolved only if the path disappears).
    private static let notFoundTTL: TimeInterval = 600

    /// Absolute path of `binary` (nil if none). Thread safe, resolved once then cached.
    /// `staticPaths`: known install locations to check before resolving through the shell.
    static func resolve(_ binary: String, staticPaths: [String]) -> String? {
        lock.lock(); defer { lock.unlock() }
        if let hit = cache[binary] {
            if let path = hit.path {
                // Stale guard: re-resolve if the path vanished after resolution (app deleted or replaced, e.g. a Codex.app update).
                if FileManager.default.isExecutableFile(atPath: path) { return path }
                AppLog.write("\(binary) cached path gone, re-resolving: \(path)")
            } else if Date().timeIntervalSince(hit.at) < notFoundTTL {
                return nil   // Recently missed: within the TTL, avoid the cost of a shell resolve
            }
            // else: the miss cache is past its TTL, so resolve again (it may have been installed meanwhile)
        }
        let result = locate(binary, staticPaths: staticPaths)
        cache[binary] = Cached(path: result, at: Date())
        AppLog.write(result.map { "\(binary) resolved: \($0)" } ?? "\(binary) NOT found on PATH")
        return result
    }

    /// Augments PATH for child processes. With a GUI app's minimal PATH, mise/asdf shims cannot find
    /// the version manager itself (mise etc.) and die with exit 1 (seen in a bug report).
    /// Prepends the resolved binary's directory plus common version-manager/Homebrew paths to the existing PATH.
    static func augmentedEnvironment(binaryPath: String,
                                     base: [String: String] = ProcessInfo.processInfo.environment) -> [String: String] {
        var paths = [URL(fileURLWithPath: binaryPath).deletingLastPathComponent().path]
        paths.append(contentsOf: commonToolDirectories())
        for entry in (base["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin").split(separator: ":") {
            paths.append(String(entry))
        }
        var seen = Set<String>()
        let merged = paths.filter { seen.insert($0).inserted }.joined(separator: ":")
        var env = base
        env["PATH"] = merged
        return env
    }

    /// Invalidates the cache on a settings change or re-detection.
    static func reset() {
        lock.lock(); defer { lock.unlock() }
        cache.removeAll()
    }

    /// Common bin/shim directories of version managers and package managers: the single source shared by discovery (commonNodeToolPaths) and
    /// child process PATH augmentation (augmentedEnvironment).
    /// To support a new version manager, add it here only and both paths pick it up.
    static func commonToolDirectories() -> [String] {
        let home = NSHomeDirectory()
        return [
            "/opt/homebrew/bin",                 // Homebrew (Apple Silicon)
            "/usr/local/bin",                    // Homebrew (Intel) / npm prefix
            "\(home)/.local/share/mise/shims",   // mise (shims mode)
            "\(home)/.asdf/shims",               // asdf
            "\(home)/.volta/bin",                // Volta
            "\(home)/.bun/bin",                  // Bun
            "\(home)/.npm-global/bin",           // npm prefix=~/.npm-global
            "\(home)/.local/bin",
            "/usr/bin",
        ]
    }

    /// Common version-manager shim/bin paths plus the given static paths (for absolute-path-first lookup).
    static func commonNodeToolPaths(_ binary: String) -> [String] {
        commonToolDirectories().map { "\($0)/\(binary)" }
    }

    private static func locate(_ binary: String, staticPaths: [String]) -> String? {
        let fm = FileManager.default
        // 0) manual override from the user
        if let override = UserDefaults.standard.string(forKey: "\(binary)Path"),
           !override.isEmpty, fm.isExecutableFile(atPath: override) {
            return override
        }
        // 1) static paths (fast, no subprocess)
        if let hit = staticPaths.first(where: { fm.isExecutableFile(atPath: $0) }) {
            return hit
        }
        // 2) login+interactive shell PATH resolution (mise activate / nvm / fnm etc. inject PATH from .zshrc)
        return shellResolve(binary)
    }

    /// Starts the user's login shell as interactive+login and gets the result of `command -v <binary>`.
    /// An interactive profile may print noise to stdout (neofetch etc.), so the value is wrapped in markers and extracted.
    private static func shellResolve(_ binary: String) -> String? {
        // Pass binary as a positional argument ($1), never by string interpolation (so a future caller passing external input cannot inject).
        guard let path = shellMarkedValue(
            script: #"printf '<<<BIN:%s:BIN>>>' "$(command -v "$1" 2>/dev/null)""#,
            argument: binary, label: "\(binary) shell resolve"),
            FileManager.default.isExecutableFile(atPath: path)
        else { return nil }
        return path
    }

    /// Starts a login+interactive shell and gets one marker-wrapped value (shared by `shellResolve` and `shellEnvironmentValue`).
    ///
    /// stdout is drained in the background **before** waiting for the process to exit. If an interactive profile prints
    /// more than the pipe buffer (64 KB), the child blocks on write and never exits; a design that waits for exit first
    /// loses the whole timeout and then returns nil.
    private static func shellMarkedValue(script: String, argument: String, label: String) -> String? {
        shellMarkedOutput(script: script, arguments: [argument], label: label).flatMap(parseMarkedPath)
    }

    /// Starts the shell and returns all of stdout (marker extraction is up to the caller). A script that returns **several** values
    /// has several marker pairs, which `parseMarkedPath` (first pair only) cannot read, so the raw text is needed.
    private static func shellMarkedOutput(script: String, arguments: [String], label: String) -> String? {
        let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        guard FileManager.default.isExecutableFile(atPath: shell) else { return nil }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: shell)
        process.arguments = ["-ilc", script, "sh"] + arguments
        process.standardInput = FileHandle.nullDevice
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice

        do { try process.run() } catch {
            AppLog.write("\(label) spawn failed: \(error.localizedDescription)")
            return nil
        }

        final class DataBox: @unchecked Sendable { var data = Data() }
        let box = DataBox()
        let drained = DispatchSemaphore(value: 0)
        let handle = output.fileHandleForReading
        DispatchQueue.global().async {
            box.data = handle.readDataToEndOfFile()
            drained.signal()
        }

        let deadline = Date().addingTimeInterval(8)
        while process.isRunning && Date() < deadline { Thread.sleep(forTimeInterval: 0.05) }
        if process.isRunning {
            process.terminate()
            try? handle.close()            // release the reader thread, otherwise it stays blocked forever.
            AppLog.write("\(label) timed out")
            return nil
        }
        // The drain gets the **whole remaining budget**. Even after the shell exits, a background job started by the rc (zsh-async, zinit turbo
        // etc.) may keep the stdout write end open, so EOF comes late. A short separate cap here would give nil to users who got a value
        // under the earlier behavior of waiting for exit indefinitely (a regression seen in practice).
        let remaining = max(0, deadline.timeIntervalSinceNow)
        guard drained.wait(timeout: .now() + remaining) == .success else {
            try? handle.close()
            AppLog.write("\(label) output drain timed out")
            return nil
        }
        return String(data: box.data, encoding: .utf8)
    }

    /// Reads one environment variable from the login shell. A `.app` launched by Finder/launchd does not inherit the shell environment (exports in `~/.zshrc`),
    /// so looking only at the process environment hides a user's value in the app only.
    /// Same technique as PATH resolution (`shellResolve`); spawning a shell has a cost, so callers must cache the result.
    static func shellEnvironmentValue(_ name: String) -> String? {
        // Only ASCII uppercase letters, digits and underscore are allowed in the variable name, to prevent shell injection.
        // `isUppercase`/`isNumber` are Unicode-aware, so `Σ`, Cyrillic `А` and `٣` also pass. They are not shell metacharacters,
        // so no real injection is possible, but this makes the guard's declared range match what it really allows.
        guard isShellSafeEnvironmentName(name) else { return nil }
        // The variable name is passed as a positional argument ($1) and `eval` expands only that name's value. The expansion is not
        // re-parsed, so shell metacharacters in the value come back as is (verified in practice).
        return shellMarkedValue(
            script: #"printf '<<<BIN:%s:BIN>>>' "$(eval printf '%s' \"\$$1\" 2>/dev/null)""#,
            argument: name, label: "\(name) shell env lookup")
    }

    /// Reads **several** environment variables with **one** shell spawn. Calling per name would slow startup
    /// with every added provider (~0.44s measured per shell lookup x number of names). Unset or empty values are left out of the result,
    /// so a missing key in the returned dictionary means "this user does not use this variable".
    static func shellEnvironmentValues(_ names: [String]) -> [String: String] {
        let safe = names.filter(isShellSafeEnvironmentName)
        guard !safe.isEmpty else { return [:] }
        // All names are passed as positional arguments and iterated with `$@`; names are never interpolated into the script, so injection safety
        // matches the single lookup. The name is carried in the marker too, so a value never loses its pairing.
        guard let raw = shellMarkedOutput(
            script: #"for n in "$@"; do printf '<<<BIN:%s:%s:BIN>>>' "$n" "$(eval printf '%s' \"\$$n\" 2>/dev/null)"; done"#,
            arguments: safe, label: "env batch lookup(\(safe.count))")
        else { return [:] }

        var out: [String: String] = [:]
        for name in safe {
            guard let value = parseMarkedValue(raw, name: name) else { continue }
            out[name] = value
        }
        return out
    }

    /// Shell injection guard: ASCII uppercase letters, digits and underscore only.
    /// `isUppercase`/`isNumber` are Unicode-aware, so `Σ`, Cyrillic `А` and `٣` also pass. They are not shell metacharacters,
    /// so no real injection is possible, but this makes the guard's declared range match what it really allows.
    static func isShellSafeEnvironmentName(_ name: String) -> Bool {
        !name.isEmpty
            && name.allSatisfy { $0.isASCII && ($0.isUppercase || $0.isNumber || $0 == "_") }
    }

    /// Extracts only the value of `NAME` from `<<<BIN:NAME:value:BIN>>>`. Profile noise and pairs of other names are ignored.
    /// Why the name goes in the marker: noise printed by an interactive profile may land between pairs,
    /// and pairs are then matched by name, not by order.
    static func parseMarkedValue(_ s: String, name: String) -> String? {
        guard let start = s.range(of: "<<<BIN:\(name):"),
              let end = s.range(of: ":BIN>>>", range: start.upperBound..<s.endIndex)
        else { return nil }
        let value = s[start.upperBound..<end.lowerBound]
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    /// Extracts only the path from `<<<BIN:/path/to/tool:BIN>>>`. Profile noise is ignored.
    static func parseMarkedPath(_ s: String) -> String? {
        guard let start = s.range(of: "<<<BIN:"),
              let end = s.range(of: ":BIN>>>", range: start.upperBound..<s.endIndex) else {
            return nil
        }
        let path = s[start.upperBound..<end.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
        return path.isEmpty ? nil : path
    }
}
