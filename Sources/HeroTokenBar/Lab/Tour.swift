import AppKit

/// The app visiting itself, for checks: `DELVE_TOUR=<folder>` keeps it apart from the player's own game.
@MainActor
enum Tour {
    static var folder: URL? { ProcessInfo.processInfo.environment["DELVE_TOUR"].map { URL(fileURLWithPath: $0, isDirectory: true) } }
    static var isQuiet: Bool { folder != nil && ProcessInfo.processInfo.environment["DELVE_TOUR_QUIET"] == "1" }
    /// Only the pictures whose name starts with this, for `--shots`.
    /// Pictures of whole pages, not only what the panel shows at once.
    static let isTall = ProcessInfo.processInfo.environment["SHOTS_TALL"] != nil
    static var shotsOnly: String? { ProcessInfo.processInfo.environment["SHOTS_ONLY"] }
}

/// The panel opened and closed in a row: `HeroTokenBar --panel`.
@MainActor
enum PanelCheck {
    static func run() {
        NSApplication.shared.setActivationPolicy(.accessory)
        let panel = Panel(content: Ink.lantern.frame(width: PanelView.size.width, height: PanelView.size.height))
        func wait(_ seconds: Double) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }
        func tell(_ what: String) { print(what, "visible", panel.isVisible, "on screen", panel.shown.isVisible, "alpha", panel.shown.alphaValue) }
        panel.open(under: nil)
        wait(0.05); tell("opening")
        wait(0.45); tell("open")
        panel.close()
        wait(0.04); tell("closing")
        panel.open(under: nil)
        wait(0.5); tell("open again")
        panel.close()
        wait(0.4); tell("closed")
    }
}
