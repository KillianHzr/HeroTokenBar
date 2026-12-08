import Foundation

/// Single lookup point for the environment variables **the user exports in their shell** that point at usage log locations.
///
/// A `.app` launched by Finder/launchd does not inherit the login shell environment. So a user who put
/// `export COPILOT_HOME=...` in `~/.zshrc` sees normal usage from the CLI, but empty or low usage in the app only,
/// and nothing in the app can tell them or fix it. If a provider reads only the process environment,
/// that state silently persists.
///
/// When a new provider uses a location-override environment variable, **only add its name to `names`**: lookups
/// are batched into one shell spawn, so startup cost stays the same as providers grow.
///
/// Not listed here: values the app uses itself (`SHELL`, `PATH`) and dev/QA-only overrides (`DELVE_STATE_DIR`).
/// Those are not the problem of a user exporting in the shell where the app cannot see it.
enum UsageEnvironment {

    /// Names to look up in the shell. Canonical list of per-provider override names.
    static let names = [
        "CLAUDE_CONFIG_DIR",   // Claude CLI config directory (comma separated for several)
        "OPENCODE_DATA_DIR",   // OpenCode data directory
        "HERMES_HOME",         // Hermes home
        "COPILOT_HOME",        // Copilot CLI home
        "XDG_DATA_HOME",       // Devin honors this instead of ~/.local/share for its devin data root.
        "GROK_HOME",           // Grok CLI home
        "CLOUD_CODE_URL",      // Override of the Google CloudCode Quota API endpoint
        "PI_CODING_AGENT_DIR", // pi config/session base directory
        "PI_CODING_AGENT_SESSION_DIR", // pi session directory override
        "CURSOR_SESSION_TOKEN", // Cursor dashboard API session override
        "CURSOR_USAGE_API",    // Cursor dashboard API disable switch (`0` = off)
        "KIRO_CLI_HOME",       // pre-2.20 Kiro SQLite home (kiro-cli)
        "KIRO_HOME",           // ~/.kiro, JSONL sessions live under <this>/sessions
        "CURSOR_DATA_DIR",     // Cursor user-data dir override
        "OMP_CODING_AGENT_DIR", // omp (oh-my-pi) config/session base directory
        "OMO_CODING_AGENT_DIR", // omo/senpi agent home (current install default ~/.omo/agent)
        "SENPI_CODING_AGENT_DIR", // senpi agent home (documented default ~/.senpi/agent)
        "ANTIGRAVITY_TOKEN_FILE", // Antigravity OAuth token file override
        "KIMI_CODE_HOME",      // Kimi Code data root, sessions live under <this>/sessions
    ]

    /// Value of `name`. The process environment wins; otherwise the value read from the login shell is used.
    /// An empty string counts as unset (`export FOO=` does not mean "it is here").
    static func value(_ name: String) -> String? { resolved[name] }

    /// Looked up once per process lifetime. Environment variables do not change while the app runs, so no TTL is needed,
    /// and misses are cached too (a key absent from `resolved` is the negative cache); retrying would make the many users
    /// who set no value pay a shell spawn on every refresh.
    /// `static let` is lazy and once-only, so it is both the cache and the synchronization.
    private static let resolved: [String: String] = resolve(
        names: names,
        processEnvironment: ProcessInfo.processInfo.environment,
        shellLookup: BinaryLocator.shellEnvironmentValues)

    /// The lookup policy itself, split out so it can be injected and tests can walk both branches:
    /// if the process environment has everything, **no shell** is started; if anything is missing, one shell is started for the missing ones only.
    /// A real shell spawn cannot be reproduced in tests, so without checking this branch,
    /// a regression back to "just read the process environment" would pass everything.
    static func resolve(
        names: [String],
        processEnvironment: [String: String],
        shellLookup: ([String]) -> [String: String]) -> [String: String]
    {
        var out: [String: String] = [:]
        var missing: [String] = []
        for name in names {
            // An empty value (`export FOO=`) is treated as unset: if taken as present, that user would scan a nonexistent
            // path and silently get 0.
            if let v = processEnvironment[name],
               !v.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                out[name] = v
            } else {
                missing.append(name)
            }
        }
        // Most users (launched from a terminal, no override) end here: no shell is started.
        guard !missing.isEmpty else { return out }

        for (name, value) in shellLookup(missing)
        where !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            out[name] = value
        }
        return out
    }
}
