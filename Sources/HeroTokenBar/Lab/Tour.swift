import AppKit
import SwiftUI

/// The running app visiting itself, to check what no offscreen picture can: `DELVE_TOUR=<folder>` opens the real panel,
/// walks through every page, plays a battle and leaves pictures and a report. With `DELVE_STATE_DIR` on a throwaway
/// folder, the player's guild is never touched. `DELVE_TOUR_QUIET=1` keeps the panel unseen and leaves the mouse and the
/// keyboard to whoever is working on the Mac.
@MainActor
enum Tour {
    static var folder: URL? { ProcessInfo.processInfo.environment["DELVE_TOUR"].map { URL(fileURLWithPath: $0, isDirectory: true) } }

    static var isQuiet: Bool { folder != nil && ProcessInfo.processInfo.environment["DELVE_TOUR_QUIET"] == "1" }

    struct Guide {
        let store: GameStore
        let stage: StageModel
        let navigator: Navigator
        let open: () -> Void
        let close: () -> Void
        let window: () -> NSWindow?
        let button: () -> NSView?
    }

    static func start(_ guide: Guide) {
        guard let folder else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        Task { @MainActor in
            var report: [String] = []
            @MainActor func check(_ what: String, _ isRight: Bool) { report.append((isRight ? "ok    " : "WRONG ") + what) }
            @MainActor func snap(_ name: String, _ view: NSView?) {
                guard let view, let picture = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return check("picture of \(name)", false) }
                view.cacheDisplay(in: view.bounds, to: picture)
                try? picture.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(name + ".png"))
            }
            func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
            if !guide.store.isFounded {
                await pause(2)
                check("a new player sees the panel at once", guide.window() != nil)
                snap("founding", guide.window()?.contentView)
                guide.store.found(name: "Tour", founders: Founders.all[2], seed: 12)
                await pause(5)
                snap("first-steps", guide.window()?.contentView)
                check("the team sets off at once", guide.store.guild.tally["rooms"] >= 2)
                guide.close()
            }
            await pause(4)
            snap("menubar", guide.button())
            check("panel closed at first", guide.window() == nil)
            guide.open()
            await pause(0.6)
            check("panel opens", guide.window()?.isVisible == true)
            if !isQuiet { check("panel takes the keyboard", guide.window()?.isKeyWindow == true) }
            snap("open", guide.window()?.contentView)
            let before = guide.store.guild.tally["rooms"]
            // At least one room, then on until there is a battle to watch.
            for step in 0..<12 where step == 0 || !guide.store.battles.contains(where: { $0.id >= guide.store.guild.nextEntry - 1 }) {
                guide.store.burn(max(1, guide.store.guild.delve.cost))
                await pause(0.3)
            }
            check("tokens cross rooms", guide.store.guild.tally["rooms"] > before)
            for i in 0..<6 {
                await pause(1.1)
                snap("stage\(i)", guide.window()?.contentView)
            }
            for tab in Tab.allCases {
                guide.navigator.go(tab)
                await pause(0.35)
                snap("tab-\(tab.rawValue)", guide.window()?.contentView)
            }
            let hero = guide.store.guild.marching[0]
            let pages: [(String, Page)] = [("hero", .hero(hero.cast)), ("map", .map), ("odds", .odds), ("wish", .wish), ("relics", .relics), ("bestiary", .bestiary(.cellars)), ("items", .items), ("help", .help), ("effects", .effects), ("ledger", .ledger), ("settings", .settings), ("journal", .journal)]
            for (name, page) in pages {
                guide.navigator.open(page)
                await pause(0.3)
                snap("page-\(name)", guide.window()?.contentView)
                guide.navigator.back()
            }
            if let grade = Flame.allCases.first(where: { guide.store.guild.count($0) > 0 }) {
                let total = guide.store.guild.calls.total
                guide.navigator.go(.call)
                guide.store.call(grade)
                check("someone answers", guide.store.guild.calls.total == total + 1 && guide.store.greeting != nil)
                for i in 0..<6 {
                    await pause(0.8)
                    snap("ceremony\(i)", guide.window()?.contentView)
                }
                guide.store.greetAll()
                check("everyone is greeted", guide.store.greeting == nil && guide.store.guild.calls.unseen.isEmpty)
            }
            // The rarest arrivals, seen again from a hero's page: the longest scenes of the game, live.
            for (name, figure, isPrismatic) in [("prismatic", hero.cast, true), ("mythic", Cast.of(.mythic)[0].id, false)] {
                var again = Hero(id: "again", cast: figure)
                again.isPrismatic = isPrismatic
                guide.store.replay(again)
                for i in 0..<9 {
                    await pause(0.9)
                    if i % 2 == 1 { snap("again-\(name)\(i)", guide.window()?.contentView) }
                }
                check("a \(name) arrival is seen again", guide.store.isReplaying)
                guide.store.greet()
            }
            guide.store.hunt(.cellars)
            check("a hunt starts", guide.store.guild.hunt != nil)
            guide.navigator.go(.descent)
            await pause(0.4)
            snap("hunt", guide.window()?.contentView)
            guide.store.leaveHunt()
            check("a hunt ends", guide.store.guild.hunt == nil)
            guide.close()
            await pause(0.3)
            check("panel closes", guide.window() == nil)
            guide.store.flush()
            check("the save reads back", (try? SaveFile().load())??.guild == guide.store.guild)
            try? report.joined(separator: "\n").write(to: folder.appendingPathComponent("report.txt"), atomically: true, encoding: .utf8)
        }
    }
}

/// The panel coming and going, for real and for a second: `HeroTokenBar --panel`.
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
        // Asked again before it is gone: the first goodbye must not close the second visit.
        panel.open(under: nil)
        wait(0.5); tell("open again")
        panel.close()
        wait(0.4); tell("closed")
    }
}
