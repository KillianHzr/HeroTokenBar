import HeroRules
import SwiftUI

/// Someone answers. The light climbs through the rarities it could stop at; the rarest break out of a hush or out of the
/// picture itself (`Splendor`), then the hero stands there with all that is said of them.
struct Ceremony: View {
    let hero: Hero
    /// Others still waiting to be greeted.
    let left: Int
    /// For pictures: the scene is shown at a fixed moment, once everything is in place.
    var frozen: Date?
    let next: () -> Void
    let skip: () -> Void

    @State private var start = Date()

    private var data: HeroData { hero.data }
    /// Everyone has their own sparks, the same each time the scene is seen.
    private var sparks: UInt64 { Dice.hash(hero.id) }
    /// The ranks the light climbs through before it settles: from rare up, the commonest show their own light at once.
    private var climb: [Rarity] { data.rarity <= .rare ? [data.rarity] : Rarity.allCases.filter { $0 >= .rare && $0 <= data.rarity } }
    private static let step = 0.62
    /// The rarest do not just appear.
    private var splendor: Splendor? { Splendor(rarity: data.rarity, id: hero.id) }
    /// When the light has shown how rare they are.
    private var summit: Double { 0.7 + Double(climb.count) * Ceremony.step }
    /// When they are seen.
    private var reveal: Double { summit + (splendor?.length ?? 0) }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: frozen != nil)) { timeline in
            let time = frozen != nil ? reveal + 3 : max(0, timeline.date.timeIntervalSince(start))
            ZStack {
                Color.black
                if let splendor, time >= summit, time < reveal { marvel(splendor, time) } else if time < reveal { gathering(time) } else { arrival(time - reveal) }
                // The instant between the two.
                Color.white.opacity(max(0, 1 - abs(time - reveal) / 0.22)).allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .onTapGesture { hurry(time) }
        }
        .frame(width: PanelView.size.width, height: PanelView.size.height)
        .clipped()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tr("\(data.name.en) answers, \(data.rarity.name.en)", "\(data.name.fr) répond, \(data.rarity.name.fr)"))
    }

    /// A touch goes to the next moment worth seeing.
    private func hurry(_ time: Double) {
        guard frozen == nil else { return }
        if time < summit, splendor != nil { start = Date().addingTimeInterval(-summit) } else if time < reveal { start = Date().addingTimeInterval(-reveal + 0.05) } else if time > reveal + 0.8 { next() }
    }

    // MARK: The light

    private func rank(_ time: Double) -> Rarity { climb[min(climb.count - 1, max(0, Int((time - 0.4) / Ceremony.step)))] }

    private func gathering(_ time: Double) -> some View {
        let rank = rank(time), since = (time - 0.4).truncatingRemainder(dividingBy: Ceremony.step), surge = time > 0.4 ? max(0, 1 - since / 0.3) : 0
        return Canvas { context, size in paintLight(context, size, time, rank, surge) }
            .offset(x: surge * 3 * sin(time * 90), y: surge * 3 * cos(time * 77))
    }

    private func paintLight(_ context: GraphicsContext, _ size: CGSize, _ time: Double, _ rank: Rarity, _ surge: Double) {
        let middle = CGPoint(x: size.width / 2, y: size.height * Splendor.heart), grow: Double = min(1, time / summit)
        let glow: Double = 120 + 150 * grow + 70 * surge
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(Gradient(colors: [rank.color.opacity(0.75), rank.color.opacity(0.22), .clear]), center: middle, startRadius: 0, endRadius: glow * 1.5))
        // Rays, longer as it goes.
        var rays = context
        rays.blendMode = .plusLighter
        rays.translateBy(x: middle.x, y: middle.y)
        for i in 0..<18 {
            let angle: Double = Double(i) * .pi / 9 + time * 0.35, wave: Double = 0.65 + 0.35 * sin(Double(i) * 2.4 + time * 3)
            let reach: Double = (90 + 340 * grow * grow) * wave
            rays.fill(Ceremony.ray(angle, 0.035 + 0.03 * surge, reach), with: .radialGradient(Gradient(colors: [rank.color.opacity(0.6), .clear]), center: .zero, startRadius: 10, endRadius: reach))
        }
        // Sparks drawn in.
        for i in 0..<70 {
            let seed = Dice.mix(UInt64(i) &* 131 &+ sparks), speed: Double = 0.55 + Double(seed % 50) / 100
            let life: Double = (time * speed + Double(seed % 97) / 97).truncatingRemainder(dividingBy: 1)
            let angle: Double = Double(seed % 628) / 100 + life, distance: Double = (1 - life) * (170 + Double(seed / 628 % 190)), side: Double = 1 + 2.6 * life
            let color = i % 3 == 0 ? Color.white : rank.color
            context.fill(Path(ellipseIn: CGRect(x: middle.x + cos(angle) * distance, y: middle.y + sin(angle) * distance, width: side, height: side)), with: .color(color.opacity(life)))
        }
        if let orb = Art.unit("fx/orb/" + Ceremony.orb(rank)) {
            // The orb turns whole; it only breaks at the end.
            let frames = orb.frames(.play), whole = max(1, frames.count * 6 / 10)
            if !frames.isEmpty { context.effect(frames[Int(time / 0.07) % whole], of: orb, at: middle, scale: 1.3 + 0.9 * grow + 0.35 * surge) }
        }
    }

    private static func ray(_ angle: Double, _ width: Double, _ reach: Double) -> Path {
        var ray = Path()
        ray.move(to: .zero)
        ray.addLine(to: CGPoint(x: cos(angle - width) * reach, y: sin(angle - width) * reach))
        ray.addLine(to: CGPoint(x: cos(angle + width) * reach, y: sin(angle + width) * reach))
        ray.closeSubpath()
        return ray
    }

    private static func orb(_ rarity: Rarity) -> String { [.epic: "epic", .legendary: "legendary", .mythic: "mythic"][rarity] ?? "rare" }

    // MARK: The marvel

    /// The picture breaks or goes dark, then bursts; a black shape stands in the light before it is seen.
    private func marvel(_ splendor: Splendor, _ time: Double) -> some View {
        let age = time - summit, since = age - splendor.burst, jolt = splendor.shake(age)
        // Shaken a little larger than the panel: no border shows.
        return ZStack {
            if since < 0 {
                if splendor.kind == .glass { Canvas { context, size in paintLight(context, size, time, data.rarity, 0) } }
                Canvas { context, size in splendor.kind == .glass ? splendor.paintCracks(context, size, age) : splendor.paintHush(context, size, age) }
            } else {
                Canvas { context, size in splendor.paintLight(context, size, since) }
                layout(-1) { figure(-1, sheen: .shadow).scaleEffect(0.8 + 0.2 * min(1, since / (splendor.length - splendor.burst)), anchor: .bottom).opacity(min(1, since / 0.25)) }
                Canvas { context, size in splendor.paintDebris(context, size, since) }
            }
        }
        .scaleEffect(1 + hypot(jolt.width, jolt.height) / 170).offset(jolt)
        .overlay { if since >= 0 { Color.white.opacity(max(0, 1 - since / 0.28)) } }
    }

    // MARK: The hero

    private func paintAfterglow(_ context: GraphicsContext, _ size: CGSize, _ time: Double) {
        // The splendor centres its light at 40 % of the height it is given: give it the height that puts it on the hero.
        if let splendor { return splendor.paintAfterglow(context, CGSize(width: size.width, height: (Ceremony.feet - 95) / 0.4), time) }
        let middle = CGPoint(x: size.width / 2, y: size.height * Ceremony.heart), rarity = data.rarity
        var light = context
        light.blendMode = .plusLighter
        light.fill(Path(ellipseIn: CGRect(x: middle.x - 230, y: middle.y - 230, width: 460, height: 460)), with: .radialGradient(Gradient(colors: [rarity.color.opacity(0.8), rarity.color.opacity(0.18), .clear]), center: middle, startRadius: 0, endRadius: 230))
        // What is left of the light comes down.
        for i in 0..<26 {
            let seed = Dice.mix(UInt64(i) &* 977 &+ sparks), speed: Double = 0.08 + Double(seed % 40) / 400
            let fall: Double = (time * speed + Double(seed % 101) / 101).truncatingRemainder(dividingBy: 1), side: Double = 1.2 + Double(seed % 5) / 2
            let x: Double = Double(seed / 101 % 440) + sin(time + Double(i)) * 12
            context.fill(Path(ellipseIn: CGRect(x: x, y: fall * Double(size.height) * 0.85, width: side, height: side)), with: .color(rarity.color.opacity(0.85 * (1 - fall))))
        }
    }

    /// The hero, their feet always at the same height, with what is said of them underneath.
    private func layout(_ time: Double, @ViewBuilder hero: () -> some View) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            hero().frame(height: 330, alignment: .bottom)
            words(time).opacity(time < 0 ? 0 : come(time, 0.15, 0.4))
            buttons.opacity(time < 0 ? 0 : come(time, 1.3))
        }
    }

    private func figure(_ time: Double, sheen: Sheen) -> some View {
        ZStack(alignment: .bottom) {
            GroundShadow(width: 220)
            Performer(name: "u/\(data.id)", scale: 3.6, sheen: sheen, frozen: frozen, cuedAt: frozen == nil ? start.addingTimeInterval(reveal + 1.5) : nil)
                .brightness(time < 0 ? 0 : max(0, 1 - time / 0.45))
                .scaleEffect(splendor == nil ? 1.25 - 0.25 * come(time, 0, 0.4) : 1 + 0.12 * (1 - come(time, 0, 0.5)), anchor: .bottom)
        }
    }

    private func come(_ time: Double, _ after: Double, _ length: Double = 0.35) -> Double { let x = min(1, max(0, (time - after) / length)); return x * x * (3 - 2 * x) }

    /// The hero on its rarity's color, the light coming down; under it, what is said of them, then the buttons.
    private func arrival(_ time: Double) -> some View {
        let color = Kit.rarity(data.rarity)
        return ZStack(alignment: .bottom) {
            Kit.ground
            RadialGradient(colors: [color.opacity(0.42), color.opacity(0.12), .clear], center: UnitPoint(x: 0.5, y: Ceremony.heart), startRadius: 0, endRadius: 330)
                .opacity(come(time, 0, 0.8))
            // The light and what falls from it stay off the hero: nothing is drawn through the sprite.
            Canvas { context, size in paintAfterglow(context, size, time) }
                .mask {
                    ZStack {
                        Rectangle()
                        Circle().fill(RadialGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.7), .init(color: .clear, location: 1)], center: .center, startRadius: 0, endRadius: 190))
                            .frame(width: 380, height: 380)
                            .position(x: PanelView.size.width / 2, y: Ceremony.feet - 95)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
                }
            layout(time) { figure(time, sheen: .plain) }
        }
    }

    /// Where the hero's feet stand, from the top of the panel.
    private static var feet: Double { Double(PanelView.size.height) - Ceremony.below }

    /// Where the hero stands, as a share of the panel's height: the light is centred on it.
    private static var heart: Double { 1 - (Ceremony.below + 95) / Double(PanelView.size.height) }
    /// What lies under the hero's feet: the words and the buttons.
    private static let below: Double = 236

    /// The name, the rarity in its stars and word, who they are: on a card, never on the light.
    private func words(_ time: Double) -> some View {
        let rarity = data.rarity, faction = Faction.byID[data.faction], color = Kit.rarity(rarity)
        return VStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(0..<rarity.pips, id: \.self) { i in
                    let pop = come(time, 0.35 + Double(i) * 0.11, 0.2)
                    Image(systemName: "diamond.fill").font(.system(size: 11)).foregroundStyle(color).scaleEffect(0.2 + 0.8 * pop + 0.4 * sin(pop * .pi)).opacity(pop)
                }
                Text(rarity.name.text).font(Kit.strong).foregroundStyle(color).padding(.leading, 4).opacity(come(time, 0.4))
            }
            .accessibilityElement().accessibilityLabel(rarity.name.text)
            Text(data.name.text).font(Kit.title(26)).lineLimit(1).minimumScaleFactor(0.6).opacity(come(time, 0.5)).offset(y: 10 * (1 - come(time, 0.5)))
            Text(data.title.text.prefix(1).uppercased() + data.title.text.dropFirst()).font(Kit.body).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8).opacity(come(time, 0.7))
            HStack(spacing: 6) {
                tag(data.affinity.symbol, data.affinity.color, data.affinity.name.text)
                tag(data.role.symbol, .secondary, data.role.name.text)
                tag(faction?.symbol ?? "flag.fill", faction?.color ?? .secondary, faction?.name.text ?? data.faction)
            }
            .opacity(come(time, 0.85))
            Text(tr("Level \(hero.level) · \(hero.stars) stars", "Niveau \(hero.level) · \(hero.stars) étoiles")).font(Kit.small).foregroundStyle(.secondary).opacity(come(time, 1.0))
        }
        .padding(.vertical, 14).padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: Kit.radius, style: .continuous).fill(Kit.ground))
        .overlay(RoundedRectangle(cornerRadius: Kit.radius, style: .continuous).strokeBorder(color.opacity(0.35)))
        .padding(.horizontal, 16)
    }

    private func tag(_ symbol: String, _ color: Color, _ text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 10, weight: .bold)).foregroundStyle(color)
            Text(text).lineLimit(1)
        }
        .font(.system(size: 11.5, weight: .semibold))
        .padding(.horizontal, 9).frame(height: 22)
        .background(Capsule().fill(Kit.raised))
        .fixedSize()
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            Button(left > 0 ? tr("Next · \(left) more", "Suivant · encore \(left)") : tr("Welcome", "Bienvenue"), action: next).buttonStyle(.stone(.main, wide: true)).keyboardShortcut(.defaultAction)
            if left > 0 { Button(tr("Skip all", "Tout passer"), action: skip).buttonStyle(.stone(.plain, wide: true)).frame(width: 132) }
        }
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 18)
    }
}
