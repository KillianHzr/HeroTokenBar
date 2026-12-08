import Foundation

/// Runtime environment detection, defined in one place so duplicated gates cannot drift apart.
enum AppEnv {
    /// Whether we run as a proper `.app` bundle. Single gate for side effects that only make sense in the real app
    /// (keychain reads, production log writes). False under `swift test` and a raw dev binary.
    /// Checks both bundleIdentifier (Info.plist) and the path suffix; both are true only in the real app.
    static var isBundledApp: Bool {
        Bundle.main.bundleIdentifier != nil && Bundle.main.bundlePath.hasSuffix(".app")
    }

    /// `DELVE_PARITY=1`, a QA run where live endpoints are allowed (the same flag the smoke
    /// tests already use). Only ever opens a gate that `isBundledApp` keeps closed.
    static var isParityRun: Bool {
        ProcessInfo.processInfo.environment["DELVE_PARITY"] == "1"
    }

    /// `DELVE_UPDATE_FEED=<folder>`: a folder that plays GitHub, to rehearse an update.
    static var updateFeed: URL? {
        ProcessInfo.processInfo.environment["DELVE_UPDATE_FEED"].map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    /// `DELVE_UPDATE_NOW=1`, with a feed of its own only: the rehearsal presses the button itself.
    static var updatesAtOnce: Bool { updateFeed != nil && ProcessInfo.processInfo.environment["DELVE_UPDATE_NOW"] == "1" }

    /// Lets a test drive a provider's real network code against a stubbed transport (URLProtocol, an
    /// injected URLSession). Set it in the test and reset it in `defer`.
    nonisolated(unsafe) static var allowLiveFetchForTesting = false

    /// Whether a network client may send the user's credentials to a live endpoint. Closed under
    /// `swift test` and for a raw `swift build` binary: a test that does not inject a stub would
    /// otherwise call Google or Cursor with the real login found on the machine
    /// (`~/.claude/.credentials.json`, the Antigravity token file, Cursor's `state.vscdb`).
    /// Put the check at the network boundary, not before the credential read, so the Keychain path
    /// tests keep observing real reads.
    static var allowsLiveLimitsFetch: Bool {
        isBundledApp || isParityRun || allowLiveFetchForTesting
    }

    /// Whether a store may read and write its file. Always true for an injected path, which is how
    /// tests check persistence against a temporary file. A store that fell back to its default
    /// (user) path persists only in the app bundle, so `swift test` never reads or rewrites the
    /// user's real files there. Keep this rule here instead of copying it into each store.
    static func persistsToUserLocation(injectedFileURL: URL?,
                                       isBundledApp: Bool = AppEnv.isBundledApp) -> Bool {
        injectedFileURL != nil || isBundledApp
    }
}
