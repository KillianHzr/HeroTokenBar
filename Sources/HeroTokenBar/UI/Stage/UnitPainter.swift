import SwiftUI

/// What a color does to someone: the same drawing, seen through another light.
enum Sheen: Equatable {
    case plain
    case variant(Variant, seed: String)
    /// A prismatic hero: every hue, one after the other.
    case prismatic
    /// Black: someone not known yet.
    case shadow
    /// The same, seen on a dark ground.
    case dusk

    static func of(_ variant: Variant?, _ id: String) -> Sheen { variant.map { .variant($0, seed: id) } ?? .plain }
    static func of(_ hero: Hero) -> Sheen { hero.isPrismatic ? .prismatic : .plain }

    /// The moment shown where nothing moves: a prismatic one must not look plain there.
    static let still = 0.85

    /// How the colors change at this moment. Those that never stay still go round in a few steps, so that each is worked
    /// out only once.
    func dye(_ clock: Double) -> Dye? {
        switch self {
        case .plain: nil
        case .variant(.strange, let seed): .hue(Int(100 + Dice.hash(seed) % 160))
        case .variant(.gilded, _): .gold
        case .variant(.prismatic, _), .prismatic: .hue((Int(clock * 10) % 18 + 18) % 18 * 20)
        case .shadow: .shadow
        case .dusk: .dusk
        }
    }

    /// The glints around them.
    var sparkle: Color? {
        switch self {
        case .variant(.gilded, _): Color(hex: 0xFFE9A0)
        case .variant(.prismatic, _), .prismatic: .white
        default: nil
        }
    }
}

extension GraphicsContext {
    /// Someone with their feet on `foot`. Everyone is drawn facing right; `flipped` turns them to the left.
    @MainActor
    func draw(_ frame: Unit.Frame, of unit: Unit, foot: CGPoint, scale: CGFloat, flipped: Bool = false, opacity: Double = 1, sheen: Sheen = .plain, clock: Double = 0, flash: Double = 0) {
        var layer = self
        layer.opacity *= opacity
        layer.translateBy(x: foot.x, y: foot.y)
        if flipped { layer.scaleBy(x: -1, y: 1) }
        if flash > 0 { layer.addFilter(.brightness(0.55 * flash)) }
        let corner = CGPoint(x: (frame.place.minX - unit.size.width / 2) * scale, y: (frame.place.minY - unit.size.height + Unit.ground) * scale)
        let image = Image(decorative: sheen.dye(clock).map { Art.dyed(frame.image, $0, tone: unit.tone) } ?? frame.image, scale: 1).interpolation(.none), box = CGRect(x: corner.x, y: corner.y, width: frame.place.width * scale, height: frame.place.height * scale)
        guard case .variant(.gilded, let seed) = sheen else { return layer.draw(image, in: box) }
        // A light runs over the metal, a row of pixels after the other.
        layer.drawLayer { metal in
            metal.draw(image, in: box)
            metal.blendMode = .sourceAtop
            let body = unit.bounds, head = GraphicsContext.gleam(clock, seed) * Double(body.width + body.height), left = Double(body.minX - unit.size.width / 2)
            var core = Path(), edge = Path()
            for row in 0..<Int(frame.place.height) {
                let y = Double(frame.place.minY) + Double(row), x = (left + head - (y - Double(body.minY)) * 0.6).rounded(), top = corner.y + CGFloat(row) * scale
                core.addRect(CGRect(x: x * scale, y: top, width: 5 * scale, height: scale))
                edge.addRect(CGRect(x: (x - 3) * scale, y: top, width: 3 * scale, height: scale))
                edge.addRect(CGRect(x: (x + 5) * scale, y: top, width: 2 * scale, height: scale))
            }
            metal.fill(core, with: .color(Color(hex: 0xFFFFEE).opacity(0.78)))
            metal.fill(edge, with: .color(Color(hex: 0xFFFAC8).opacity(0.42)))
        }
    }

    /// How far the light has run over the body, from before it to past it, each at their own moment.
    static func gleam(_ clock: Double, _ seed: String) -> Double { (clock * 0.42 + Double(Dice.hash(seed) % 100) / 100).truncatingRemainder(dividingBy: 1) * 2.1 - 0.3 }

