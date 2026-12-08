import XCTest
@testable import HeroTokenBar

@MainActor
final class UpdateTests: XCTestCase {
    private let files = FileManager.default
    private let identifier = "test.herotokenbar"
    private var root = URL(fileURLWithPath: "/")

    override func setUp() async throws {
        root = files.temporaryDirectory.appendingPathComponent("update-\(UUID().uuidString)", isDirectory: true)
        try files.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.appendingPathComponent("apps").path)
        try? files.removeItem(at: root)
    }

    // MARK: For real

    /// An older game someone downloaded, updated over the web without any account, the way the button does it. Asked for by hand:
    /// `DELVE_LIVE_UPDATE=<an older HeroTokenBar.app> swift test --filter testAnOlderGameBecomesTheLatest`.
    func testAnOlderGameBecomesTheLatest() async throws {
        guard let path = ProcessInfo.processInfo.environment["DELVE_LIVE_UPDATE"] else { throw XCTSkip("asks GitHub") }
        func version(_ app: URL) throws -> String {
            let info = try PropertyListSerialization.propertyList(from: Data(contentsOf: app.appendingPathComponent("Contents/Info.plist")), format: nil) as? [String: Any]
            return try XCTUnwrap(info?["CFBundleShortVersionString"] as? String)
        }
        // A copy of it: the one given stays as it is.
        let app = root.appendingPathComponent("HeroTokenBar.app")
        try files.copyItem(at: URL(fileURLWithPath: path), to: app)
        let before = try version(app), updater = Updater(feeds: [WebFeed()], version: before, app: app, identifier: "io.github.killianhzr.herotokenbar")
        var isReady = false
        updater.onReady = { isReady = true }
        await updater.check()
        guard case .available(let release) = updater.state else { return XCTFail("\(updater.state)") }
        XCTAssertFalse(release.notes.isEmpty)
        await updater.install()
        XCTAssertTrue(isReady, "\(updater.state)")
        XCTAssertEqual(try version(app), release.version)
        XCTAssertNoThrow(try Command.run("/usr/bin/codesign", ["--verify", "--deep", "--strict", app.path]))
        print("updated:", before, "to", release.version)
    }

    // MARK: Told by GitHub

    private func answer(_ version: String, digest: String?, name: String = Release.archive) -> Data {
        let asset: [String: Any] = ["name": name, "digest": digest.map { "sha256:" + $0 } ?? NSNull(), "browser_download_url": "https://github.com/KillianHzr/HeroTokenBar/releases/download/v\(version)/\(name)"]
        return try! JSONSerialization.data(withJSONObject: ["tag_name": "v" + version, "body": Release.notes(of: Changelog.all[0]), "assets": [asset]])
    }

    func testAReleaseIsRead() throws {
        let digest = String(repeating: "ab", count: 32), release = try XCTUnwrap(Release(answer("3.1.0", digest: digest)))
        XCTAssertEqual(release.version, "3.1.0")
        XCTAssertEqual(release.digest, digest)
        for language in Language.allCases { XCTAssertEqual(release.notes[language], Changelog.all[0].entries.map { $0.text.in(language) }) }
        XCTAssertNil(Release(answer("3.1.0", digest: nil)), "nothing to check it with")
        XCTAssertNil(Release(answer("3.1.0", digest: digest, name: "source.zip")), "nothing to install")
        XCTAssertNil(Release(Data("{\"message\": \"Not Found\"}".utf8)))
    }

    func testVersionsAreCompared() {
        for (one, other) in [("2.10.0", "2.9.9"), ("3.0", "2.99.99"), ("2.6.1", "2.6"), ("10.0.0", "9.0.0")] {
            XCTAssertTrue(Release.isNewer(one, than: other), "\(one) \(other)")
            XCTAssertFalse(Release.isNewer(other, than: one), "\(other) \(one)")
        }
        XCTAssertFalse(Release.isNewer("2.6", than: "2.6.0"))
        XCTAssertFalse(Release.isNewer("3.0.0", than: "dev"), "a build from the sources stays what it is")
        XCTAssertFalse(Release.isNewer("nightly", than: "2.6.0"))
    }

    // MARK: Installed

    /// A signed app with a word inside, to tell one from the other.
    private func app(_ version: String, _ word: String, identifier: String? = nil, in folder: URL) throws -> URL {
        let app = folder.appendingPathComponent("HeroTokenBar.app"), contents = app.appendingPathComponent("Contents")
        try files.createDirectory(at: contents.appendingPathComponent("MacOS"), withIntermediateDirectories: true)
        try files.createDirectory(at: contents.appendingPathComponent("Resources"), withIntermediateDirectories: true)
        try files.copyItem(at: URL(fileURLWithPath: "/usr/bin/true"), to: contents.appendingPathComponent("MacOS/HeroTokenBar"))
        try Data(word.utf8).write(to: contents.appendingPathComponent("Resources/word.txt"))
        let info: [String: Any] = ["CFBundleIdentifier": identifier ?? self.identifier, "CFBundleExecutable": "HeroTokenBar", "CFBundleShortVersionString": version, "CFBundlePackageType": "APPL"]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: contents.appendingPathComponent("Info.plist"))
        try Command.run("/usr/bin/codesign", ["--force", "--sign", "-", app.path])
        return app
    }

    private func word(_ app: URL) -> String? { try? String(contentsOf: app.appendingPathComponent("Contents/Resources/word.txt"), encoding: .utf8) }

    /// A folder that plays GitHub. `claims`: what it says the version is.
    private func feed(_ version: String, claims: String? = nil, identifier: String? = nil, spoil: ((URL) throws -> Void)? = nil, digest: String? = nil) throws -> FolderFeed {
        let folder = root.appendingPathComponent("feed-\(UUID().uuidString)"), made = folder.appendingPathComponent("made")
        try files.createDirectory(at: made, withIntermediateDirectories: true)
        let app = try app(version, "new", identifier: identifier, in: made)
        try spoil?(app)
        let archive = folder.appendingPathComponent(Release.archive)
        try Command.run("/usr/bin/ditto", ["-c", "-k", "--keepParent", app.path, archive.path])
        try answer(claims ?? version, digest: digest ?? Installer.digest(archive)).write(to: folder.appendingPathComponent("release.json"))
        return FolderFeed(folder: folder)
    }

    private func installed() throws -> URL {
        let apps = root.appendingPathComponent("apps")
        try? files.removeItem(at: apps)
        try files.createDirectory(at: apps, withIntermediateDirectories: true)
        return try app("2.6.0", "old", in: apps)
    }

    func testOnePressInstallsTheNewVersion() async throws {
        let place = try installed(), updater = Updater(feeds: [FolderFeed(folder: root.appendingPathComponent("nobody")), try feed("2.7.0")], version: "2.6.0", app: place, identifier: identifier)
        var left = 0
        updater.onReady = { left += 1 }
        await updater.check(quietly: true)
        guard case .available(let release) = updater.state else { return XCTFail("\(updater.state)") }
        XCTAssertEqual(release.version, "2.7.0")
        XCTAssertEqual(word(place), "old", "nothing happens before the player says so")
        await updater.install()
        XCTAssertEqual(left, 1)
        XCTAssertEqual(word(place), "new")
        XCTAssertEqual(try files.contentsOfDirectory(atPath: place.deletingLastPathComponent().path), ["HeroTokenBar.app"], "nothing left behind")
        try Command.run("/usr/bin/codesign", ["--verify", "--strict", place.path])
    }

    func testTheLatestVersionHasNothingToInstall() async throws {
        for version in ["2.7.0", "2.8.0"] {
            let updater = Updater(feeds: [try feed("2.7.0")], version: version, app: try installed(), identifier: identifier)
            await updater.check()
            XCTAssertEqual(updater.state, .current)
            await updater.install()
            XCTAssertEqual(updater.state, .current)
        }
    }

    /// Whatever is wrong with what comes, the game that runs is left as it was.
    func testABadUpdateChangesNothing() async throws {
        let bad: [(String, FolderFeed)] = [
            ("another file", try feed("2.7.0", digest: String(repeating: "0", count: 64))),
            ("another app", try feed("2.7.0", identifier: "somebody.else")),
            ("another version", try feed("2.5.0", claims: "2.7.0")),
            ("touched since it was signed", try feed("2.7.0", spoil: { try Data("bad".utf8).write(to: $0.appendingPathComponent("Contents/Resources/word.txt")) })),
        ]
        for (name, feed) in bad {
            let place = try installed(), updater = Updater(feeds: [feed], version: "2.6.0", app: place, identifier: identifier)
            updater.onReady = { XCTFail(name) }
            await updater.check()
            await updater.install()
            guard case .failed(_?, .damaged) = updater.state else { return XCTFail("\(name): \(updater.state)") }
            XCTAssertEqual(word(place), "old", name)
        }
        // Where the app cannot be replaced, it says so, and can try again.
        let place = try installed(), apps = place.deletingLastPathComponent(), updater = Updater(feeds: [try feed("2.7.0")], version: "2.6.0", app: place, identifier: identifier)
        try files.setAttributes([.posixPermissions: 0o555], ofItemAtPath: apps.path)
        await updater.check()
        await updater.install()
        guard case .failed(_?, .cannotWrite) = updater.state else { return XCTFail("\(updater.state)") }
        XCTAssertEqual(word(place), "old")
        try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: apps.path)
        await updater.install()
        XCTAssertEqual(word(place), "new")
    }

    /// Asked by the player, silence is told; asked by itself, it is not.
    func testSilenceIsOnlyToldToWhoAsked() async {
        let updater = Updater(feeds: [FolderFeed(folder: root.appendingPathComponent("nobody"))], version: "2.6.0", app: root, identifier: identifier)
        await updater.check(quietly: true)
        XCTAssertEqual(updater.state, .idle)
        await updater.check()
        XCTAssertEqual(updater.state, .failed(nil, .unreachable))
    }

    func testNewsAreShownOnceAfterAnUpdate() throws {
        let domain = "herotokenbar.news.tests", defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defaults.removePersistentDomain(forName: domain)
        defer { defaults.removePersistentDomain(forName: domain) }
        let settings = AppSettings(defaults: defaults)
        XCTAssertTrue(settings.checksUpdates)
        XCTAssertFalse(NewsCard.isDue(settings), "nothing is new to a newcomer")
        settings.knowsTheRopes = true
        settings.newsRead = "1.0.0"
        XCTAssertTrue(NewsCard.isDue(settings))
        settings.newsRead = Changelog.all[0].version
        XCTAssertFalse(NewsCard.isDue(settings))
    }
}
