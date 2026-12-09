import CryptoKit
import Foundation

/// Who a Claude login belongs to.
struct AccountIdentity: Equatable, Sendable {
    let email: String
    let organizationName: String?
    /// As the server names it today. The login saved by Claude Code does not have it.
    var planDisplayName: String? = nil
    var organizationID: String? = nil
}

/// What Claude Code wrote about a login in its folder. `identity` is nil when it left no email.
struct SavedClaudeLogin: Sendable {
    var identity: AccountIdentity?
}

/// The Claude logins of this Mac, as Claude Code's own files tell: no network, no Keychain.
struct ClaudeLogins: Sendable {
    struct Folder: Sendable {
        let root: URL
        var login: SavedClaudeLogin?
    }

    /// `~/.claude`.
    var main: SavedClaudeLogin?
    /// The other config folders (`CLAUDE_CONFIG_DIR`), each with its own account and its own limits.
    var folders: [Folder] = []

    /// The app bundle only: a test never looks at the developer's own logins. May ask the login shell for its variables, once.
    static func installed(isBundledApp: Bool = AppEnv.isBundledApp,
                          home: URL = FileManager.default.homeDirectoryForCurrentUser,
                          configDirValue: () -> String? = { ClaudeAccountRoots.configured(shell: LocalUsageReader.shellAwareClaudeConfigDir()) }) -> ClaudeLogins {
        guard isBundledApp else { return ClaudeLogins() }
        let roots = ClaudeAccountRoots.signedIn(home: home, configDirValue: configDirValue())
        return ClaudeLogins(main: ClaudeAccountRoots.savedLogin(in: home),
                            folders: roots.map { Folder(root: $0, login: ClaudeAccountRoots.savedLogin(in: $0)) })
    }
}

extension ClaudeAccountRoots {
    /// The folders the login shell exports, taken as they are, then the `~/.claude-*` and `~/.claude_*` ones somebody is
    /// signed in to. The default folder is never among them.
    static func signedIn(home: URL, configDirValue: String?) -> [URL] {
        var seen = Set<String>()
        var out = roots(from: configDirValue, home: home).filter { seen.insert($0.path).inserted }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: home.path)) ?? []
        for name in names.sorted() where name.hasPrefix(".claude-") || name.hasPrefix(".claude_") {
            let url = home.appendingPathComponent(name, isDirectory: true).standardizedFileURL
            if savedLogin(in: url) != nil, seen.insert(url.path).inserted { out.append(url) }
        }
        return out
    }

    /// The login in the `.claude.json` of `folder`: a config folder, or the home folder for the default login. Nil when
    /// nobody is signed in there.
    static func savedLogin(in folder: URL) -> SavedClaudeLogin? {
        savedLogins.login(file: folder.appendingPathComponent(".claude.json"))
    }

    private static let savedLogins = SavedLoginCache()

    /// `.claude.json` also keeps the state of every project and grows with use: it is parsed again only when it changed.
    private final class SavedLoginCache: @unchecked Sendable {
        private struct Hit {
            let changed: Date
            let size: Int
            let login: SavedClaudeLogin?
        }

        private let lock = NSLock()
        private var hits: [String: Hit] = [:]

        func login(file: URL) -> SavedClaudeLogin? {
            guard let values = try? file.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]),
                  let changed = values.contentModificationDate else { return nil }
            let size = values.fileSize ?? 0
            if let hit = lock.withLock({ hits[file.path] }), hit.changed == changed, hit.size == size { return hit.login }
            let login = Self.read(file)
            lock.withLock { hits[file.path] = Hit(changed: changed, size: size, login: login) }
            return login
        }

        private static func read(_ file: URL) -> SavedClaudeLogin? {
            guard let data = try? Data(contentsOf: file),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let account = json["oauthAccount"] as? [String: Any] else { return nil }
            func text(_ key: String) -> String? { (account[key] as? String).flatMap { $0.isEmpty ? nil : $0 } }
            guard let email = text("emailAddress") else { return SavedClaudeLogin() }
            return SavedClaudeLogin(identity: AccountIdentity(email: email, organizationName: text("organizationName"),
                                                              organizationID: text("organizationUuid")))
        }
    }

    /// The Keychain items Claude Code may use for a folder set through `CLAUDE_CONFIG_DIR`: the usual name, then eight
    /// digits of the hash of the variable as it was written. It is not normalized, so the folder is also tried the way a
    /// shell completes it, with a slash at the end.
    static func keychainServices(for root: URL) -> [String] {
        let path = root.standardizedFileURL.path
        return [path, path + "/"].map { "\(OAuthCredentialData.claudeKeychainService)-\(hashPrefix($0))" }
    }

    /// The folder's own short name, so that no path ends up in a file name or an identifier.
    static func pathKey(for root: URL) -> String { hashPrefix(root.standardizedFileURL.path) }

    private static func hashPrefix(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).prefix(4).map { String(format: "%02x", $0) }.joined()
    }

    static func credentialsFileURL(for root: URL) -> URL { root.appendingPathComponent(".credentials.json") }
}
