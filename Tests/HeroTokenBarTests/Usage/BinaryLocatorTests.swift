import XCTest
@testable import HeroTokenBar

final class BinaryLocatorTests: XCTestCase {
    /// PATH is augmented so a mise shim can find the version manager itself (the bug-report scenario).
    func testAugmentedEnvironmentPrependsToolPaths() {
        let home = NSHomeDirectory()
        let env = BinaryLocator.augmentedEnvironment(
            binaryPath: "\(home)/.local/share/mise/shims/codex",
            base: ["PATH": "/usr/bin:/bin", "LANG": "en_US.UTF-8"])
        let paths = env["PATH"]!.split(separator: ":").map(String.init)

        XCTAssertEqual(paths.first, "\(home)/.local/share/mise/shims")   // the binary directory comes first
        XCTAssertTrue(paths.contains("/opt/homebrew/bin"))               // candidate location of mise itself
        XCTAssertTrue(paths.contains("\(home)/.local/bin"))
        XCTAssertTrue(paths.contains("/usr/bin"))                        // the existing PATH is preserved
        XCTAssertEqual(paths.filter { $0 == "\(home)/.local/share/mise/shims" }.count, 1)  // dedup
        XCTAssertEqual(env["LANG"], "en_US.UTF-8")                       // other env values are preserved
    }

    func testAugmentedEnvironmentWithoutBasePath() {
        let env = BinaryLocator.augmentedEnvironment(
            binaryPath: "/opt/homebrew/bin/codex", base: [:])
        let paths = env["PATH"]!.split(separator: ":").map(String.init)
        XCTAssertEqual(paths.first, "/opt/homebrew/bin")
        XCTAssertTrue(paths.contains("/usr/bin"))   // default PATH fallback
    }

    func testParsesCleanMarkedPath() {
        XCTAssertEqual(
            BinaryLocator.parseMarkedPath("<<<BIN:/opt/homebrew/bin/ccusage:BIN>>>"),
            "/opt/homebrew/bin/ccusage")
    }

    func testIgnoresProfileNoiseAroundMarker() {
        // extracts only the marker even if the interactive shell prints stdout noise such as neofetch
        let noisy = """
        ⠀⣴⣶⣷ neofetch art line 1
        OS: macOS / Shell: zsh
        <<<BIN:/Users/x/.local/share/mise/installs/node/22.14.0/bin/ccusage:BIN>>>
        """
        XCTAssertEqual(
            BinaryLocator.parseMarkedPath(noisy),
            "/Users/x/.local/share/mise/installs/node/22.14.0/bin/ccusage")
    }

    func testEmptyPathReturnsNil() {
        // if command -v finds nothing, the space between the markers is empty
        XCTAssertNil(BinaryLocator.parseMarkedPath("noise\n<<<BIN::BIN>>>\n"))
    }

    func testMissingMarkersReturnsNil() {
        XCTAssertNil(BinaryLocator.parseMarkedPath("just some neofetch output, no marker"))
        XCTAssertNil(BinaryLocator.parseMarkedPath("<<<BIN:/path/without/closing"))
    }

    func testTrimsWhitespace() {
        XCTAssertEqual(BinaryLocator.parseMarkedPath("<<<BIN:  /usr/local/bin/codex \n :BIN>>>"),
                       "/usr/local/bin/codex")
    }

    func testCommonPathsIncludeManagersForBinary() {
        let paths = BinaryLocator.commonNodeToolPaths("ccusage")
        XCTAssertTrue(paths.contains("/opt/homebrew/bin/ccusage"))
        XCTAssertTrue(paths.contains { $0.contains("/.local/share/mise/shims/ccusage") })
        XCTAssertTrue(paths.contains { $0.contains("/.asdf/shims/ccusage") })
        XCTAssertTrue(paths.contains { $0.contains("/.volta/bin/ccusage") })
    }
}