    /// A few glints that come and go over a body.
    func sparkle(_ color: Color, over box: CGRect, clock: Double, count: Int = 5) {
        for i in 0..<count {
            let seed = Double(i) * 1.618, life = (clock * 0.7 + seed).truncatingRemainder(dividingBy: 1)
            let turn = Dice.mix(UInt64(i) &* 97 &+ UInt64(max(0, clock * 0.7 + seed)))
            let x = box.minX + box.width * CGFloat(turn % 100) / 100, y = box.minY + box.height * CGFloat(turn / 100 % 100) / 100
            let size = 4.5 * sin(life * .pi)
            var star = Path()
            star.move(to: CGPoint(x: x, y: y - size))
            for (dx, dy) in [(0.22, -0.22), (1, 0), (0.22, 0.22), (0, 1), (-0.22, 0.22), (-1, 0), (-0.22, -0.22)] { star.addLine(to: CGPoint(x: x + dx * size, y: y + dy * size)) }
            star.closeSubpath()
            fill(star, with: .color(color.opacity(0.95)))
        }
    }
}

/// Someone moving on a page: breathing, showing off now and then, striking when touched.
struct Performer: View {
    let name: String
    var scale: CGFloat = 2
    var sheen = Sheen.plain
    var flipped = false
    /// Plays its pose once when this changes.
    var cue = 0
    var cuePose = Unit.Pose.attack
    var frozen: Date?
    var isStill = false
    /// When the pose was cued, for pictures taken one by one.
    var cuedAt: Date?

    @State private var cued: Date?

    var body: some View {
        let unit = Art.unit(name)
        let size = unit.map { CGSize(width: $0.size.width * scale, height: ($0.size.height - Unit.ground + 4) * scale) } ?? .zero
        TimelineView(.animation(minimumInterval: 1 / 24, paused: frozen != nil || isStill)) { timeline in
            Canvas(rendersAsynchronously: false) { context, size in
                guard let unit else { return }
                let date = frozen ?? timeline.date, clock = date.timeIntervalSinceReferenceDate
                guard let frame = pose(unit, date, clock) else { return }
                let foot = CGPoint(x: size.width / 2, y: size.height - 4 * scale)
                context.draw(frame, of: unit, foot: foot, scale: scale, flipped: flipped, sheen: sheen, clock: clock)
                if let glint = sheen.sparkle {
                    let b = unit.bounds
                    context.sparkle(glint, over: CGRect(x: foot.x + (b.minX - unit.size.width / 2) * scale, y: foot.y - (unit.size.height - Unit.ground - b.minY) * scale, width: b.width * scale, height: b.height * scale), clock: clock)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
        .onChange(of: cue) { cued = Date() }
    }

    private func pose(_ unit: Unit, _ date: Date, _ clock: Double) -> Unit.Frame? {
        if isStill { return unit.frames(.stand).first }
        if let cued = cuedAt ?? cued {
            let age = date.timeIntervalSince(cued), beat = 0.055
            if age >= 0, age < Double(unit.frames(cuePose).count) * beat { return unit.frame(cuePose, after: age, beat: beat, loops: false) }
        }
        // A flourish every few breaths, each at their own moment.
        let idle = Double(unit.frames(.idle).count) * Unit.beat, cycle = 6 + Double(Dice.hash(name) % 40) / 10
        let moment = (clock + Double(Dice.hash(name) % 700) / 100).truncatingRemainder(dividingBy: cycle)
        return moment < idle ? unit.frame(.idle, after: moment) : unit.frame(.stand, after: moment - idle)
    }
}

/// An effect, played over and over or once.
struct EffectView: View {
    let name: String
    var scale: CGFloat = 1.5
    var beat = 0.06
    var start: Date?
    var frozen: Date?

    var body: some View {
        let unit = Art.unit("fx/" + name)
        TimelineView(.animation(minimumInterval: 1 / 24, paused: frozen != nil)) { timeline in
            Canvas { context, size in
                guard let unit else { return }
                let date = frozen ?? timeline.date, count = Double(unit.frames(.play).count) * beat
                let age = start.map { date.timeIntervalSince($0) } ?? date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: count)
                guard age >= 0, age < count, let frame = unit.frame(.play, after: age, beat: beat) else { return }
                context.effect(frame, of: unit, at: CGPoint(x: size.width / 2, y: size.height / 2), scale: scale)
            }
        }
        .frame(width: (unit?.size.width ?? 10) * scale, height: (unit?.size.height ?? 10) * scale)
        .allowsHitTesting(false)
    }
}

extension GraphicsContext {
    /// An effect centered on a point.
    func effect(_ frame: Unit.Frame, of unit: Unit, at point: CGPoint, scale: CGFloat, opacity: Double = 1) {
        var layer = self
        layer.opacity *= opacity
        layer.draw(Image(decorative: frame.image, scale: 1).interpolation(.none),
                   in: CGRect(x: point.x + (frame.place.minX - unit.size.width / 2) * scale, y: point.y + (frame.place.minY - unit.size.height / 2) * scale,
                              width: frame.place.width * scale, height: frame.place.height * scale))
    }
}
