import SwiftUI

/// The company where it is: a painted place, the ground it stands on, and whoever is in the way.
struct StageView: View {
    let store: GameStore
    let model: StageModel
    /// A fixed moment, for pictures.
    var frozen: Date?

    static let size = CGSize(width: 440, height: 208)
    /// Where things are set down.
    static let ground: CGFloat = 158

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 24, paused: frozen != nil)) { timeline in
            Canvas(opaque: true, rendersAsynchronously: false) { context, _ in
                var painter = StagePainter(context: context, guild: store.guild, model: model, date: frozen ?? timeline.date)
                painter.paint()
            }
        }
        .frame(width: StageView.size.width, height: StageView.size.height)
        .clipped()
        .accessibilityElement()
        .accessibilityLabel(label)
    }

    private var label: String {
        switch model.scene {
        case .walk: tr("The team walks through \(store.guild.biome.name.en)", "L'équipe marche dans \(Perk.lowered(store.guild.biome.name.fr))")
        case .battle: tr("The team is fighting", "L'équipe se bat")
        case .room(let room, _): room.kind.name.text
        }
    }
}

@MainActor
struct StagePainter {
    var context: GraphicsContext
    let guild: GuildState
    let model: StageModel
    let date: Date

    private var time: Double { date.timeIntervalSince(model.start) }
    private var clock: Double { date.timeIntervalSinceReferenceDate }
    private let size = StageView.size

    private var biome: Biome {
        switch model.scene {
        case .battle(let film): film.record.report.biome
        case .room(let room, _): room.biome
        case .walk: guild.hunt?.biome ?? guild.rift.run.map { Rift.biome(week: guild.rift.week, step: $0.step) } ?? guild.biome
        }
    }

    mutating func paint() {
        paintPlace()
        switch model.scene {
        case .walk: paintWalk()
        case .battle(let film): paintBattle(film)
        case .room(let room, _): paintRoom(room)
        }
        if let gains = model.gains { paintGains(gains) }
        if let offering = model.offering { paintOffering(offering) }
    }

    private func picture(_ image: CGImage?, _ frame: CGRect, opacity: Double = 1) {
        guard let image else { return }
        var layer = context
        layer.opacity *= opacity
        layer.draw(Image(decorative: image, scale: 1).interpolation(.none), in: frame)
    }

    // MARK: The place

    /// How fast the place goes by, for each point walked.
    static let drift = 0.16

    /// The camera is held by hand: the place sways a few points, slowly, even while the company waits.
    static func sway(_ clock: Double) -> CGSize {
        CGSize(width: 2.2 * sin(clock * 0.21) + 0.8 * sin(clock * 0.53 + 1.3), height: 1.1 * sin(clock * 0.17 + 0.6) + 0.4 * sin(clock * 0.41 + 2.1))
    }

    /// The place, then its mirror image, then the place again: each edge meets itself, and it never ends nor turns back.
    static func panels(walked: Double, width: CGFloat) -> [(x: CGFloat, isMirrored: Bool)] {
        let gone = walked * drift, first = Int((gone / Double(width)).rounded(.down))
        var out: [(x: CGFloat, isMirrored: Bool)] = [], index = first
        while CGFloat(Double(index) * Double(width) - gone) < StageView.size.width {
            out.append((CGFloat(Double(index) * Double(width) - gone), index % 2 != 0))
            index += 1
        }
        return out
    }

