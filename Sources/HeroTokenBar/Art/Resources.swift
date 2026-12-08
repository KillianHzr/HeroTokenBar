import CoreText
import Foundation

/// The files shipped with the app, wherever it was started from: the app bundle, a plain build, the tests.
enum Resources {
    static let folder: URL? = {
        let name = "HeroTokenBar_HeroTokenBar.bundle"
        let beside = Bundle.main.executableURL?.resolvingSymlinksInPath().deletingLastPathComponent()
        let candidates = [Bundle.main.resourceURL, Bundle.main.bundleURL, beside, Bundle(for: Anchor.self).bundleURL.deletingLastPathComponent(),
                          Bundle(for: Anchor.self).resourceURL]
        for base in candidates.compactMap({ $0 }) {
            let bundle = base.appendingPathComponent(name)
            for root in [bundle, bundle.appendingPathComponent("Contents/Resources")] where FileManager.default.fileExists(atPath: root.appendingPathComponent("Art").path) {
                return root
            }
        }
        return nil
    }()

    private final class Anchor {}

    static func url(_ path: String) -> URL? { folder?.appendingPathComponent(path) }

    /// Makes the game's fonts known to the app, once.
    static let fonts: Void = {
        guard let folder = url("Fonts"), let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return }
        for file in files where file.pathExtension == "ttf" { CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil) }
    }()
}
