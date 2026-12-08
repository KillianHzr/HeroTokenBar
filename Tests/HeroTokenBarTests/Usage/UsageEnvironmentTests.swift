import XCTest
@testable import HeroTokenBar

/// A GUI app does not inherit the login shell environment. If the override variables that point at usage
/// log locations are read only from the process environment, a user who exports them in `~/.zshrc` silently
/// sees 0 in the app only, while the CLI and tests look fine, so it cannot be reproduced. This suite pins that branch.
final class UsageEnvironmentTests: XCTestCase {

    // MARK: Lookup policy

    /// If the process environment has everything, **no shell is spawned**. Without this guard an implementation
    /// that "always asks the shell first" would pass, and most users, who set no override, would pay the spawn
    /// cost (measured ~0.44s) on every launch.
    func testAllPresentInProcessEnvironmentSkipsShellLookup() {
        var shellCalls: [[String]] = []
        let out = UsageEnvironment.resolve(
            names: ["A_HOME", "B_HOME"],
            processEnvironment: ["A_HOME": "/a", "B_HOME": "/b"],
            shellLookup: { shellCalls.append($0); return [:] })

        XCTAssertEqual(out, ["A_HOME": "/a", "B_HOME": "/b"])
        XCTAssertTrue(shellCalls.isEmpty, "a shell was spawned although the process environment had everything: \(shellCalls)")
    }

    /// If anything is missing, **only the missing names are asked in a single call**. Calling once per name
    /// would slow launch down with every added provider.
    func testMissingNamesBatchedIntoSingleShellLookup() {
        var shellCalls: [[String]] = []
        let out = UsageEnvironment.resolve(
            names: ["A_HOME", "B_HOME", "C_HOME"],
            processEnvironment: ["B_HOME": "/b"],
            shellLookup: {
                shellCalls.append($0)
                return ["A_HOME": "/shell/a", "C_HOME": "/shell/c"]
            })

        XCTAssertEqual(shellCalls.count, 1, "the shell must be queried exactly once: \(shellCalls)")
        XCTAssertEqual(shellCalls.first, ["A_HOME", "C_HOME"], "only the missing names may be passed")
        XCTAssertEqual(out, ["A_HOME": "/shell/a", "B_HOME": "/b", "C_HOME": "/shell/c"])
    }

    /// Trigger branch: the value is **absent** from the process environment and comes only from the shell.
    /// A regression (reading only the process environment) shows up in exactly this case, and a test
    /// with the value present on both sides would pass.
    func testValueVisibleOnlyToLoginShellIsPickedUp() {
        let out = UsageEnvironment.resolve(
            names: ["COPILOT_HOME"],
            processEnvironment: [:],
            shellLookup: { _ in ["COPILOT_HOME": "/Users/someone/relocated"] })

        XCTAssertEqual(out["COPILOT_HOME"], "/Users/someone/relocated",
                       "missed the value that was invisible only to the GUI app")
    }

    /// `export FOO=` does not mean "present". Accepting an empty value would scan a nonexistent path
    /// and silently get 0.
    func testBlankProcessValueFallsBackToShell() {
        let out = UsageEnvironment.resolve(
            names: ["HERMES_HOME"],
            processEnvironment: ["HERMES_HOME": "   "],
            shellLookup: { _ in ["HERMES_HOME": "/real"] })
        XCTAssertEqual(out["HERMES_HOME"], "/real")
    }

    /// A shell that returns only whitespace also counts as unset (same reason as above, opposite direction).
    func testBlankShellValueIsDiscarded() {
        let out = UsageEnvironment.resolve(
            names: ["HERMES_HOME"],
            processEnvironment: [:],
            shellLookup: { _ in ["HERMES_HOME": "  \n "] })
        XCTAssertNil(out["HERMES_HOME"])
    }

    // MARK: Batch marker parsing

