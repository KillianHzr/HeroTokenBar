import SwiftUI

/// What happens between the light and the hero, for those one waits months for. The legendary and the mythic come out of a
/// hush, in a pillar of light; a prismatic one breaks the picture like a pane of glass.
struct Splendor {
    enum Kind { case pillar, glass }

    let kind: Kind
    let rarity: Rarity
    let seed: UInt64

    init?(_ called: Called) {
        guard called.isPrismatic || called.who.rarity >= .legendary else { return nil }
        kind = called.isPrismatic ? .glass : .pillar
        rarity = called.who.rarity
        seed = Dice.hash("splendor:\(called.figure)")
    }

    /// Seconds it lasts, until the hero is seen.
    var length: Double { kind == .glass ? 3.5 : rarity == .mythic ? 3.1 : 2.7 }
    /// Seconds before it bursts: the cracks run, or the light goes out.
    var burst: Double { kind == .glass ? 1.35 : 0.95 }
    /// Where everything comes from, as a share of the panel's height.
    static let heart = 0.42

    /// Every color, going round: what the prismatic ones are made of.
    static func hue(_ turn: Double, saturation: Double = 0.62) -> Color {
        Color(hue: turn - turn.rounded(.down), saturation: saturation, brightness: 1)
    }

    private func color(_ turn: Double) -> Color { kind == .glass ? Splendor.hue(turn) : rarity.color }
    private func chance(_ i: Int, _ salt: UInt64 = 0) -> Double { Double(Dice.mix(seed &+ UInt64(i) &* 7919 &+ salt &* 104_729) % 10_000) / 10_000 }

    /// The panel trembles: a little at each crack, hard at the burst.
    func shake(_ time: Double) -> CGSize {
        var force = 0.0
        for (moment, weight) in [(0.0, 4.0), (0.45, 5), (0.9, 7)] where kind == .glass && time >= moment && time < burst { force += weight * max(0, 1 - (time - moment) / 0.3) }
        if time >= burst { force += 15 * max(0, 1 - (time - burst) / 0.55) }
        return CGSize(width: force * sin(time * 91), height: force * cos(time * 77))
    }

    // MARK: Before the burst

