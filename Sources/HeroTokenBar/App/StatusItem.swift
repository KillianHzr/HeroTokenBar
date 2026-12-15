import AppKit
import HeroRules
import Observation

/// The company's first hero in the menu bar, walking while the lantern burns.
@MainActor
final class StatusItem {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let store: AccountStore
    private let meter: TokenMeter
    private let settings: AppSettings
    private let limits: LimitKeeper
    private var timer: Timer?
    private var step = 0
    private var drawn = ""
    private var pictures: [String: NSImage] = [:]

    var onClick: (() -> Void)?
    var isLit = false { didSet { item.button?.highlight(isLit) } }
    var isMoving = false { didSet { if isMoving != oldValue { animate() } } }

    init(store: AccountStore, meter: TokenMeter, limits: LimitKeeper, settings: AppSettings) {
        self.limits = limits
        self.store = store
        self.meter = meter
        self.settings = settings
        item.autosaveName = "HeroTokenBar"
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        item.button?.imagePosition = .imageLeading
        refresh()
        observe()
    }

    /// Where it is on screen.
    var frame: CGRect? {
        guard let button = item.button, let window = button.window else { return nil }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }

    var button: NSView? { item.button }

    /// A left click opens the panel; a right click offers to quit.
    @objc private func clicked() {
        guard NSApp.currentEvent?.type == .rightMouseDown, let button = item.button else { return onClick?() ?? () }
        let menu = NSMenu()
        menu.addItem(withTitle: tr("Open HeroTokenBar", "Ouvrir HeroTokenBar"), action: #selector(open), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: tr("Quit HeroTokenBar", "Quitter HeroTokenBar"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 4), in: button)
    }

    @objc private func open() { onClick?() }

    private func observe() {
        withObservationTracking {
            _ = store.account.frontier
            _ = store.account.teams
            _ = meter.tools
            _ = settings.menuText
            _ = settings.showsLimitInMenu
            _ = limits.groups
            _ = meter.claudeShares
            _ = settings.animatesMenu
            _ = settings.language
            _ = store.account.wallet
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.refresh()
                self?.animate()
                self?.observe()
            }
        }
    }

    private func animate() {
        let isOn = isMoving && settings.animatesMenu && store.isFounded && !ProcessInfo.processInfo.isLowPowerModeEnabled
        guard isOn != (timer != nil) else { return }
        timer?.invalidate()
        timer = nil
        step = 0
        guard isOn else {
            refresh()
            return
        }
        // Each picture is copied to every screen by the system: a few a second are enough to see someone run.
        let timer = Timer(timeInterval: 0.4, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.step += 1
                self?.draw()
            }
        }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func refresh() {
        guard let button = item.button else { return }
        let text = title
        if button.title != text {
            button.attributedTitle = NSAttributedString(string: text, attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium), .baselineOffset: 0])
        }
        draw()
        button.toolTip = tip
        button.setAccessibilityLabel("HeroTokenBar, \(tip)")
    }

    /// The hero alone: all that changes while they run.
    private func draw() {
        guard let button = item.button else { return }
        let hero = store.account.team(.campaign(.first)).first, unit = hero.flatMap { Art.unit("u/\($0.kind)") }, run = unit?.frames(.run) ?? []
        let frame = timer == nil || run.isEmpty ? -1 : step * 2 % run.count, key = "\(hero?.kind ?? ""):\(frame)"
        if key != drawn {
            drawn = key
            if pictures[key] == nil {
                if pictures.count > 60 { pictures = [:] }
                pictures[key] = unit.flatMap { StatusItem.picture($0, frame < 0 ? $0.frames(.stand).first : run[frame]) } ?? StatusItem.lantern
            }
            button.image = pictures[key]
        }
    }

    private var title: String {
        guard store.isFounded else { return "" }
        let place = "\(store.account.frontier.label)", tokens = Numbers.short(meter.todayTotal)
        let body: String = switch settings.menuText {
        case .depth: " \(place)"
        case .tokens: " \(tokens)"
        case .both: " \(place)  \(tokens)"
        case .none: ""
        }
        return body + limit + (waiting > 0 && settings.menuText != .none ? " •" : "")
    }

    /// The 5-hour window of the account worked with last, as Tokedex follows it; else the fullest.
    private var limit: String {
        guard settings.showsLimitInMenu, settings.readsLimits, let group = LimitCard.tracked(limits.groups.filter { $0.windows.contains { $0.kind == .session } }, meter.claudeShares),
              let used = group.windows.first(where: { $0.kind == .session })?.used else { return "" }
        return "  " + Numbers.percent(used)
    }

    private var tip: String {
        guard store.isFounded else { return tr("A citadel to found", "Une citadelle à fonder") }
        let choices = waiting > 0 ? tr(". \(waiting) waiting for you", ". \(waiting) en attente") : ""
        return tr("Campaign \(store.account.frontier.label), \(Numbers.short(store.account.energy)) energy", "Campagne \(store.account.frontier.label), \(Numbers.short(store.account.energy)) points d'énergie") + choices
    }

    /// Shards to open and the like.
    private var waiting: Int { Decision.open(store).count
    }

    /// The hero cut to the body, as tall as the bar allows.
    static func picture(_ unit: Unit, _ frame: Unit.Frame?, dye: Dye? = nil) -> NSImage? {
        guard let frame else { return nil }
        let body = unit.bounds, scale = 20 / max(1, body.height), width = min(30, max(18, body.width * scale + 4)).rounded()
        // Drawn once for a dense screen: the bar only has to show it.
        let dense: CGFloat = 2
        guard let context = Art.canvas(Int(width * dense), Int(22 * dense)) else { return nil }
        context.interpolationQuality = .high
        context.scaleBy(x: dense, y: dense)
        context.draw(dye.map { Art.dyed(frame.image, $0) } ?? frame.image, in: CGRect(x: width / 2 + (frame.place.minX - body.midX) * scale, y: 1 + (body.maxY - frame.place.maxY) * scale, width: frame.place.width * scale, height: frame.place.height * scale))
        let picture = context.makeImage().map { NSImage(cgImage: $0, size: NSSize(width: width, height: 22)) }
        picture?.isTemplate = false
        return picture
    }

    static var lantern: NSImage? { NSImage(systemSymbolName: "flame.fill", accessibilityDescription: "HeroTokenBar") }
}