    private func paintPlace() {
        let biome = biome, area = Path(CGRect(origin: .zero, size: size)), walked = model.distance(at: date), sway = StagePainter.sway(clock)
        context.fill(area, with: .color(biome.deep))
        if let scene = Art.scene(biome.scene) {
            let height = size.height * 1.45, width = CGFloat(scene.width) / CGFloat(scene.height) * height, top = (size.height - height) * 0.35
            // The sideways sway goes through the walk, so that the place still covers the whole stage.
            for panel in StagePainter.panels(walked: walked - sway.width / StagePainter.drift, width: width) {
                var layer = context
                layer.translateBy(x: panel.isMirrored ? panel.x + width : panel.x, y: top + sway.height)
                if panel.isMirrored { layer.scaleBy(x: -1, y: 1) }
                // A hair wider, so that no seam shows between two.
                layer.draw(Image(decorative: scene, scale: 1), in: CGRect(x: -0.5, y: 0, width: width + 1, height: height))
            }
        }
        // The ground comes up out of the dark, with the lantern's pool on it.
        context.fill(area, with: .linearGradient(Gradient(stops: [
            .init(color: biome.deep.opacity(0.6), location: 0), .init(color: biome.deep.opacity(0.1), location: 0.32), .init(color: biome.deep.opacity(0.3), location: 0.46),
            .init(color: biome.deep.opacity(0.92), location: 0.72), .init(color: biome.deep, location: 1),
        ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        let flicker = 1 + 0.03 * sin(clock * 6.1) + 0.02 * sin(clock * 11.7)
        var pool = context
        pool.blendMode = .plusLighter
        pool.translateBy(x: size.width / 2, y: StageView.ground - 2)
        pool.scaleBy(x: 1, y: 0.2)
        pool.fill(Path(ellipseIn: CGRect(x: -230, y: -230, width: 460, height: 460)), with: .radialGradient(Gradient(colors: [biome.light.opacity(0.3), biome.light.opacity(0.09), .clear]), center: .zero, startRadius: 0, endRadius: 225 * flicker))
        paintDust(biome, walked, sway)
    }

    /// Specks in the air: they drift, and fly by when the company walks. Nearer than the place, they sway a little more.
    private func paintDust(_ biome: Biome, _ walked: Double, _ sway: CGSize) {
        for i in 0..<26 {
            let seed = Dice.mix(UInt64(i) &* 7919), depth = 0.4 + Double(seed % 100) / 100
            let x = (Double(seed / 100 % 520) - walked * depth * 1.6 + sin(clock * 0.35 + Double(i)) * 10 + sway.width * (1 + depth)).truncatingRemainder(dividingBy: 520)
            let y = 40 + Double(seed / 52_000 % 140) + sin(clock * 0.5 * depth + Double(i) * 2) * 8 + sway.height * (1 + depth)
            let side = 1 + depth
            context.fill(Path(ellipseIn: CGRect(x: (x < 0 ? x + 520 : x) - 40, y: y, width: side, height: side)), with: .color(biome.light.opacity(0.16 + 0.3 * depth * (0.5 + 0.5 * sin(clock * 1.3 + Double(i) * 3)))))
        }
    }

    // MARK: People

    private func shadow(_ foot: CGPoint, width: CGFloat) {
        context.fill(Path(ellipseIn: CGRect(x: foot.x - width / 2, y: foot.y - width * 0.09, width: width, height: width * 0.2)), with: .color(.black.opacity(0.5)))
    }

    private func wait(_ unit: Unit, _ i: Int) -> Unit.Frame? { unit.frame(.stand, after: clock + Double(i) * 0.37) }

    /// The glints of a prismatic one.
    private func glitter(_ hero: Hero, _ foot: CGPoint) {
        if let glint = Sheen.of(hero).sparkle { context.sparkle(glint, over: CGRect(x: foot.x - 32, y: foot.y - 84, width: 64, height: 80), clock: clock) }
    }

    private func paintWalk() {
        let heroes = guild.marching, places = BattleFilm.places(heroes.map(\.heroClass.row), mirrored: false)
        for (i, hero) in heroes.enumerated().sorted(by: { places[$0.offset].y < places[$1.offset].y }) {
            guard let unit = Art.unit(hero.figure.art) else { continue }
            let foot = CGPoint(x: places[i].x + 78, y: places[i].y)
            shadow(foot, width: 44)
            guard let frame = model.isMoving ? unit.frame(.run, after: clock + Double(i) * 0.21) : wait(unit, i) else { continue }
            context.draw(frame, of: unit, foot: foot, scale: 1.5, opacity: hero.isDown ? 0.35 : 1, sheen: Sheen.of(hero), clock: clock)
            glitter(hero, foot)
        }
    }

    // MARK: Battles

    private mutating func paintBattle(_ film: BattleFilm) {
        let time = time
        var offsets = [CGSize](repeating: .zero, count: film.actors.count)
        var acting: [Int: BattleFilm.Gesture] = [:], strikers: Set<Int> = []
        for move in film.moves where move.time - 1.2 <= time && time < move.time + 1.3 {
            let gesture = BattleFilm.Gesture(film.actors[move.actor].unit, landing: move.time + BattleFilm.reach)
            guard gesture.start <= time, time < gesture.end else { continue }
            acting[move.actor] = gesture
            guard !move.isRanged, move.isHostile, let target = move.targets.first else {
                offsets[move.actor] = .zero
                strikers.remove(move.actor)
                continue
            }
            // There before the blow, back once it has landed.
            let from = film.actors[move.actor].home, to = film.actors[target].home
            let go = min(1, max(0, (time - gesture.start) / max(0.08, gesture.blow - gesture.start) * 1.35)), back = min(1, max(0, (time - gesture.blow - 0.12) / max(0.1, gesture.end - gesture.blow - 0.12)))
            let push = ease(go) * (1 - ease(back)), gap = max(0, abs(to.x - from.x) - 30 * (film.actors[move.actor].scale + film.actors[target].scale) / 2 - 8)
            offsets[move.actor] = CGSize(width: (to.x > from.x ? 1 : -1) * gap * push, height: (to.y - from.y) * push * 0.6)
            strikers.insert(move.actor)
        }
        var struck: [Int: Double] = [:]
        for strike in film.strikes where strike.time <= time && time < strike.time + 0.26 { struck[strike.actor] = time - strike.time }
        // Those behind first, and over them whoever strikes, the heroes last.
        func depth(_ i: Int) -> CGFloat { film.actors[i].home.y + (strikers.contains(i) ? film.actors[i].isHero ? 2000 : 1000 : 0) }
        for i in film.actors.indices.sorted(by: { depth($0) < depth($1) }) {
            let actor = film.actors[i]
            guard let unit = actor.unit else { continue }
            var foot = CGPoint(x: actor.home.x + offsets[i].width, y: actor.home.y + offsets[i].height)
            let down = film.isDown(i, at: time)
            if let down {
                let fall = Double(unit.frames(.death).count) * 0.05
                if down < fall, let frame = unit.frame(.death, after: down, beat: 0.05, loops: false) {
                    context.draw(frame, of: unit, foot: foot, scale: actor.scale, flipped: !actor.isHero, sheen: actor.sheen, clock: clock)
                } else if actor.isHero, let frame = unit.frames(.stand).first {
                    // A hero is never gone: only out of it until the next room.
                    context.draw(frame, of: unit, foot: foot, scale: actor.scale, opacity: min(0.22, (down - fall)), sheen: .shadow)
                }
                continue
            }
            if let hit = struck[i], acting[i] == nil { foot.x += (actor.isHero ? -1 : 1) * 6 * (1 - hit / 0.26) }
            shadow(foot, width: max(34, unit.bounds.width * 0.85) * actor.scale * 0.72)
            if (actor.isElite || actor.isBoss) && !actor.isHero || actor.variant != nil { paintAura(foot, actor) }
            let frame: Unit.Frame? = if let gesture = acting[i] {
                unit.frame(.attack, after: time - gesture.start, beat: gesture.beat, loops: false)
            } else if let hit = struck[i] {
                unit.frame(.hit, after: hit, beat: 0.26 / Double(max(1, unit.frames(.hit).count)), loops: false)
            } else {
                wait(unit, i)
            }
            guard let frame else { continue }
            context.draw(frame, of: unit, foot: foot, scale: actor.scale, flipped: !actor.isHero, sheen: actor.sheen, clock: clock, flash: struck[i].map { max(0, 1 - $0 / 0.09) } ?? 0)
            if let glint = actor.sheen.sparkle { context.sparkle(glint, over: CGRect(x: foot.x - 24 * actor.scale, y: actor.top, width: 48 * actor.scale, height: actor.home.y - actor.top), clock: clock, count: 7) }
        }
        for i in film.actors.indices where film.isDown(i, at: time) == nil { paintBar(film, i, offset: offsets[i]) }
        paintShots(film)
        paintStrikes(film, offsets)
        paintFloaters(film, offsets)
        if let cry = film.moves.last(where: { $0.isUltimate && $0.time <= time && time < $0.time + 0.95 }) { paintCry(film, cry, age: time - cry.time) }
        if time > film.length - 0.4 { paintVerdict(film.won) }
    }

    private func ease(_ x: Double) -> Double { x * x * (3 - 2 * x) }

    private func paintAura(_ foot: CGPoint, _ actor: BattleFilm.Actor) {
        let color: Color = actor.variant == .gilded ? Ink.gold : actor.variant != nil ? Ink.tide : actor.isBoss ? Ink.coal : Ink.essence
        let width = 46 * actor.scale * (0.96 + 0.04 * sin(clock * 3)), frame = CGRect(x: foot.x - width / 2, y: foot.y - width * 0.13, width: width, height: width * 0.28)
        context.fill(Path(ellipseIn: frame), with: .radialGradient(Gradient(colors: [color.opacity(0.5), color.opacity(0.14), .clear]), center: CGPoint(x: frame.midX, y: frame.midY), startRadius: 0, endRadius: width / 2))
    }

    private func paintBar(_ film: BattleFilm, _ i: Int, offset: CGSize) {
        let actor = film.actors[i], (health, shield) = film.health(i, at: time)
        if actor.isBoss { return paintBossBar(film, i, health, shield) }
        let width: CGFloat = actor.isElite && !actor.isHero ? 52 : 36
        let frame = CGRect(x: actor.home.x + offset.width - width / 2, y: max(64, actor.home.y + 9), width: width, height: 4)
        context.fill(Path(roundedRect: frame.insetBy(dx: -1, dy: -1), cornerRadius: 3), with: .color(.black.opacity(0.65)))
        let full = CGRect(x: frame.minX, y: frame.minY, width: max(2, frame.width * max(0, min(1, health))), height: frame.height)
        context.fill(Path(roundedRect: full, cornerRadius: 2), with: .color(actor.isHero ? Ink.tide : Ink.coal))
        if shield > 0.01 { context.fill(Path(roundedRect: CGRect(x: frame.minX, y: frame.minY - 3.5, width: frame.width * min(1, shield), height: 2), cornerRadius: 1), with: .color(.white)) }
    }

    /// A boss has its life across the top, under its name.
    private func paintBossBar(_ film: BattleFilm, _ i: Int, _ health: Double, _ shield: Double) {
        // The last word is the verdict's.
        guard time <= film.length - 0.4 else { return }
        let frame = CGRect(x: 16, y: 54, width: size.width - 32, height: 4)
        context.fill(Path(roundedRect: frame, cornerRadius: 2.5), with: .color(.black.opacity(0.6)))
        context.fill(Path(roundedRect: CGRect(x: frame.minX, y: frame.minY, width: max(3, frame.width * max(0, min(1, health))), height: frame.height), cornerRadius: 2.5),
                     with: .linearGradient(Gradient(colors: [Ink.coal, Color(hex: 0xFFC27A)]), startPoint: frame.origin, endPoint: CGPoint(x: frame.maxX, y: frame.minY)))
        if shield > 0.01 { context.fill(Path(roundedRect: CGRect(x: frame.minX, y: frame.maxY + 2, width: frame.width * min(1, shield), height: 2), cornerRadius: 1), with: .color(.white)) }
    }

    private func paintShots(_ film: BattleFilm) {
        for move in film.moves where move.isRanged && move.isHostile && move.time <= time && time < move.time + BattleFilm.reach {
            let phase = (time - move.time) / BattleFilm.reach, from = film.actors[move.actor].chest
            for target in Set(move.targets) {
                let to = film.actors[target].chest, head = CGPoint(x: from.x + (to.x - from.x) * phase, y: from.y + (to.y - from.y) * phase)
                let tail = CGPoint(x: from.x + (to.x - from.x) * max(0, phase - 0.35), y: from.y + (to.y - from.y) * max(0, phase - 0.35))
                var line = Path()
                line.move(to: tail)
                line.addLine(to: head)
                var light = context
                light.blendMode = .plusLighter
                light.stroke(line, with: .linearGradient(Gradient(colors: [move.element.color.opacity(0), move.element.color]), startPoint: tail, endPoint: head), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                light.fill(Path(ellipseIn: CGRect(x: head.x - 4, y: head.y - 4, width: 8, height: 8)), with: .color(.white))
            }
        }
    }

    /// Effects and numbers follow the one they are about.
    private func paintStrikes(_ film: BattleFilm, _ offsets: [CGSize]) {
        func chest(_ i: Int) -> CGPoint { CGPoint(x: film.actors[i].chest.x + offsets[i].width, y: film.actors[i].chest.y + offsets[i].height) }
        for mercy in film.mercies where mercy.time <= time && time < mercy.time + 0.8 {
            guard let effect = Art.unit("fx/" + mercy.effect) else { continue }
            let count = effect.frames(.play).count
            if let frame = effect.frame(.play, after: time - mercy.time, beat: 0.8 / Double(max(1, count)), loops: false) { context.effect(frame, of: effect, at: chest(mercy.actor), scale: 1, opacity: 0.8) }
        }
        for strike in film.strikes {
            let actor = film.actors[strike.actor]
            guard let effect = Art.unit("fx/hit/" + strike.element.rawValue) else { continue }
            let count = effect.frames(.play).count, beat = 0.34 / Double(max(1, count)), age = time - strike.time
            guard age >= 0, age < 0.34, let frame = effect.frame(.play, after: age, beat: beat, loops: false) else { continue }
            context.effect(frame, of: effect, at: chest(strike.actor), scale: actor.isBoss ? 1.5 : 1, opacity: 0.9)
        }
    }

    private func paintFloaters(_ film: BattleFilm, _ offsets: [CGSize]) {
        for floater in film.floaters where floater.time <= time && time < floater.time + 0.8 {
            let age = time - floater.time, actor = film.actors[floater.actor], pop = 1 + 0.35 * max(0, 1 - age / 0.12)
            let point = CGPoint(x: min(size.width - 24, max(24, actor.home.x + offsets[floater.actor].width + floater.drift)), y: max(78, actor.top - 2) - ease(min(1, age / 0.8)) * 18)
            let text: Text = switch floater.pop {
            case .hit(let amount, let element, let crit): Text(amount).font(crit ? Letters.figure(24) : Letters.figure(17)).foregroundStyle(crit ? Ink.gold : element.color)
            case .heal(let amount): Text(amount).font(Letters.figure(17)).foregroundStyle(Ink.tide)
            case .dodge: Text(tr("Dodged", "Esquive")).font(Letters.figure(14)).foregroundStyle(Ink.ash)
            case .note(let word, let color): Text(word).font(Letters.figure(14)).foregroundStyle(color)
            }
            var layer = context
            layer.opacity = min(1, (0.8 - age) * 4)
            layer.translateBy(x: point.x, y: point.y)
            layer.scaleBy(x: pop, y: pop)
            layer.addFilter(.shadow(color: .black.opacity(0.9), radius: 1.5, y: 1))
            layer.draw(text, at: .zero)
        }
    }

    /// An ultimate has its moment: the name across the stage, and whoever shouts it.
    private func paintCry(_ film: BattleFilm, _ cry: BattleFilm.Move, age: Double) {
        let isHero = cry.actor < film.heroCount, come = ease(min(1, age / 0.16)), go = min(1, (0.95 - age) * 5), y: CGFloat = 88
        var layer = context
        layer.opacity = go
        let band = CGRect(x: 0, y: y - 14, width: size.width, height: 28)
        layer.fill(Path(band), with: .linearGradient(Gradient(colors: isHero ? [cry.element.color.opacity(0.75 * come), .black.opacity(0.25), .clear] : [.clear, .black.opacity(0.25), cry.element.color.opacity(0.75 * come)]), startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: size.width, y: y)))
        let x = isHero ? 24 - (1 - come) * 60 : size.width - 24 + (1 - come) * 60
        layer.addFilter(.shadow(color: .black.opacity(0.7), radius: 2, y: 1))
        layer.draw(Text(cry.name).font(Letters.title(20)).foregroundStyle(.white), at: CGPoint(x: x, y: y), anchor: isHero ? .leading : .trailing)
    }

    private func paintVerdict(_ won: Bool) {
        context.drawLayer { layer in
            layer.addFilter(.shadow(color: (won ? Ink.lantern : Ink.coal).opacity(0.8), radius: 14))
            layer.draw(Text(won ? tr("Victory", "Victoire") : tr("Carried back", "Ramenés au camp")).font(Letters.title(32)).foregroundStyle(won ? Ink.bone : Ink.coal), at: CGPoint(x: size.width / 2, y: 74))
        }
    }

    // MARK: Other rooms

    private func paintRoom(_ room: RoomReport) {
        let heroes = guild.marching, places = BattleFilm.places(heroes.map(\.heroClass.row), mirrored: false), walkIn = min(1, time / 0.6)
        let hurt = room.gains.hurt > 0 && time > 0.8 && time < 1.05
        for (i, hero) in heroes.enumerated().sorted(by: { places[$0.offset].y < places[$1.offset].y }) {
            guard let unit = Art.unit(hero.figure.art) else { continue }
            let foot = CGPoint(x: places[i].x + 10 + 40 * CGFloat(walkIn), y: places[i].y)
            shadow(foot, width: 44)
            guard let frame = walkIn < 1 ? unit.frame(.run, after: clock) : hurt ? unit.frame(.hit, after: time - 0.8, loops: false) : wait(unit, i) else { continue }
            context.draw(frame, of: unit, foot: foot, scale: 1.5, sheen: Sheen.of(hero), clock: clock, flash: hurt ? 0.6 : 0)
            glitter(hero, foot)
        }
        let opened = time > 0.9
        let name: String = switch room.kind {
        case .treasure: opened ? "room/chestOpen" : "room/chest"
        case .trap: "trap/\(room.hazard?.rawValue ?? "physical")"
        case .spring: "room/spring"
        case .shrine: room.gains.boon.flatMap { Boon.byID[$0]?.icon } ?? "altar/light"
        default: "encounter/\(room.encounter ?? "statue")"
        }
        let spot = CGPoint(x: 334, y: StageView.ground)
        if opened, room.kind == .treasure || room.kind == .shrine || room.kind == .spring {
            context.fill(Path(ellipseIn: CGRect(x: spot.x - 90, y: spot.y - 130, width: 180, height: 180)), with: .radialGradient(Gradient(colors: [Ink.lantern.opacity(0.4), .clear]), center: CGPoint(x: spot.x, y: spot.y - 40), startRadius: 0, endRadius: 90))
        }
        shadow(spot, width: 72)
        picture(Art.image(name), CGRect(x: spot.x - 40, y: spot.y - 75, width: 80, height: 80))
        if room.kind == .trap, let hazard = room.hazard, time > 0.75, let effect = Art.unit("fx/hit/" + hazard.rawValue) {
            let count = effect.frames(.play).count, age = time - 0.75
            if age < 0.5, let frame = effect.frame(.play, after: age, beat: 0.5 / Double(max(1, count)), loops: false) {
                for place in places { context.effect(frame, of: effect, at: CGPoint(x: place.x + 50, y: place.y - 34), scale: 1.5) }
            }
        }
        if room.gains.heal > 0, time > 0.8, let effect = Art.unit("fx/heal"), let frame = effect.frame(.play, after: time - 0.8) , time < 2 {
            for place in places { context.effect(frame, of: effect, at: CGPoint(x: place.x + 50, y: place.y - 34), scale: 1) }
        }
    }

    // MARK: Gains

    /// Tokens come in: embers fall from the menu bar to the four, with what they are worth and who burnt them.
    private func paintOffering(_ offering: StageModel.Offering) {
        let age = date.timeIntervalSince(offering.date)
        guard age >= 0, age < StageModel.offeringLength else { return }
        var light = context
        light.blendMode = .plusLighter
        let count = 26 + min(60, Int(log10(Double(max(10, offering.tokens))) * 7))
        for i in 0..<count {
            let seed = Dice.mix(UInt64(i) &* 7919 &+ 13), lean = Double(seed % 1000) / 1000, late = Double(seed / 1000 % 1000) / 1000 * 1.1, wide = Double(seed / 1_000_000 % 1000) / 1000
            let t = (age - late) / 1.1
            guard t > 0, t < 1 else { continue }
            let from = CGPoint(x: size.width / 2 + (lean - 0.5) * 90, y: -6), to = CGPoint(x: 70 + wide * 190, y: StageView.ground - 14 - lean * 26)
            let x = from.x + (to.x - from.x) * t * t, y = from.y + (to.y - from.y) * (0.35 * t + 0.65 * t * t), side: CGFloat = i % 4 == 0 ? 4 : 2.5, shown = min(1, t * 6) * min(1, (1 - t) * 5)
            light.fill(Path(ellipseIn: CGRect(x: x - side * 2, y: y - side * 2, width: side * 4, height: side * 4)), with: .radialGradient(Gradient(colors: [Ink.lantern.opacity(0.55 * shown), .clear]), center: CGPoint(x: x, y: y), startRadius: 0, endRadius: side * 2))
            light.fill(Path(CGRect(x: x - side / 2, y: y - side / 2, width: side, height: side)), with: .color((i % 3 == 0 ? Color.white : Ink.lantern).opacity(shown)))
        }
        let shown = min(1, age * 5) * min(1, (StageModel.offeringLength - age) * 2), rise = 8 * (1 - ease(min(1, age * 3)))
        // Clear of the team while it walks, of both sides while it fights.
        let middle: CGFloat = if case .walk = model.scene { 334 } else { size.width / 2 }
        var words = context
        words.opacity = shown
        words.addFilter(.shadow(color: .black.opacity(0.8), radius: 4, y: 1))
        words.draw(Text("+" + Numbers.short(offering.tokens)).font(Letters.figure(30)).foregroundStyle(Ink.lantern), at: CGPoint(x: middle, y: 78 + rise))
        words.draw(Text(offering.tool).font(Letters.figure(13)).foregroundStyle(Ink.bone), at: CGPoint(x: middle, y: 100 + rise))
    }

    private func paintGains(_ gains: Gains) {
        let shown: Double = switch model.scene {
        case .battle(let film): time - film.length
        case .room: time - 1
        case .walk: 0
        }
        guard shown > 0 else { return }
        var lines: [(String, String, Color)] = []
        if gains.gold > 0 { lines.append(("icon/gold", "+" + Numbers.short(gains.gold), Ink.gold)) }
        if gains.essence > 0 { lines.append(("icon/essence", "+" + Numbers.short(gains.essence), Ink.essence)) }
        if gains.crests > 0 { lines.append(("icon/crest", "+\(gains.crests)", Ink.tide)) }
        for flame in gains.flames { lines.append(("", Flame(rawValue: flame)?.name.text ?? "", Ink.lantern)) }
        if gains.heal > 0 { lines.append(("icon/flask", "+" + Numbers.percent(gains.heal), Ink.tide)) }
        if gains.hurt > 0 { lines.append(("icon/skull", "-" + Numbers.percent(gains.hurt), Ink.coal)) }
        if let boon = gains.boon.flatMap({ Boon.byID[$0] }) { lines.append((boon.icon, boon.name.text, Ink.lantern)) }
        // Side by side, two rows at most.
        let texts = lines.map { context.resolve(Text($0.1).font(Letters.display).foregroundStyle($0.2)) }
        let widths = zip(lines, texts).map { line, text in text.measure(in: CGSize(width: 200, height: 30)).width + (line.0.isEmpty ? 0 : 22) + 18 }
        let row = lines.count > 3 ? (lines.count + 1) / 2 : widths.reduce(0, +) > 200 ? max(1, lines.count - 1) : max(1, lines.count)
        for (i, line) in lines.enumerated() where shown > Double(i) * 0.12 {
            let first = i / row * row, mates = widths[first..<min(first + row, widths.count)], whole = mates.reduce(0, +) + CGFloat(mates.count - 1) * 5
            let rise = ease(min(1, (shown - Double(i) * 0.12) * 4)), y = 112 - CGFloat(i / row) * 25 + (1 - rise) * 10
            var layer = context
            layer.opacity = rise
            let text = texts[i], hasIcon = !line.0.isEmpty, full = widths[i] - 18
            let x = min(size.width - 8 - whole, 334 - whole / 2) + widths[first..<i].reduce(0, +) + CGFloat(i - first) * 5 + 9
            layer.fill(Path(roundedRect: CGRect(x: x - 9, y: y - 11, width: full + 18, height: 22), cornerRadius: 11), with: .color(.black.opacity(0.55)))
            if hasIcon { picture(Art.image(line.0), CGRect(x: x, y: y - 8, width: 16, height: 16), opacity: rise) }
            layer.draw(text, at: CGPoint(x: x + (hasIcon ? 22 : 0), y: y), anchor: .leading)
        }
        let ground = StageView.ground + 6
        for (i, item) in gains.items.prefix(4).enumerated() where shown > 0.25 + Double(i) * 0.18 {
            let age = shown - 0.25 - Double(i) * 0.18, fall = min(1, age * 3), bounce = abs(sin(min(age, 1) * .pi * 2)) * 14 * max(0, 1 - age)
            let middle = CGFloat(min(4, gains.items.count) - 1) / 2, x = 334 + (CGFloat(i) - middle) * 42, y = ground - CGFloat(bounce) - CGFloat(1 - fall) * 40
            var beam = context
            beam.blendMode = .plusLighter
            let height: CGFloat = [26, 40, 70, 105, 150, 150][item.rarity.rawValue]
            beam.fill(Path(CGRect(x: x - 10, y: ground - height, width: 20, height: height)), with: .linearGradient(Gradient(colors: [.clear, item.rarity.color.opacity(0.7 * fall)]), startPoint: CGPoint(x: 0, y: ground - height), endPoint: CGPoint(x: 0, y: ground)))
            picture(Art.image(item.icon), CGRect(x: x - 16, y: y - 30, width: 32, height: 32))
        }
    }
}
