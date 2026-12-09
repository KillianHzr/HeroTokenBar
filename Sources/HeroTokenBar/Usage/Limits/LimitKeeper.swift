import AppKit
import Observation

/// Where the limits come from.
struct LimitSources: Sendable {
    /// The `~/.claude` account, then one provider for each other Claude folder.
    var claude: any ClaudeLimitsProviding
    var claudeFolder: @Sendable (URL) -> any ClaudeLimitsProviding
    var logins: @Sendable () -> ClaudeLogins
    /// The claude.ai session keys: nil for the `~/.claude` account.
    var keys: @Sendable (URL?) -> any SessionKeyManaging
    var codex: any CodexLimitsProviding
    var antigravity: any AntigravityLimitsProviding
    var cursor: any CursorLimitsProviding
    var openCodeGo: any OpenCodeGoLimitsProviding
    var grok: any GrokLimitsProviding

    static var installed: LimitSources {
        LimitSources(claude: ChainedLimitsProvider(primary: SessionKeyLimitsProvider(), fallback: OAuthLimitsProvider()),
                     claudeFolder: { ChainedLimitsProvider.forConfigRoot($0) },
                     logins: { ClaudeLogins.installed() },
                     keys: { SessionKeyLimitsProvider(store: $0.map { .forConfigRoot($0) } ?? SessionKeyStore()) },
                     codex: CodexRateLimitsProvider(), antigravity: AntigravityRateLimitsProvider(), cursor: CursorRateLimitsProvider(),
                     openCodeGo: OpenCodeGoRateLimitsProvider(), grok: GrokRateLimitsProvider())
    }
}

/// A Claude account as the player sees it: whose it is, where it lives, and whether it has its key.
struct ClaudeSeat: Sendable, Equatable, Identifiable {
    let id: String
    /// Nil for `~/.claude`.
    let folder: URL?
    let title: String
    /// The folder, in short.
    let place: String
    let key: LimitKeeper.SessionKeyState
    /// The organization the key reads.
    let organization: String?
}

/// Keeps the official limits of every account fresh, when the player wants them. The Keychain is only opened by hand: a read
/// nobody asked for never raises a prompt. A failure keeps the last values and says why they are not fresh.
@MainActor @Observable
final class LimitKeeper {
    private(set) var groups: [LimitGroup] = []
    var isReading: Bool { readers > 0 }
    /// The Claude accounts of this Mac, for the page where their keys are set.
    private(set) var seats: [ClaudeSeat] = []
    private var readers = 0

    /// A read every five minutes: two apps that ask every other minute for the same account are told to slow down. Every half hour
    /// while the screens sleep, and for a Codex nobody uses: each read starts it.
    nonisolated static let interval: TimeInterval = 300
    nonisolated static let slowInterval: TimeInterval = 1800

    /// The tools, in the order they are read and shown.
    private enum Tool: String, CaseIterable {
        case claude = "claude_code", codex, antigravity, cursor, openCode = "opencode", grok

        /// Still read while the screens sleep, when a long task may go on alone.
        static let nightly: [Tool] = [.claude, .codex, .antigravity]
    }

    private struct Kept {
        var answer: (any LimitAnswer)?
        var updated: Date
        var problem: LimitProblem?
    }

    private struct ClaudeAccount {
        let id: String
        /// Nil for `~/.claude`.
        var root: URL?
        var login: SavedClaudeLogin?
        var fallbackTitle: String { root.map { ($0.path as NSString).abbreviatingWithTildeInPath } ?? "~/.claude" }
    }

    /// Whether a tool was used on this Mac lately (`TokenMeter` knows).
    @ObservationIgnored var isUsed: (String) -> Bool = { _ in false }

    @ObservationIgnored private let makeSources: () -> LimitSources
    /// Made at the first read: a keeper nobody starts touches nothing.
    @ObservationIgnored private lazy var sources = makeSources()
    @ObservationIgnored private let clock: () -> Date
    @ObservationIgnored private let displaysAsleep: () -> Bool
    @ObservationIgnored private var isWanted: @MainActor () -> Bool = { true }
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    @ObservationIgnored private var isPolling = false
    @ObservationIgnored private var lastPoll: Date?
    @ObservationIgnored private var lastCodexRead: Date?

