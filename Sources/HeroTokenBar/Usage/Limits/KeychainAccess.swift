import Foundation
import LocalAuthentication
import Security

/// The one way to the Keychain.
///
/// `allowKeychainPrompt: false` does not mean "ask quietly", it means "do not look at all": even a query without
/// interface can raise the password dialog of a locked or unapproved login keychain. Every query passes here so that a
/// test can count them, and find none on the automatic path.
enum KeychainReader {
    nonisolated(unsafe) private(set) static var queryCount = 0
    /// Plays the Keychain in a test. Set back to nil in `tearDown`.
    nonisolated(unsafe) static var copyMatchingForTesting: (([String: Any], inout CFTypeRef?) -> OSStatus)?

    static func resetQueryCountForTesting() { queryCount = 0 }

    static func copyMatching(_ query: [String: Any], _ result: inout CFTypeRef?) -> OSStatus {
        queryCount += 1
        if let copyMatchingForTesting { return copyMatchingForTesting(query, &result) }
        // Outside the app nobody pressed anything: the real Keychain stays closed.
        guard AppEnv.isBundledApp || AppEnv.isParityRun else { return errSecNotAvailable }
        return SecItemCopyMatching(query as CFDictionary, &result)
    }
}

/// Makes a query fail rather than show a dialog.
enum KeychainNoUIQuery {
    static let uiFailPolicy = resolveUIFailPolicy()

    static func apply(to query: inout [String: Any]) {
        let context = LAContext()
        context.interactionNotAllowed = true
        query[kSecUseAuthenticationContext as String] = context
        // Some old Keychain items can still prompt without the former policy, deprecated, hence looked up by name.
        query[kSecUseAuthenticationUI as String] = uiFailPolicy as CFString
    }

    private static func resolveUIFailPolicy() -> String {
        guard let handle = dlopen("/System/Library/Frameworks/Security.framework/Security", RTLD_NOW) else { return "u_AuthUIF" }
        defer { dlclose(handle) }
        guard let symbol = dlsym(handle, "kSecUseAuthenticationUIFail") else { return "u_AuthUIF" }
        return (symbol.assumingMemoryBound(to: CFString?.self).pointee as String?) ?? "u_AuthUIF"
    }
}
