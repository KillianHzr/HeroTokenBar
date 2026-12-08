import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// A hero's arrival, to paste anywhere: the whole ceremony as an animated picture, or its last view.
@MainActor
enum Capture {
    /// Pictures a second, and points to pixels: light enough for a chat.
    static let rate = 15.0
    static let scale = 1.0
    /// How long the last view stays, once everything is in place.
    static let rest = 3.0

    static func view(_ called: Called, at moment: Double) -> some View {
        Ceremony(called: called, left: 0, moment: moment, frozen: Ceremony.epoch.addingTimeInterval(moment), isPicture: true, next: {}, skip: {})
            .foregroundStyle(Ink.bone).font(Letters.body).environment(\.colorScheme, .dark)
    }

    static func picture(_ called: Called, at moment: Double, scale: CGFloat) -> CGImage? {
        let renderer = ImageRenderer(content: view(called, at: moment))
        renderer.scale = scale
        renderer.isOpaque = true
        return renderer.cgImage
    }

    /// Everything is shown this long after the light breaks.
    static let settled = 1.5

    static func length(_ called: Called) -> Double { Ceremony(called: called, left: 0, next: {}, skip: {}).reveal + settled + rest }

    /// Drawn a few at a time, so that the ceremony goes on meanwhile. `progress`: 0 to 1.
    static func film(_ called: Called, progress: (Double) -> Void) async -> Data? {
        let count = Int(length(called) * rate)
        var frames: [CGImage] = []
        for i in 0..<count {
            guard !Task.isCancelled else { return nil }
            if let frame = picture(called, at: Double(i) / rate, scale: scale) { frames.append(frame) }
            if i % 2 == 0 {
                progress(Double(i) / Double(count) * 0.85)
                await Task.yield()
            }
        }
        let all = frames
        return await Task.detached(priority: .userInitiated) { encode(all) }.value
    }

    nonisolated static func encode(_ frames: [CGImage]) -> Data? {
        let data = NSMutableData()
        guard !frames.isEmpty, let target = CGImageDestinationCreateWithData(data, UTType.gif.identifier as CFString, frames.count, nil) else { return nil }
        CGImageDestinationSetProperties(target, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        // Hundredths of a second: fifteen a second is 6.67, so two sevens for a six.
        for (i, frame) in frames.enumerated() { CGImageDestinationAddImage(target, frame, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFUnclampedDelayTime: i % 3 == 2 ? 0.06 : 0.07]] as CFDictionary) }
        return CGImageDestinationFinalize(target) ? data as Data : nil
    }

    /// On the clipboard as a file and as data: chats take the file and keep it moving, picture editors take the data.
    @discardableResult
    static func copy(_ data: Data, as type: UTType, name: String, to board: NSPasteboard = .general) -> Bool {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("HeroTokenBar", isDirectory: true), file = folder.appendingPathComponent("\(name).\(type.preferredFilenameExtension ?? "png")")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let item = NSPasteboardItem()
        if (try? data.write(to: file, options: .atomic)) != nil { item.setString(file.absoluteString, forType: .fileURL) }
        item.setData(data, forType: NSPasteboard.PasteboardType(type.identifier))
        board.clearContents()
        return board.writeObjects([item])
    }
}

/// Copies the arrival, and says so.
struct CaptureButton: View {
    enum Kind { case film, picture }
    let called: Called
    let kind: Kind

    private enum Stage: Equatable { case ready, working(Double), done, failed }
    @State private var stage = Stage.ready

    var body: some View {
        Button { Task { await capture() } } label: {
            HStack(spacing: 6) { Image(systemName: symbol).font(.system(size: 12, weight: .semibold)); Text(label).monospacedDigit() }
        }
        .buttonStyle(.stone(.plain, wide: true))
        .disabled({ if case .working = stage { true } else { false } }())
    }

    private var symbol: String {
        switch stage {
        case .ready: kind == .film ? "film" : "camera.fill"
        case .working: "hourglass"
        case .done: "checkmark"
        case .failed: "xmark"
        }
    }

    private var label: String {
        switch stage {
        case .ready: kind == .film ? tr("Copy as GIF", "Copier en GIF") : tr("Copy as image", "Copier en image")
        case .working(let share): tr("Making it \(Numbers.percent(share * 100))", "Création \(Numbers.percent(share * 100))")
        case .done: tr("Copied", "Copié")
        case .failed: tr("Failed", "Échec")
        }
    }

    private func capture() async {
        stage = .working(0)
        let name = "HeroTokenBar \(called.who.name.text)"
        switch kind {
        case .film:
            let data = await Capture.film(called) { stage = .working($0) }
            stage = data.map { Capture.copy($0, as: .gif, name: name) } == true ? .done : .failed
        case .picture:
            let data = Capture.picture(called, at: Capture.length(called) - 1, scale: 2).flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
            stage = data.map { Capture.copy($0, as: .png, name: name) } == true ? .done : .failed
        }
        try? await Task.sleep(for: .seconds(2))
        stage = .ready
    }
}