    /// By group.
    @ObservationIgnored private var kept: [String: Kept] = [:]
    @ObservationIgnored private var waits: [String: (until: Date, step: TimeInterval)] = [:]
    @ObservationIgnored private var refusedKeys: Set<String> = []
    @ObservationIgnored private var logins = ClaudeLogins()
    @ObservationIgnored private var folderProviders: [String: any ClaudeLimitsProviding] = [:]
    /// Antigravity is here, and the Keychain said nobody is signed in to it.
    @ObservationIgnored private var isAntigravitySignedOut = false
    /// The last read of each tool: the next one waits for it, so that an older answer never lands on a newer one.
    @ObservationIgnored private var turns: [Tool: Task<Bool, Never>] = [:]
    @ObservationIgnored private var isPicture = false
    /// Changes with `forget`: what was asked before is not shown after.
    @ObservationIgnored private var life = 0

    init(sources: @autoclosure @escaping () -> LimitSources = .installed, clock: @escaping () -> Date = { Date() },
         displaysAsleep: @escaping () -> Bool = { CGDisplayIsAsleep(CGMainDisplayID()) != 0 }) {
        makeSources = sources
        self.clock = clock
        self.displaysAsleep = displaysAsleep
    }

    /// For pictures: these groups, and nothing is ever read.
    static func showing(_ groups: [LimitGroup], isReading: Bool = false, seats: [ClaudeSeat] = []) -> LimitKeeper {
        let keeper = LimitKeeper()
        keeper.isWanted = { false }
        keeper.groups = groups
        keeper.seats = seats
        keeper.isPicture = true
        keeper.readers = isReading ? 1 : 0
        return keeper
    }

    // MARK: Now and then

    /// `isWanted` is read each time: while it says no, nothing is opened, asked nor started.
    func start(isWanted: @escaping @MainActor () -> Bool) {
        stop()
        self.isWanted = isWanted
        let timer = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = Self.interval / 10
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        observers = [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification].map {
            NSWorkspace.shared.notificationCenter.addObserver(forName: $0, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick() }
            }
        }
        tick()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        for observer in observers { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
        observers = []
    }

    private func tick() { Task { await poll() } }

    /// One automatic read, if it is time for one.
    func poll() async {
        guard isWanted() else { return }
        let isNight = displaysAsleep()
        if isNight, let lastPoll, clock().timeIntervalSince(lastPoll) < Self.slowInterval { return }
        await readQuietly(isNight ? Tool.nightly : Tool.allCases)
    }

    /// `byHand`: the player asked, so the Keychain may be opened and a wait is cut short. `tool` reads that one only.
    func refresh(byHand: Bool, tool: String? = nil) async {
        let tools = Tool.allCases.filter { tool == nil || $0.rawValue == tool }
        if byHand { await read(tools, byHand: true) } else { await readQuietly(tools) }
    }

    /// Clears what is shown. A wait asked by a server stays.
    func forget() {
        life += 1
        kept = [:]
        groups = []
        refusedKeys = []
        isAntigravitySignedOut = false
        lastCodexRead = nil
        lastPoll = nil
    }

    // MARK: Reading

    private func readQuietly(_ tools: [Tool]) async {
        guard !isPolling, isWanted() else { return }
        isPolling = true
        defer { isPolling = false }
        lastPoll = clock()
        await read(tools, byHand: false)
    }

    private func read(_ tools: [Tool], byHand: Bool) async {
        guard isWanted() else { return }
        readers += 1
        // In the background the system would slow the answers down until they come too late.
        let activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Reading the official limits")
        defer {
            ProcessInfo.processInfo.endActivity(activity)
            readers -= 1
        }
        let life = life
        var mayAsk = byHand
        for tool in tools {
            let asks = mayAsk, before = turns[tool]
            let turn = Task {
                _ = await before?.value
                return counts(life) ? await read(tool, byHand: byHand, mayAsk: asks, life: life) : false
            }
            turns[tool] = turn
            // A prompt closed is an answer: no other one comes after it.
            if await turn.value { mayAsk = false }
        }
    }