    /// The light falls into a point, and for an instant there is nothing.
    func paintHush(_ context: GraphicsContext, _ size: CGSize, _ time: Double) {
        let middle = CGPoint(x: size.width / 2, y: size.height * Splendor.heart), fall = min(1, time / 0.5), left = (1 - fall) * (1 - fall)
        var light = context
        light.blendMode = .plusLighter
        light.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(Gradient(colors: [rarity.color.opacity(0.9 * left), .clear]), center: middle, startRadius: 0, endRadius: 30 + 380 * left))
        for i in 0..<90 {
            let angle = chance(i) * 2 * .pi, far = (60 + 420 * chance(i, 1)) * left, tail = 10 + 46 * fall * left
            var path = Path()
            path.move(to: CGPoint(x: middle.x + cos(angle) * far, y: middle.y + sin(angle) * far))
            path.addLine(to: CGPoint(x: middle.x + cos(angle) * (far + tail), y: middle.y + sin(angle) * (far + tail)))
            light.stroke(path, with: .color((i % 3 == 0 ? .white : rarity.color).opacity(left > 0.004 ? 0.9 : 0)), lineWidth: 1.6)
        }
        // What is left: a star the size of a coal, beating twice.
        let beat = time < 0.5 ? 0.6 : 0.6 + 0.7 * max(0, sin((time - 0.5) * 2 * .pi / 0.24))
        star(light, middle, 15 * beat, .white)
        light.fill(Path(ellipseIn: CGRect(x: middle.x - 34, y: middle.y - 34, width: 68, height: 68)), with: .radialGradient(Gradient(colors: [rarity.color.opacity(0.75 * beat), .clear]), center: middle, startRadius: 0, endRadius: 34))
    }

    /// The pane: cells between lines that leave the heart and rings around it.
    private static let spokes = 13, rings: [Double] = [0, 62, 150, 275, 620]

    private func corner(_ ring: Int, _ spoke: Int) -> CGPoint {
        let k = (spoke + Splendor.spokes) % Splendor.spokes, i = ring * 40 + k
        guard ring > 0 else { return .zero }
        let angle = (Double(k) + 0.7 * (chance(i, 3) - 0.5)) * 2 * .pi / Double(Splendor.spokes), far = Splendor.rings[ring] * (ring == 4 ? 1 : 0.78 + 0.44 * chance(i, 4))
        return CGPoint(x: cos(angle) * far, y: sin(angle) * far)
    }

    /// The cracks run in three jolts, each further than the last.
    func paintCracks(_ context: GraphicsContext, _ size: CGSize, _ time: Double) {
        let middle = CGPoint(x: size.width / 2, y: size.height * Splendor.heart)
        func grown(_ ring: Int) -> Double { let begin = [0, 0.0, 0.45, 0.9, 0.98][ring]; return min(1, max(0, (time - begin) / 0.12)) }
        var light = context
        light.blendMode = .plusLighter
        light.translateBy(x: middle.x, y: middle.y)
        let glow = min(1, time / burst)
        wheel(light, .zero, 330, turn: time * 0.9, strength: 0.42 * glow)
        for ring in 1..<Splendor.rings.count {
            let reach = grown(ring)
            guard reach > 0 else { continue }
            for spoke in 0..<Splendor.spokes {
                let from = corner(ring - 1, spoke), to = corner(ring, spoke), hue = Splendor.hue(Double(spoke) / Double(Splendor.spokes) + time * 0.8, saturation: 0.75)
                var crack = Path()
                crack.move(to: from)
                let bend = CGPoint(x: (from.x + to.x) / 2 + 12 * (chance(ring * 50 + spoke, 5) - 0.5), y: (from.y + to.y) / 2 + 12 * (chance(ring * 50 + spoke, 6) - 0.5))
                crack.addLine(to: CGPoint(x: from.x + (bend.x - from.x) * min(1, reach * 2), y: from.y + (bend.y - from.y) * min(1, reach * 2)))
                if reach > 0.5 { crack.addLine(to: CGPoint(x: bend.x + (to.x - bend.x) * (reach * 2 - 1), y: bend.y + (to.y - bend.y) * (reach * 2 - 1))) }
                if reach >= 1, ring < 4, chance(ring * 50 + spoke, 7) < 0.82 { crack.move(to: to); crack.addLine(to: corner(ring, spoke + 1)) }
                light.stroke(crack, with: .color(hue.opacity(0.55)), style: StrokeStyle(lineWidth: 6, lineJoin: .bevel))
                light.stroke(crack, with: .color(.white.opacity(0.95)), style: StrokeStyle(lineWidth: 1.5, lineJoin: .bevel))
            }
        }
    }

    // MARK: The burst

    /// Behind the hero: the light itself. `time`: since the burst.
    func paintLight(_ context: GraphicsContext, _ size: CGSize, _ time: Double) {
        let middle = CGPoint(x: size.width / 2, y: size.height * Splendor.heart), open = 1 - pow(1 - min(1, time / 0.4), 3), width = Double(size.width)
        var light = context
        light.blendMode = .plusLighter
        light.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(Gradient(colors: [color(time * 0.5).opacity(0.95), color(time * 0.5 + 0.2).opacity(0.45), color(time * 0.5 + 0.45).opacity(0.14)]), center: middle, startRadius: 0, endRadius: 120 + 420 * open))
        if kind == .pillar {
            // A column from the top to the bottom, wide at first.
            let half = (34 + 60 * max(0, 1 - time / 0.5) + 5 * sin(time * 21)) * open
            light.fill(Path(CGRect(x: middle.x - half * 2.4, y: 0, width: half * 4.8, height: size.height)), with: .linearGradient(Gradient(colors: [.clear, rarity.color.opacity(0.75), .white, rarity.color.opacity(0.75), .clear]), startPoint: CGPoint(x: middle.x - half * 2.4, y: 0), endPoint: CGPoint(x: middle.x + half * 2.4, y: 0)))
        }
        // A line of light across the panel, gone in a moment.
        let flare = max(0, 1 - time / 0.6)
        light.fill(Path(ellipseIn: CGRect(x: middle.x - width * open, y: middle.y - 9 * flare, width: width * 2 * open, height: 18 * flare)), with: .color(.white.opacity(flare)))
        rays(light, middle, time, reach: 620 * open, strength: 1)
        if rarity == .mythic, kind == .pillar { for i in 0..<5 { bolt(light, middle, size, time, i) } }
    }

    /// In front of them: rings, and everything that flies. `time`: since the burst.
    func paintDebris(_ context: GraphicsContext, _ size: CGSize, _ time: Double) {
        let middle = CGPoint(x: size.width / 2, y: size.height * Splendor.heart)
        if kind == .glass { pane(context, middle, time) }
        var light = context
        light.blendMode = .plusLighter
        for i in 0..<(rarity == .mythic ? 4 : 3) {
            let age = time - Double(i) * 0.17
            guard age > 0, age < 0.9 else { continue }
            let far = 40 + 620 * (1 - pow(1 - age / 0.9, 2)), box = CGRect(x: middle.x - far, y: middle.y - far, width: far * 2, height: far * 2)
            light.stroke(Path(ellipseIn: box), with: .color(color(Double(i) * 0.3 + time).opacity(0.85 * (1 - age / 0.9))), lineWidth: 2 + 16 * (1 - age / 0.9))
        }
        for i in 0..<70 {
            let age = time - 0.25 * chance(i, 11), life = 0.8 + 1.4 * chance(i, 12)
            guard age > 0, age < life else { continue }
            let angle = chance(i, 13) * 2 * .pi, far = (120 + 420 * chance(i, 14)) * (1 - pow(1 - age / life, 2.4))
            shard(light, CGPoint(x: middle.x + cos(angle) * far, y: middle.y + sin(angle) * far + 130 * age * age), side: 3 + 7 * chance(i, 15), turn: age * (3 + 6 * chance(i, 16)) + angle,
                  color: (i % 4 == 0 ? .white : color(chance(i, 17))).opacity(1 - age / life))
        }
    }

    /// The pane that held the picture, flying in pieces.
    private func pane(_ context: GraphicsContext, _ middle: CGPoint, _ time: Double) {
        guard time < 1.1 else { return }
        for ring in 1..<Splendor.rings.count {
            for spoke in 0..<Splendor.spokes {
                let corners = ring == 1 ? [CGPoint.zero, corner(1, spoke), corner(1, spoke + 1)] : [corner(ring - 1, spoke), corner(ring, spoke), corner(ring, spoke + 1), corner(ring - 1, spoke + 1)]
                let own = CGPoint(x: corners.map(\.x).reduce(0, +) / Double(corners.count), y: corners.map(\.y).reduce(0, +) / Double(corners.count)), i = ring * 60 + spoke
                let push = 1 + time * (1.1 + 1.5 * chance(i, 21)), spin = time * 5 * (chance(i, 22) - 0.5), flip = cos(time * 7 * (chance(i, 23) - 0.5)), shrink = 1 + 0.5 * time
                var piece = context
                piece.opacity = max(0, 1 - time / 1.1)
                piece.translateBy(x: middle.x + own.x * push, y: middle.y + own.y * push + 260 * time * time)
                piece.rotate(by: .radians(spin))
                piece.scaleBy(x: shrink * (abs(flip) < 0.08 ? 0.08 : flip), y: shrink)
                var path = Path()
                path.addLines(corners.map { CGPoint(x: $0.x - own.x, y: $0.y - own.y) })
                path.closeSubpath()
                let hue = chance(i, 24)
                piece.fill(path, with: .linearGradient(Gradient(colors: [Ink.pit.opacity(0.94), Splendor.hue(hue).opacity(0.55), Ink.pit.opacity(0.8)]), startPoint: CGPoint(x: -60, y: -60), endPoint: CGPoint(x: 60, y: 60)))
                piece.stroke(path, with: .color(Splendor.hue(hue, saturation: 0.35).opacity(0.95)), lineWidth: 1.6)
            }
        }
    }

    // MARK: What stays

    /// Once the hero is there: the rays keep turning, and pieces of light keep falling.
    func paintAfterglow(_ context: GraphicsContext, _ size: CGSize, _ time: Double) {
        let middle = CGPoint(x: size.width / 2, y: size.height * 0.4)
        var light = context
        light.blendMode = .plusLighter
        if kind == .glass { wheel(light, middle, 330, turn: time * 0.22, strength: 0.5) } else {
            light.fill(Path(ellipseIn: CGRect(x: middle.x - 250, y: middle.y - 250, width: 500, height: 500)), with: .radialGradient(Gradient(colors: [rarity.color.opacity(0.85), rarity.color.opacity(0.2), .clear]), center: middle, startRadius: 0, endRadius: 250))
        }
        rays(light, middle, time + length - burst, reach: 560, strength: 0.42 + 0.4 * max(0, 1 - time / 0.8))
        for i in 0..<64 {
            let fall = (time * (0.07 + 0.1 * chance(i, 31)) + chance(i, 32)).truncatingRemainder(dividingBy: 1), x = chance(i, 33) * Double(size.width) + 16 * sin(time * 0.9 + Double(i))
            shard(context, CGPoint(x: x, y: fall * Double(size.height) * 0.95 - 10), side: 2.4 + 4.6 * chance(i, 34), turn: time * (1.5 + 3 * chance(i, 35)) + Double(i), color: color(chance(i, 36) + time * 0.15).opacity(0.95 * (1 - fall * 0.85)))
        }
    }

    // MARK: Pieces

    /// Every color around a point, fading away from it.
    private func wheel(_ light: GraphicsContext, _ middle: CGPoint, _ reach: Double, turn: Double, strength: Double) {
        let box = Path(ellipseIn: CGRect(x: middle.x - reach, y: middle.y - reach, width: reach * 2, height: reach * 2))
        light.drawLayer { layer in
            layer.fill(box, with: .conicGradient(Gradient(colors: (0...12).map { Splendor.hue(Double($0) / 12 + turn) }), center: middle))
            layer.blendMode = .destinationIn
            layer.fill(box, with: .radialGradient(Gradient(colors: [.white.opacity(strength), .white.opacity(strength * 0.45), .clear]), center: middle, startRadius: 0, endRadius: reach))
        }
    }

    private func rays(_ light: GraphicsContext, _ middle: CGPoint, _ time: Double, reach: Double, strength: Double) {
        guard reach > 1 else { return }
        var light = light
        light.translateBy(x: middle.x, y: middle.y)
        let count = kind == .glass ? 24 : 18
        for i in 0..<count {
            let angle = Double(i) * 2 * .pi / Double(count) + time * 0.22, far = reach * (0.72 + 0.28 * sin(Double(i) * 2.7 + time * 2.2)), half = (i % 2 == 0 ? 0.085 : 0.04)
            var ray = Path()
            ray.move(to: .zero)
            ray.addLine(to: CGPoint(x: cos(angle - half) * far, y: sin(angle - half) * far))
            ray.addLine(to: CGPoint(x: cos(angle + half) * far, y: sin(angle + half) * far))
            ray.closeSubpath()
            light.fill(ray, with: .radialGradient(Gradient(colors: [color(Double(i) / Double(count) + time * 0.35).opacity(0.85 * strength), color(Double(i) / Double(count) + time * 0.35).opacity(0.4 * strength), .clear]), center: .zero, startRadius: 12, endRadius: far))
        }
    }

    /// Lightning, for the mythic ones: a new shape every few instants.
    private func bolt(_ light: GraphicsContext, _ middle: CGPoint, _ size: CGSize, _ time: Double, _ i: Int) {
        let turn = Int(time / 0.16) &* 11 &+ i, life = (time / 0.16).truncatingRemainder(dividingBy: 1)
        guard chance(turn, 41) < 0.6 else { return }
        let angle = chance(turn, 42) * 2 * .pi
        var path = Path(), point = middle
        path.move(to: point)
        for step in 1...9 {
            let far = Double(step) * 52, sway = 46 * (chance(turn &* 13 &+ step, 43) - 0.5)
            point = CGPoint(x: middle.x + cos(angle) * far - sin(angle) * sway, y: middle.y + sin(angle) * far + cos(angle) * sway)
            path.addLine(to: point)
        }
        light.stroke(path, with: .color(rarity.color.opacity(0.6 * (1 - life))), style: StrokeStyle(lineWidth: 8, lineJoin: .bevel))
        light.stroke(path, with: .color(.white.opacity(1 - life)), style: StrokeStyle(lineWidth: 2, lineJoin: .bevel))
    }

    /// A sliver that turns on itself, so that it glitters.
    private func shard(_ context: GraphicsContext, _ place: CGPoint, side: Double, turn: Double, color: Color) {
        let wide = side * cos(turn), lean = side * 0.5 * sin(turn * 0.7)
        var path = Path()
        path.move(to: CGPoint(x: place.x - wide, y: place.y + lean))
        path.addLine(to: CGPoint(x: place.x + lean, y: place.y - side * 1.3))
        path.addLine(to: CGPoint(x: place.x + wide, y: place.y - lean))
        path.addLine(to: CGPoint(x: place.x - lean, y: place.y + side * 1.3))
        path.closeSubpath()
        context.fill(path, with: .color(color))
    }

    private func star(_ context: GraphicsContext, _ place: CGPoint, _ side: Double, _ color: Color) {
        var path = Path()
        path.move(to: CGPoint(x: place.x, y: place.y - side))
        for (dx, dy) in [(0.16, -0.16), (1, 0), (0.16, 0.16), (0, 1), (-0.16, 0.16), (-1, 0), (-0.16, -0.16)] { path.addLine(to: CGPoint(x: place.x + dx * side, y: place.y + dy * side)) }
        path.closeSubpath()
        context.fill(path, with: .color(color))
    }
}