    /// With several values there are several marker pairs. Pairs must be matched **by name**, not by order,
    /// so noise printed by an interactive profile in between does not throw them off.
    func testParseMarkedValuePicksPairByNameAcrossNoise() {
        let raw = """
        neofetch banner line
        <<<BIN:A_HOME:/first:BIN>>>oh-my-zsh noise<<<BIN:B_HOME:/second:BIN>>>
        trailing noise
        """
        XCTAssertEqual(BinaryLocator.parseMarkedValue(raw, name: "A_HOME"), "/first")
        XCTAssertEqual(BinaryLocator.parseMarkedValue(raw, name: "B_HOME"), "/second")
        XCTAssertNil(BinaryLocator.parseMarkedValue(raw, name: "C_HOME"), "an unknown name gives nil")
    }

    /// An unset variable comes back empty; an empty string must not be promoted to a value.
    func testParseMarkedValueTreatsEmptyPairAsAbsent() {
        XCTAssertNil(BinaryLocator.parseMarkedValue("<<<BIN:A_HOME::BIN>>>", name: "A_HOME"))
    }

    /// A name that is a prefix of another does not get mixed up with it (`A_HOME` vs `A_HOME_EXTRA`).
    func testParseMarkedValueDoesNotConfusePrefixNames() {
        let raw = "<<<BIN:A_HOME_EXTRA:/extra:BIN>>><<<BIN:A_HOME:/plain:BIN>>>"
        XCTAssertEqual(BinaryLocator.parseMarkedValue(raw, name: "A_HOME_EXTRA"), "/extra")
    }

    // MARK: Shell injection guard

    func testShellSafeEnvironmentNameRejectsInjectionShapes() {
        for good in ["GROK_HOME", "A1_B2", "X"] {
            XCTAssertTrue(BinaryLocator.isShellSafeEnvironmentName(good), good)
        }
        // Lowercase, Unicode capitals, metacharacters and the empty string are all rejected.
        for bad in ["", "grok_home", "A-B", "A B", "A;rm -rf /", "Σ", "А", "٣", "A$B"] {
            XCTAssertFalse(BinaryLocator.isShellSafeEnvironmentName(bad), bad)
        }
    }

    /// If every name is rejected, no shell is spawned and the result is empty immediately.
    func testShellEnvironmentValuesRejectsAllUnsafeNamesWithoutSpawning() {
        XCTAssertTrue(BinaryLocator.shellEnvironmentValues([]).isEmpty)
        XCTAssertTrue(BinaryLocator.shellEnvironmentValues(["bad name", "x"]).isEmpty)
    }

    // MARK: Registry integrity

    /// Reading a usage-location override variable straight from the process environment, bypassing
    /// `UsageEnvironment`, breaks this test. It stops a new provider from repeating that mistake.
    ///
    /// The allowlist holds only things that are not values a user exports in the shell:
    /// - `UsageEnvironment` itself (the only legitimate place to read the process environment)
    /// - `BinaryLocator`: builds the child process environment and reads `SHELL`; values the app uses, not user overrides
    /// - `Tour`: the `DELVE_TOUR` self-visit, a QA-only switch.
    /// - `AppEnv`: the `DELVE_PARITY` live-check flag, a QA-only switch, not a user override.
    func testNoProviderReadsUsageLocationEnvDirectly() throws {
        let allowed: Set<String> = [
            "UsageEnvironment.swift",
            "BinaryLocator.swift",
            "AppStatePaths.swift",
            "AppEnv.swift",
            "Tour.swift",
        ]
        let sources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()    // Usage
            .deletingLastPathComponent()    // HeroTokenBarTests
            .deletingLastPathComponent()    // Tests
            .deletingLastPathComponent()    // repo root
            .appendingPathComponent("Sources/HeroTokenBar")

        var offenders: [String] = []
        let enumerator = try XCTUnwrap(FileManager.default.enumerator(
            at: sources, includingPropertiesForKeys: nil))
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            guard !allowed.contains(url.lastPathComponent) else { continue }
            let text = try String(contentsOf: url, encoding: .utf8)
            for (index, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated()
            where line.contains("ProcessInfo.processInfo.environment[") {
                offenders.append("\(url.lastPathComponent):\(index + 1)")
            }
        }

        XCTAssertTrue(offenders.isEmpty, """
            Usage-location environment variables must be read through UsageEnvironment (a GUI app does not inherit the shell environment).
            Direct reads at: \(offenders.joined(separator: ", "))
            """)
    }