    /// Whether an answer asked for in `life` is still wanted.
    private func counts(_ life: Int) -> Bool { life == self.life && isWanted() }

    /// True when the player declined a prompt.
    private func read(_ tool: Tool, byHand: Bool, mayAsk: Bool, life: Int) async -> Bool {
        let sources = sources
        switch tool {
        case .claude: return await readClaude(mayAsk: mayAsk, life: life)
        case .codex:
            let isIdle = !isUsed(tool.rawValue) && (kept[tool.rawValue]?.answer as? CodexRateLimitStatus)?.isUsed != true
            if !byHand, isIdle, let lastCodexRead, clock().timeIntervalSince(lastCodexRead) < Self.slowInterval { return false }
            lastCodexRead = clock()
            return await take(tool, life) { try await sources.codex.fetch() }
        case .antigravity:
            return await take(tool, life) {
                guard await sources.antigravity.isPresent() else { return nil }
                return try await sources.antigravity.fetch(allowKeychainPrompt: mayAsk)
            }
        case .cursor: return await take(tool, life) { try await sources.cursor.fetch() }
        case .openCode: return await take(tool, life) { try await sources.openCodeGo.fetch() }
        case .grok: return await take(tool, life) { try await sources.grok.fetch() }
        }
    }

    /// No answer and no failure: the tool is not here, or nobody is signed in to it.
    private func take(_ tool: Tool, _ life: Int, _ fetch: @Sendable () async throws -> (any LimitAnswer)?) async -> Bool {
        let id = tool.rawValue
        var isDeclined = false
        do {
            let answer = try await fetch()
            guard counts(life) else { return false }
            kept[id] = answer.map { Kept(answer: $0, updated: clock()) }
            if tool == .antigravity { isAntigravitySignedOut = false }
            AppLog.writeIfChanged("limits-\(id)", "limits \(id): \(answer == nil ? "none" : "read")")
        } catch {
            guard counts(life) else { return false }
            isDeclined = LimitsError.isPromptDeclined(error)
            if tool == .antigravity, error as? LimitsError == .keychainUnavailable(errSecItemNotFound) { isAntigravitySignedOut = true }
            // The others only tell they are signed in by answering, or by refusing the login they have.
            fail(id, error, isSignedIn: tool == .antigravity && !isAntigravitySignedOut)
        }
        publish()
        return isDeclined
    }

    private var claudeAccounts: [ClaudeAccount] {
        [ClaudeAccount(id: Tool.claude.rawValue, login: logins.main)]
            + logins.folders.map { ClaudeAccount(id: Self.claudeID($0.root), root: $0.root, login: $0.login) }
    }

    /// `claude_code` for `~/.claude`, then one id a folder: the same everywhere the accounts are told apart.
    nonisolated static func claudeID(_ root: URL?) -> String {
        Tool.claude.rawValue + (root.map { "." + ClaudeAccountRoots.pathKey(for: $0) } ?? "")
    }

    private func claudeProvider(_ root: URL?) -> any ClaudeLimitsProviding {
        guard let root else { return sources.claude }
        let id = Self.claudeID(root), provider = folderProviders[id] ?? sources.claudeFolder(root)
        folderProviders[id] = provider
        return provider
    }