/// Letters with every color running through them, or the metal of a rank.
struct SplendidText: View {
    let text: String
    var size: CGFloat = 30
    /// No rank: prismatic.
    var rarity: Rarity?
    var time = 0.0

    var body: some View {
        Text(text).font(Letters.title(size)).tracking(size * 0.06).lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(LinearGradient(stops: stops, startPoint: .leading, endPoint: .trailing))
    }

    private var stops: [Gradient.Stop] {
        guard let rarity else { return (0...8).map { .init(color: Splendor.hue(Double($0) / 9 - time * 0.45, saturation: 0.5), location: Double($0) / 8) } }
        // A light runs through the metal.
        let head = (time * 0.5).truncatingRemainder(dividingBy: 1) * 1.6 - 0.3
        return [.init(color: rarity.color, location: 0), .init(color: rarity.color, location: min(1, max(0, head - 0.16))), .init(color: .white, location: min(1, max(0, head))), .init(color: rarity.color, location: min(1, max(0, head + 0.16))), .init(color: rarity.color, location: 1)]
    }
}

/// Says a hero is prismatic: the word and a sign, never the colors alone.
struct PrismBadge: View {
    var isShort = false

    static let sheen = AngularGradient(colors: (0...8).map { Splendor.hue(Double($0) / 8, saturation: 0.5) }, center: .center)

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "sparkles").font(.system(size: isShort ? 8 : 10, weight: .bold))
            if !isShort { Text(tr("Prismatic", "Prismatique")).font(Letters.figure(14)) }
        }
        .foregroundStyle(Ink.pit).padding(.horizontal, isShort ? 4 : 9).frame(height: isShort ? 14 : 22)
        .background(LinearGradient(colors: (0...6).map { Splendor.hue(Double($0) / 7, saturation: 0.42) }, startPoint: .leading, endPoint: .trailing), in: Capsule())
        .fixedSize()
        .help(tr("Prismatic: one hero in \(Int(1 / Calling.prismaticOdds))", "Prismatique : un héros sur \(Int(1 / Calling.prismaticOdds))"))
        .accessibilityLabel(tr("Prismatic", "Prismatique"))
    }
}