    /// Pins the set of names actually looked up so it cannot drift from the provider overrides.
    func testRegisteredNamesCoverEveryProviderOverride() {
        for name in [
            "CLAUDE_CONFIG_DIR", "OPENCODE_DATA_DIR", "HERMES_HOME", "COPILOT_HOME", "GROK_HOME",
            "CLOUD_CODE_URL", "PI_CODING_AGENT_DIR", "PI_CODING_AGENT_SESSION_DIR",
            "CURSOR_SESSION_TOKEN", "CURSOR_USAGE_API",
            "KIRO_CLI_HOME", "KIRO_HOME", "CURSOR_DATA_DIR",
            "OMP_CODING_AGENT_DIR", "OMO_CODING_AGENT_DIR", "SENPI_CODING_AGENT_DIR",
            "ANTIGRAVITY_TOKEN_FILE", "KIMI_CODE_HOME", "XDG_DATA_HOME",
        ] {
            XCTAssertTrue(UsageEnvironment.names.contains(name), "\(name) is missing from the looked-up names")
        }
        XCTAssertEqual(Set(UsageEnvironment.names).count, UsageEnvironment.names.count, "duplicate names")
        for name in UsageEnvironment.names {
            XCTAssertTrue(BinaryLocator.isShellSafeEnvironmentName(name), "the shell lookup rejects \(name)")
        }
    }

    /// If `environmentPaths("X")` / `UsageEnvironment.value("X")` uses a name outside `names`,
    /// `value` is nil forever (KIRO_CLI_HOME once shipped in that state).
    func testSourceLiteralEnvKeysAreAllRegistered() throws {
        let sources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/HeroTokenBar")
        let pattern = try NSRegularExpression(
            pattern: #"(?:environmentPaths|UsageEnvironment\.value)\("([A-Z][A-Z0-9_]+)"\)"#)
        var missing: [String] = []
        let enumerator = try XCTUnwrap(FileManager.default.enumerator(
            at: sources, includingPropertiesForKeys: nil))
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            let text = try String(contentsOf: url, encoding: .utf8)
            let ns = text as NSString
            for match in pattern.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
                let name = ns.substring(with: match.range(at: 1))
                if !UsageEnvironment.names.contains(name) {
                    missing.append("\(url.lastPathComponent): \(name)")
                }
            }
        }
        XCTAssertTrue(missing.isEmpty, "lookups of names not in `names`: \(missing.joined(separator: ", "))")
    }
}

/// The single rule for whether a store may touch its default (user) file.
final class UserLocationGateTests: XCTestCase {
    func testInjectedPathIsAlwaysLive() {
        let tmp = URL(fileURLWithPath: "/tmp/whatever.json")
        XCTAssertTrue(AppEnv.persistsToUserLocation(injectedFileURL: tmp, isBundledApp: false))
        XCTAssertTrue(AppEnv.persistsToUserLocation(injectedFileURL: tmp, isBundledApp: true))
    }

    func testDefaultPathIsInertUnlessBundled() {
        XCTAssertFalse(AppEnv.persistsToUserLocation(injectedFileURL: nil, isBundledApp: false))
        XCTAssertTrue(AppEnv.persistsToUserLocation(injectedFileURL: nil, isBundledApp: true))
    }

    /// `swift test` is not an app bundle; if that ever changes, the gate above protects nothing.
    func testTestBinaryIsNotABundledApp() {
        XCTAssertFalse(AppEnv.isBundledApp)
    }
}