    /// Each account in turn, with its own token, its own wait and its own failures.
    private func readClaude(mayAsk: Bool, life: Int) async -> Bool {
        let sources = sources
        let found = await Task.detached(priority: .utility) {
            let logins = sources.logins()
            let roots = [nil] + logins.folders.map { Optional($0.root) }
            return (logins: logins, keyed: Set(roots.filter { sources.keys($0).credential() != nil }))
        }.value
        guard counts(life) else { return false }
        logins = found.logins
        let accounts = claudeAccounts, ids = Set(accounts.map(\.id))
        for id in Set(kept.keys).union(waits.keys).union(folderProviders.keys) where id.hasPrefix(Tool.claude.rawValue) && !ids.contains(id) {
            (kept[id], waits[id], folderProviders[id]) = (nil, nil, nil)
        }

        var asks = mayAsk, isDeclined = false
        for account in accounts {
            let id = account.id
            if !asks, let wait = waits[id], clock() < wait.until { continue }
            // A session key for the main account was chosen to avoid the prompts: the folders never raise one then.
            let canAsk = account.root == nil || !found.keyed.contains(nil)
            do {
                var status = try await claudeProvider(account.root).fetch(allowKeychainPrompt: asks && canAsk)
                guard counts(life) else { return isDeclined }
                status.fillIdentity(from: account.login?.identity)
                kept[id] = Kept(answer: status, updated: clock())
                waits[id] = nil
                refusedKeys.remove(id)
                AppLog.writeIfChanged("limits-\(id)", "limits \(id): read")
            } catch {
                guard counts(life) else { return isDeclined }
                if LimitsError.isPromptDeclined(error) { (asks, isDeclined) = (false, true) }
                if case LimitsError.rateLimited(let retryAfter) = error {
                    let step = LimitsBackoff.next(after: waits[id]?.step ?? 0)
                    waits[id] = (clock().addingTimeInterval(retryAfter ?? step), step)
                }
                if error as? LimitsError == .sessionKeyInvalid { refusedKeys.insert(id) } else if LimitsError.isRejection(error) { refusedKeys.remove(id) }
                fail(id, error, isSignedIn: account.login != nil || found.keyed.contains(account.root))
                // A permission nobody can give is not worth asking for.
                if !canAsk, let entry = kept[id], entry.answer == nil, entry.problem == .needsPermission { kept[id] = nil }
            }
            publish()
        }
        // A folder gone is not shown any more, even when every account waits.
        publish()
        showSeats()
        return isDeclined
    }

    // MARK: What is shown

    private func fail(_ id: String, _ error: any Error, isSignedIn: Bool) {
        AppLog.writeIfChanged("limits-\(id)", "limits \(id): \(LimitsError.summary(of: error))")
        let old = kept[id], known = error as? LimitsError
        let isGone = !isSignedIn && (known == .keychainUnavailable(errSecItemNotFound) || known == .credentialMissingAccountOAuth)
        let wasExpired = old?.problem == .expired
        guard old?.answer != nil || isSignedIn || LimitsError.isRejection(error) || (wasExpired && !isGone) else {
            kept[id] = nil
            return
        }
        // A refused login stays refused until it works again, whatever else goes wrong meanwhile.
        let problem = wasExpired ? .expired : problem(of: error, id)
        kept[id] = Kept(answer: old?.answer, updated: old?.answer == nil ? clock() : old?.updated ?? clock(), problem: problem)
    }

    private func problem(of error: any Error, _ id: String) -> LimitProblem {
        if LimitsError.isRejection(error) { return .expired }
        switch error as? LimitsError {
        case .sessionKeyInvalid, .sessionKeyNoOrganization, .credentialMissingAccountOAuth, .keychainUnavailable(errSecItemNotFound): return .expired
        case .keychainInteractionNotAllowed, .keychainUnavailable: return .needsPermission
        case .rateLimited(let retryAfter): return .rateLimited(until: waits[id]?.until ?? retryAfter.map { clock().addingTimeInterval($0) })
        default: return .unreachable
        }
    }

    private func publish() {
        let now = clock()
        func group(_ tool: Tool, _ id: String) -> LimitGroup? {
            guard let entry = kept[id] else { return nil }
            let windows = entry.answer?.windows(at: now) ?? []
            guard !windows.isEmpty || entry.problem != nil else { return nil }
            return LimitGroup(id: id, tool: tool.rawValue, windows: windows, updated: entry.updated, problem: entry.problem)
        }
        var owners = Set<String>(), claude: [LimitGroup] = []
        for account in claudeAccounts {
            var who = kept[account.id]?.answer as? ClaudeLimitStatus
            if who == nil {
                who = ClaudeLimitStatus()
                who?.fillIdentity(from: account.login?.identity)
            }
            let shown = group(.claude, account.id)
            guard shown != nil || account.root == nil else { continue }
            // The same account signed in from two folders is shown once, the main one first.
            if let key = who?.accountKey, !owners.insert(key).inserted { continue }
            guard var shown else { continue }
            shown.account = who?.accountTitle ?? account.fallbackTitle
            shown.plan = (kept[account.id]?.answer as? ClaudeLimitStatus)?.planDisplay
            claude.append(shown)
        }
        if claude.count == 1 { claude[0].account = nil }
        let all = claude + Tool.allCases.filter { $0 != .claude }.compactMap { group($0, $0.rawValue) }
        if groups != all { groups = all }
    }
}

