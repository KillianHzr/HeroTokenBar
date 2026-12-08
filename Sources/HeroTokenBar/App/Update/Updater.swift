import AppKit
import Observation

/// Looks for a newer version now and then, and installs it when the player says so: one press, the game comes back new.
@MainActor @Observable
final class Updater {
    enum State: Equatable {
        case idle, checking
        /// Asked, and this is the latest.
        case current
        case available(Release)
        case downloading(Release), installing(Release)
        /// Nobody answered, or what came was not right. With a release, it can be tried again.
        case failed(Release?, Problem)
    }

    enum Problem: Equatable { case unreachable, damaged, cannotWrite }

    private(set) var state = State.idle

    @ObservationIgnored private let feeds: [any ReleaseFeed]
    @ObservationIgnored private let version: String
    @ObservationIgnored private let app: URL
    @ObservationIgnored private let identifier: String
    /// The feed that answered: the archive comes from the same place.
    @ObservationIgnored private var source: (any ReleaseFeed)?
    @ObservationIgnored private var timer: Timer?
    /// The last thing before leaving for the new version.
    @ObservationIgnored var onReady: () -> Void = {}

    static let pause: TimeInterval = 6 * 3600

    init(feeds: [any ReleaseFeed] = [], version: String = AppInfo.version, app: URL = Bundle.main.bundleURL, identifier: String = Bundle.main.bundleIdentifier ?? "") {
        self.feeds = feeds
        self.version = version
        self.app = app
        self.identifier = identifier
    }

    /// The real one: the web first, then the player's own GitHub.
    static func live() -> Updater {
        guard AppEnv.isBundledApp else { return Updater() }
        return Updater(feeds: AppEnv.updateFeed.map { [FolderFeed(folder: $0)] } ?? [WebFeed(), CommandLineFeed()])
    }

    /// `isWanted` is read each time: the player may change their mind.
    func start(isWanted: @escaping @MainActor () -> Bool) {
        guard !feeds.isEmpty else { return }
        if isWanted() { Task { await check(quietly: true) } }
        timer = Timer.scheduledTimer(withTimeInterval: Updater.pause, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { if isWanted() { Task { await self?.check(quietly: true) } } }
        }
    }

    /// `quietly`: nobody asked, so silence is no news.
    func check(quietly: Bool = false) async {
        switch state {
        case .checking, .downloading, .installing: return
        default: break
        }
        let before = state
        if !quietly { state = .checking }
        for feed in feeds {
            guard let data = try? await feed.latest(), let release = Release(data) else { continue }
            source = feed
            state = Release.isNewer(release.version, than: version) ? .available(release) : .current
            return
        }
        state = quietly ? before : .failed(nil, .unreachable)
    }

    /// Downloads, checks, puts in place, and leaves: the new one opens by itself.
    func install() async {
        let release: Release
        switch state {
        case .available(let found), .failed(let found?, _): release = found
        default: return
        }
        guard let source else { return }
        state = .downloading(release)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("HeroTokenBar-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let archive = folder.appendingPathComponent(Release.archive)
            do { try await source.download(release, to: archive) } catch {
                AppLog.write("update \(release.version): download failed, \(error)")
                state = .failed(release, .unreachable)
                return
            }
            state = .installing(release)
            let app = app, identifier = identifier
            try await Task.detached(priority: .userInitiated) {
                try Installer.swap(Installer.unpack(archive, release, identifier: identifier, in: folder), into: app)
            }.value
            AppLog.write("update \(release.version) installed")
            onReady()
        } catch {
            AppLog.write("update \(release.version) refused: \(error)")
            state = .failed(release, error as? Installer.Failure == .cannotWrite ? .cannotWrite : .damaged)
        }
    }

    /// For pictures.
    static func showing(_ state: State) -> Updater {
        let updater = Updater()
        updater.state = state
        return updater
    }
}
