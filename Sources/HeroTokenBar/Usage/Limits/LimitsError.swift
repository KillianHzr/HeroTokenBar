import Foundation
import Security

enum LimitsError: Error, Equatable {
    /// A live call outside the app bundle (`swift test`, a raw binary). See `AppEnv.allowsLiveLimitsFetch`.
    case liveFetchNotPermitted
    case keychainUnavailable(OSStatus)
    /// The login is in the Keychain and nobody asked by hand.
    case keychainInteractionNotAllowed
    case credentialFormat
    /// The credentials hold logins of MCP servers only, not the Claude account's: sign in again.
    case credentialMissingAccountOAuth
    case httpStatus(Int)
    /// 429, with the server's `Retry-After` in seconds if it gave one.
    case rateLimited(retryAfter: TimeInterval?)

    // claude.ai session keys (`SessionKeyLimitsProvider`)

    /// No key saved: the usual case, the chain goes on to the OAuth login.
    case sessionKeyMissing
    case sessionKeyMalformed
    /// The key is dead. claude.ai refuses it with a 401 or a 403.
    case sessionKeyInvalid
    /// The key works, but no organization lets it read its limits.
    case sessionKeyNoOrganization

    static func isRejection(_ error: any Error) -> Bool {
        guard case LimitsError.httpStatus(let status) = error else { return false }
        return status == 401 || status == 403
    }

    /// The player closed the Keychain prompt, or failed it.
    static func isPromptDeclined(_ error: any Error) -> Bool {
        guard case LimitsError.keychainUnavailable(let status) = error else { return false }
        return status == errSecUserCanceled || status == errSecAuthFailed
    }

    /// What the log may say of a failure: never an address, an answer nor anything that looks like a key.
    static func summary(of error: any Error) -> String {
        switch error {
        case let error as LimitsError: "\(error)"
        case let error as JSONRPCProcess.Failure: redacted(error.description)
        case let error as URLError: "network \(error.code.rawValue)"
        case is DecodingError: "unexpected answer"
        default: "\(type(of: error))"
        }
    }

    static func redacted(_ text: String) -> String {
        text.replacingOccurrences(of: #"[A-Za-z0-9_\-\.~+/=%]{20,}"#, with: "[...]", options: .regularExpression)
    }
}

/// How long to wait after a 429.
enum LimitsBackoff {
    /// Five minutes, doubled each time, an hour at most. A `Retry-After` goes first.
    static func next(after current: TimeInterval) -> TimeInterval { current == 0 ? 300 : min(current * 2, 3600) }

    /// `Retry-After` in seconds, an hour at most. A date or nonsense gives nil: the usual wait.
    static func retryAfter(_ response: HTTPURLResponse) -> TimeInterval? {
        guard let raw = response.value(forHTTPHeaderField: "Retry-After"),
              let seconds = TimeInterval(raw.trimmingCharacters(in: .whitespaces)), seconds > 0 else { return nil }
        return min(seconds, 3600)
    }
}