// MARK: Session keys

/// A claude.ai session key reads a Claude account without the Keychain, on its own. Each account has its own: `folder` nil is
/// the `~/.claude` one.
extension LimitKeeper {
    enum SessionKeyState: Sendable { case none, saved, refused }

    /// Looks for the accounts: Claude Code's own files and the keys kept here, no keychain, no network.
    func findSeats() async {
        guard !isPicture else { return }
        let sources = sources
        logins = await Task.detached(priority: .userInitiated) { sources.logins() }.value
        showSeats()
    }

    private func showSeats() {
        seats = claudeAccounts.compactMap { account in
            var who = ClaudeLimitStatus()
            who.fillIdentity(from: account.login?.identity)
            let state = sessionKeyState(folder: account.root)
            // Nobody ever signed in to the usual folder: nothing to show, unless it has a key.
            guard account.root != nil || account.login != nil || state != .none else { return nil }
            return ClaudeSeat(id: account.id, folder: account.root, title: who.accountTitle ?? account.fallbackTitle, place: account.fallbackTitle, key: state, organization: sources.keys(account.root).credential()?.organizationID)
        }
    }

    /// What the saved key can read: a person may belong to several organizations.
    func organizations(folder: URL? = nil) async throws -> [SessionKeyOrganization] {
        guard !isPicture, let key = sources.keys(folder).credential()?.key else { throw LimitsError.sessionKeyMissing }
        return try await checkSessionKey(key, folder: folder)
    }

    func choose(organization: String, folder: URL? = nil) async throws {
        guard let key = sources.keys(folder).credential()?.key else { throw LimitsError.sessionKeyMissing }
        try sources.keys(folder).save(key: key, organizationID: organization)
        await sessionKeyChanged(folder)
    }

    func sessionKeyState(folder: URL? = nil) -> SessionKeyState {
        guard sources.keys(folder).credential() != nil else { return .none }
        return refusedKeys.contains(Self.claudeID(folder)) ? .refused : .saved
    }

    /// The organizations a pasted key can read, which proves that it works. Throws a `LimitsError` that says what is wrong.
    func checkSessionKey(_ raw: String, folder: URL? = nil) async throws -> [SessionKeyOrganization] {
        let key = try SessionKeyStore.normalize(raw)
        do {
            let found = try await sources.keys(folder).organizations(sessionKey: key)
            if found.isEmpty { throw LimitsError.sessionKeyNoOrganization }
            return found
        } catch LimitsError.httpStatus(403) {
            throw LimitsError.sessionKeyInvalid
        }
    }

    /// Checks the key, saves it, then reads the account with it. Without `organization`: the one the folder is signed in to,
    /// else one in use.
    func saveSessionKey(_ raw: String, organization: String? = nil, folder: URL? = nil) async throws {
        let found = try await checkSessionKey(raw, folder: folder)
        let signedIn = logins.folders.first { $0.root == folder }?.login?.identity?.organizationID
        let usual = found.first { $0.id == signedIn } ?? found.first(where: \.hasUsageData) ?? found.first
        guard let picked = organization == nil ? usual : found.first(where: { $0.id == organization }) else { throw LimitsError.sessionKeyNoOrganization }
        try sources.keys(folder).save(key: raw, organizationID: picked.id)
        await sessionKeyChanged(folder)
    }

    func clearSessionKey(folder: URL? = nil) async {
        sources.keys(folder).clear()
        await sessionKeyChanged(folder)
    }

    /// What was held against the former key goes with it.
    private func sessionKeyChanged(_ folder: URL?) async {
        let id = Self.claudeID(folder)
        claudeProvider(folder).sessionKeyChanged()
        waits[id] = nil
        if refusedKeys.remove(id) != nil { kept[id]?.problem = nil }
        publish()
        showSeats()
        await read([.claude], byHand: false)
    }
}
