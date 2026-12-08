import AppKit
import SwiftUI

/// The window under the menu bar: no frame but its own, gone at the first click elsewhere.
@MainActor
final class Panel {
    private final class Window: NSPanel {
        override var canBecomeKey: Bool { true }
        var onCancel: (() -> Void)?
        override func cancelOperation(_ sender: Any?) { onCancel?() }
    }

    private let window: Window
    private let content: AnyView
    private var monitors: [Any] = []
    var onClose: (() -> Void)?

    init(content: some View) {
        self.content = AnyView(content.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Ink.seam, lineWidth: 1)))
        window = Window(contentRect: CGRect(origin: .zero, size: PanelView.size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        window.level = .popUpMenu
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isMovable = false
        window.hidesOnDeactivate = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        window.animationBehavior = .none
        window.appearance = NSAppearance(named: .darkAqua)
        window.setAccessibilityLabel("HeroTokenBar")
        window.onCancel = { [weak self] in self?.close() }
    }

    /// On its way out, it is already gone for everyone else.
    private var isClosing = false
    var isVisible: Bool { window.isVisible && !isClosing }
    var shown: NSWindow { window }

    /// `anchor`: the menu bar item, in screen coordinates.
    func open(under anchor: CGRect?) {
        // The view lives only while it is seen: nothing is drawn for nobody.
        isClosing = false
        turn += 1
        window.contentView = NSHostingView(rootView: content)
        let screen = NSScreen.screens.first { $0.frame.contains(CGPoint(x: anchor?.midX ?? 0, y: anchor?.midY ?? 0)) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? .zero, size = PanelView.size
        let middle = anchor?.midX ?? visible.maxX - size.width / 2 - 8
        let x = min(max(visible.minX + 8, middle - size.width / 2), visible.maxX - size.width - 8)
        let top = (anchor?.minY ?? visible.maxY) - 6
        window.setFrame(CGRect(x: x, y: top - size.height, width: size.width, height: size.height), display: true)
        stem = min(size.width - 20, max(20, middle - x))
        if Tour.isQuiet {
            window.alphaValue = 0
            window.ignoresMouseEvents = true
            window.orderFrontRegardless()
            return
        }
        window.alphaValue = 0
        window.makeKeyAndOrderFront(nil)
        move(from: 0.9, to: 1, seconds: 0.34, isSpring: true)
        fade(to: 1, seconds: 0.14)
        // Opened by a notification or at the first launch, the app is not the active one and would not get the keys.
        if !window.isKeyWindow {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
        }
        watchClicks()
    }

    func close() {
        guard isVisible else { return }
        for monitor in monitors { NSEvent.removeMonitor(monitor) }
        monitors = []
        isClosing = true
        onClose?()
        guard !Tour.isQuiet else { return leave() }
        move(from: 1, to: 0.93, seconds: 0.13, isSpring: false)
        let mine = turn
        fade(to: 0, seconds: 0.13) { [weak self] in if self?.turn == mine { self?.leave() } }
    }

    private func leave() {
        isClosing = false
        window.orderOut(nil)
        window.contentView = nil
    }

    // MARK: Coming and going

    /// Where the menu bar item is, along the panel: it grows out of there and goes back to it.
    private var stem: CGFloat = 0
    /// Counts the openings: one that is over must not close the next.
    private var turn = 0

    private func fade(to alpha: CGFloat, seconds: Double, then: (@MainActor () -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = seconds
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().alphaValue = alpha
        } completionHandler: { MainActor.assumeIsolated { then?() } }
    }

    private func move(from: CGFloat, to: CGFloat, seconds: Double, isSpring: Bool) {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, let view = window.contentView else { return }
        view.wantsLayer = true
        guard let layer = view.layer else { return }
        /// Scaled around the stem, at the top edge.
        func scaled(_ scale: CGFloat) -> CATransform3D {
            let x = stem - layer.anchorPoint.x * view.bounds.width, y = (1 - layer.anchorPoint.y) * view.bounds.height
            return CATransform3DScale(CATransform3DMakeTranslation(x * (1 - scale), y * (1 - scale), 0), scale, scale, 1)
        }
        let motion: CABasicAnimation
        if isSpring {
            let spring = CASpringAnimation(keyPath: "transform")
            spring.mass = 1
            spring.stiffness = 420
            spring.damping = 30
            motion = spring
        } else {
            motion = CABasicAnimation(keyPath: "transform")
            motion.timingFunction = CAMediaTimingFunction(name: .easeIn)
        }
        motion.fromValue = NSValue(caTransform3D: scaled(from))
        motion.toValue = NSValue(caTransform3D: scaled(to))
        motion.duration = seconds
        motion.fillMode = .both
        motion.isRemovedOnCompletion = to == 1
        layer.add(motion, forKey: "panel")
    }

    private func watchClicks() {
        // A tour is not cut short by someone working on the same Mac.
        guard monitors.isEmpty, Tour.folder == nil else { return }
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
            // A file dialog of ours is not elsewhere.
            MainActor.assumeIsolated { if NSApp.modalWindow == nil { self?.close() } }
        }) { monitors.append(monitor) }
    }
}
