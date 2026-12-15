import HeroRules
import SwiftUI

/// A fire in pixels, as high as the day's work: an ember in the morning, a blaze past a usual day.
struct Bonfire: View {
    /// 1 fills the height.
    let strength: Double
    /// The side of a pixel, in points.
    var grain: CGFloat = 4
    @Environment(\.frozen) private var frozen
    @State private var field = FireField()

    static let rate = 14.0

    var body: some View {
        GeometryReader { space in
            let columns = max(8, Int(space.size.width / grain)), rows = max(6, Int(space.size.height / grain))
            TimelineView(.animation(minimumInterval: 1 / Bonfire.rate, paused: frozen != nil)) { timeline in
                Canvas { context, size in
                    if let frozen { field.hold(columns: columns, rows: rows, strength: strength, turns: Int(frozen.timeIntervalSinceReferenceDate * Bonfire.rate) % 256) } else { field.burn(columns: columns, rows: rows, strength: strength, at: timeline.date) }
                    if let picture = field.picture { context.draw(Image(decorative: picture, scale: 1).interpolation(.none), in: CGRect(origin: .zero, size: size)) }
                }
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Heat that rises, drifts and dies, a row at a time: the oldest fire of video games.
final class FireField {
    private var heat: [Double] = []
    private var columns = 0, rows = 0, turn: UInt64 = 0
    private var last = Date.distantPast
    private(set) var picture: CGImage?

    func burn(columns: Int, rows: Int, strength: Double, at date: Date) {
        let isNew = columns != self.columns || rows != self.rows
        if isNew { light(columns, rows) }
        guard isNew || date.timeIntervalSince(last) > 0.06 else { return }
        for _ in 0..<(isNew ? rows * 3 : 1) { step(strength) }
        last = date
        picture = draw()
    }

    /// A fire that has been burning for a while, always the same one; a turn more is the next picture of its film.
    func hold(columns: Int, rows: Int, strength: Double, turns: Int = 0) {
        light(columns, rows)
        for _ in 0..<(rows * 3 + turns) { step(strength) }
        picture = draw()
    }

    private func light(_ columns: Int, _ rows: Int) {
        (self.columns, self.rows, turn) = (columns, rows, 0)
        heat = Array(repeating: 0, count: columns * rows)
    }

    private func step(_ strength: Double) {
        turn &+= 1
        var dice = Dice(0xF12E, turn)
        let reach = max(0.04, min(1.15, strength))
        // The bed: hotter in places, and never twice in the same ones.
        for x in 0..<columns {
            let place = Double(x) / Double(columns), wave = 0.78 + 0.14 * sin(place * 9 + Double(turn) * 0.05) + 0.08 * sin(place * 23 - Double(turn) * 0.09)
            heat[(rows - 1) * columns + x] = max(0, min(1, wave + dice.range(-0.12, 0.12)))
        }
        // What a row loses: a small fire dies at once, a great one climbs to the top. Tongues come and go, each at its own pace.
        let time = Double(turn) * 0.16
        let loss = (0..<columns).map { x -> Double in
            let place = Double(x), tongue = 0.5 + 0.5 * sin(place * 0.42 + sin(time * 0.31 + place * 0.05) * 2.2) * sin(time * 0.5 + place * 0.13)
            return 1.7 / (Double(rows) * reach * (0.5 + 0.75 * tongue))
        }
        let wind = sin(time * 0.23) * 0.22
        for y in 0..<(rows - 1) {
            for x in 0..<columns {
                let roll = dice.unit(), drift = roll < 0.2 + wind * 0.5 ? -1 : roll > 0.8 + wind * 0.5 ? 1 : 0, from = min(columns - 1, max(0, x + drift))
                heat[y * columns + x] = max(0, heat[(y + 1) * columns + from] - loss[x] * dice.range(0.1, 1.5))
            }
        }
    }

    private static let colors: [(Double, Double, Double)] = [(60, 18, 30), (140, 34, 34), (214, 74, 40), (255, 148, 72), (255, 203, 122), (255, 240, 205)]

    private func draw() -> CGImage? {
        var bytes = [UInt8](repeating: 0, count: columns * rows * 4)
        for (i, value) in heat.enumerated() where value > 0.06 {
            // Flat colors, as the rest of the pixels.
            let step = (value * 11).rounded(.down) / 11, at = step * Double(FireField.colors.count - 1), k = min(FireField.colors.count - 2, Int(at)), t = at - Double(k)
            let (a, b) = (FireField.colors[k], FireField.colors[k + 1]), alpha = min(1, value * 2.6)
            for (c, pair) in [(a.0, b.0), (a.1, b.1), (a.2, b.2)].enumerated() { bytes[i * 4 + c] = UInt8((pair.0 + (pair.1 - pair.0) * t) * alpha) }
            bytes[i * 4 + 3] = UInt8(255 * alpha)
        }
        guard let data = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: columns, height: rows, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: columns * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: data, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}
