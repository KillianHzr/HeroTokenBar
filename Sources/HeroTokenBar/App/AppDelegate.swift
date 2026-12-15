import AppKit
import HeroRules
import Observation
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private lazy var store = AccountStore(file: SaveFile())
    private let meter = TokenMeter.live()
    private let limits = LimitKeeper()
    private let stage = StageModel()
    private let navigator = Navigator()
    private let updater = Updater.live()
    private lazy var messenger = Messenger(settings: settings, store: store) { [weak self] in self?.follow($0) }
    private var statusItem: StatusItem?
    private var panel: Panel?

    static func launch() {
        let app = NSApplication.shared
        FormerName.adopt()
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !SingleInstance.isSecond() else {
            AppLog.writeAndFlush("another HeroTokenBar is running, leaving")
            NSApp.terminate(nil)
            return
        }
        AppLog.write("HeroTokenBar \(AppInfo.version) starts")
        NSApp.mainMenu = EditMenu.make()
        quitOnSignal()
        let panel = Panel(content: PanelView(store: store, meter: meter, limits: limits, stage: stage, navigator: navigator, settings: settings, updater: updater))
        self.panel = panel
        let item = StatusItem(store: store, meter: meter, limits: limits, settings: settings)
        statusItem = item
        item.onClick = { [weak self] in self?.toggle() }
        panel.onClose = { [weak self] in self?.store.markSeen(); self?.statusItem?.isLit = false }
        store.onNotices = { [weak self] in self?.messenger.tell($0) }
        meter.onRead = { [weak self] observed in self?.read(observed) }
        messenger.start()
        meter.start()
        meter.claudeWindows = { [weak self] in
            guard let self else { return [:] }
            return Dictionary(self.limits.groups.filter { $0.tool == "claude_code" && $0.problem == nil }.compactMap { group in
                group.windows.first { $0.kind == .session }.map { window in (group.id, window.reset.map { .running(reset: $0) } ?? .notStarted) }
            }) { first, _ in first }
        }
        limits.isUsed = { [weak self] id in self?.meter.tools.contains { $0.id == id } ?? false }
        limits.start { [weak self] in self?.settings.readsLimits ?? false }
        observe()
        watchLimits()
        startUpdates()
        startClock()
        // A new player has nothing to look for in the menu bar yet. Back from an update, the panel was open.
        if !store.isFounded || settings.returnsFromUpdate {
            settings.returnsFromUpdate = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.open() }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.flush()
        AppLog.writeAndFlush("HeroTokenBar quits")
    }

    private func startUpdates() {
        updater.onReady = { [weak self] in
            self?.settings.returnsFromUpdate = true
            do { try Installer.reopen(Bundle.main.bundleURL) } catch { AppLog.write("reopening: \(error)") }
            NSApp.terminate(nil)
        }
        updater.start { [weak self] in self?.settings.checksUpdates ?? false }
        if AppEnv.updatesAtOnce {
            Task {
                await updater.check()
                await updater.install()
            }
        }
    }

    /// Opened again from the Finder: show the panel.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        open()
        return false
    }

    private var quitSignal: (any DispatchSourceSignal)?

    /// An update asks the app to quit with a signal: it leaves as it does from its own button, the guild saved.
    private func quitOnSignal() {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { NSApp.terminate(nil) }
        source.resume()
        quitSignal = source
    }

    private func read(_ observed: [String: [String: Int]]) {
        for (tool, amount) in store.take(observed) { stage.offer(amount, from: meter.names[tool] ?? tool) }
        refreshPace()
    }

    private var rest: Task<Void, Never>?

    /// The company walks while the tools burn tokens, and waits four minutes after the last ones: on time, not at the next read.
    private func refreshPace() {
        let now = Date(), isMoving = StageModel.walks(lastBurn: store.lastBurn, now: now)
        stage.setMoving(isMoving)
        statusItem?.isMoving = isMoving
        rest?.cancel()
        guard isMoving, let last = store.lastBurn else { return }
        rest = Task {
            try? await Task.sleep(for: .seconds(last.addingTimeInterval(StageModel.restAfter).timeIntervalSince(now) + 0.5))
            guard !Task.isCancelled else { return }
            refreshPace()
        }
    }

    // MARK: The panel

    private func toggle() { if panel?.isVisible == true { panel?.close() } else { open() } }

    private func open() {
        guard let panel, let item = statusItem else { return }
        store.tend()
        refreshPace()
        stage.begin(store, replaying: !store.battles.isEmpty)
        panel.open(under: item.frame)
        item.isLit = true
        Task { await meter.read() }
    }

    private func follow(_ destination: Messenger.Destination) {
        switch destination {
        case .tab(let tab, let page): navigator.go(tab, page)
        }
        if panel?.isVisible != true { open() }
    }

    private func watchLimits() {
        withObservationTracking { _ = limits.groups } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.messenger.tell(self.limits.groups, names: self.meter.names)
                self.watchLimits()
            }
        }
    }

    /// Battles fought while the panel is open go to the stage.
    private func observe() {
        withObservationTracking { _ = store.foughtCount } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                if self.panel?.isVisible == true, self.store.isFounded {
                    self.refreshPace()
                    self.stage.follow(self.store)
                    self.store.markSeen()
                }
                self.observe()
            }
        }
    }

    private var clock: Timer?

    /// Every minute: keys come back, quests renew, the steward spends what came in.
    private func startClock() {
        let timer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.store.tend() } }
        timer.tolerance = 10
        RunLoop.main.add(timer, forMode: .common)
        clock = timer
    }
}

/// One HeroTokenBar at a time: the one started last leaves.
enum SingleInstance {
    @MainActor
    static func isSecond() -> Bool {
        // A tour has its own data and may run beside the player's own game.
        guard AppEnv.isBundledApp, Tour.folder == nil, let id = Bundle.main.bundleIdentifier else { return false }
        let mine = ProcessInfo.processInfo.processIdentifier
        return NSRunningApplication.runningApplications(withBundleIdentifier: id).contains { $0.processIdentifier != mine && started($0.processIdentifier, before: mine) }
    }

    /// From the kernel: an app started by launchd has no launch date of its own.
    static func started(_ other: pid_t, before mine: pid_t) -> Bool {
        guard let a = start(other), let b = start(mine) else { return false }
        return a < b
    }

    static func start(_ pid: pid_t) -> Double? {
        var info = kinfo_proc(), size = MemoryLayout<kinfo_proc>.stride
        var query: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&query, u_int(query.count), &info, &size, nil, 0) == 0, size > 0 else { return nil }
        return Double(info.kp_proc.p_starttime.tv_sec) + Double(info.kp_proc.p_starttime.tv_usec) / 1_000_000
    }
}

/// Copy, paste and the rest in the text fields: an app without a menu bar has no shortcuts of its own.
enum EditMenu {
    @MainActor
    static func make() -> NSMenu {
        let menu = NSMenu(), item = NSMenuItem(), edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        item.submenu = edit
        menu.addItem(item)
        // Command-Q quits while the panel is open.
        let app = NSMenuItem(), quit = NSMenu(title: "HeroTokenBar")
        quit.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        app.submenu = quit
        menu.addItem(app)
        return menu
    }
}
