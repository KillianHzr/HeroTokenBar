import HeroRules
import SwiftUI

/// The team where it is: a painted place, the ground it stands on, and whoever it fights.
struct StageView: View {
    let store: AccountStore
    let model: StageModel
    /// A fixed moment, for pictures.
    var frozen: Date?

    static let size = CGSize(width: 440, height: 208)
    /// Where things are set down.
    static let ground: CGFloat = 158

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 24, paused: frozen != nil)) { timeline in
            Canvas(opaque: true, rendersAsynchronously: false) { context, _ in
                var painter = StagePainter(context: context, account: store.account, model: model, date: frozen ?? timeline.date)
                painter.paint()
            } symbols: {
                ForEach(EffectKind.allCases, id: \.self) { kind in
                    Image(systemName: kind.symbol).font(.system(size: 5.5, weight: .black)).foregroundStyle(kind.isBuff ? Color(hex: 0xBFEFFF) : Color(hex: 0xFFD2B0)).tag("effect.\(kind.rawValue)")
                }
            }
        }
        .frame(width: StageView.size.width, height: StageView.size.height)
        .clipped()
        .accessibilityElement()
        .accessibilityLabel(label)
    }

    private var label: String {
        switch model.scene {
        case .walk: model.isMoving ? tr("The team is on its way", "L'équipe est en route") : tr("The team waits for your next prompt", "L'équipe attend ton prochain prompt")
        case .battle(let film, _, _): film.won ? tr("The team wins a battle", "L'équipe gagne un combat") : tr("The team fights", "L'équipe se bat")
        }
    }
}

@MainActor
struct StagePainter {
    var context: GraphicsContext
    let account: Account
    let model: StageModel
    let date: Date

    private var time: Double { date.timeIntervalSince(model.start) }
    private var clock: Double { date.timeIntervalSinceReferenceDate }
    private let size = StageView.size

    /// The place: the one of the battle, or the campaign's chapter.
    private var place: Place {
        switch model.scene {
        case .battle(_, let venue, _):
            if venue.hasPrefix("dungeon.") || venue == "keep" { return .infernal }
            if venue == "colossus" { return .frozen }
            if venue == "tower" { return .vaults }
            if venue.hasPrefix("trial.") { return Place.of(faction: String(venue.dropFirst(6))) }
            if venue == "arena" { return .court }
            return Place.of(chapter: account.frontier.number)
        case .walk: return Place.of(chapter: account.frontier.number)
        }
    }

    mutating func paint() {
        paintPlace()
        switch model.scene {
        case .walk: paintWalk()
        case .battle(let film, _, let loot): paintBattle(film, loot: loot)
        }
        if let offering = model.offering { paintOffering(offering) }
    }

    // MARK: The place

    /// How fast the place goes by, for each point walked.
    static let drift = 0.16

    /// The camera is held by hand: the place sways a few points, slowly, even while the team waits.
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
        let place = place, area = Path(CGRect(origin: .zero, size: size)), walked = model.distance(at: date), sway = StagePainter.sway(clock)
        context.fill(area, with: .color(place.deep))
        if let scene = Art.scene(place.scene) {
            let height = size.height * 1.45, width = CGFloat(scene.width) / CGFloat(scene.height) * height, top = (size.height - height) * 0.35
            for panel in StagePainter.panels(walked: walked - sway.width / StagePainter.drift, width: width) {
                var layer = context
                layer.translateBy(x: panel.isMirrored ? panel.x + width : panel.x, y: top + sway.height)
                if panel.isMirrored { layer.scaleBy(x: -1, y: 1) }
                layer.draw(Image(decorative: scene, scale: 1), in: CGRect(x: -0.5, y: 0, width: width + 1, height: height))
            }
        }
        context.fill(area, with: .linearGradient(Gradient(stops: [
            .init(color: place.deep.opacity(0.6), location: 0), .init(color: place.deep.opacity(0.1), location: 0.32), .init(color: place.deep.opacity(0.3), location: 0.46),
            .init(color: place.deep.opacity(0.92), location: 0.72), .init(color: place.deep, location: 1),
        ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        let flicker = 1 + 0.03 * sin(clock * 6.1) + 0.02 * sin(clock * 11.7)
        var pool = context
        pool.blendMode = .plusLighter
        pool.translateBy(x: size.width / 2, y: StageView.ground - 2)
        pool.scaleBy(x: 1, y: 0.2)
        pool.fill(Path(ellipseIn: CGRect(x: -230, y: -230, width: 460, height: 460)), with: .radialGradient(Gradient(colors: [place.light.opacity(0.3), place.light.opacity(0.09), .clear]), center: .zero, startRadius: 0, endRadius: 225 * flicker))
        for i in 0..<26 {
            let seed = Dice.mix(UInt64(i) &* 7919), depth = 0.4 + Double(seed % 100) / 100
            let x = (Double(seed / 100 % 520) - walked * depth * 1.6 + sin(clock * 0.35 + Double(i)) * 10 + sway.width * (1 + depth)).truncatingRemainder(dividingBy: 520)
            let y = 40 + Double(seed / 52_000 % 140) + sin(clock * 0.5 * depth + Double(i) * 2) * 8 + sway.height * (1 + depth)
            let side = 1 + depth
            context.fill(Path(ellipseIn: CGRect(x: (x < 0 ? x + 520 : x) - 40, y: y, width: side, height: side)), with: .color(place.light.opacity(0.16 + 0.3 * depth * (0.5 + 0.5 * sin(clock * 1.3 + Double(i) * 3)))))
        }
    }

    // MARK: People

    private func shadow(_ foot: CGPoint, width: CGFloat) {
        context.fill(Path(ellipseIn: CGRect(x: foot.x - width / 2, y: foot.y - width * 0.09, width: width, height: width * 0.2)), with: .color(.black.opacity(0.5)))
    }

    /// The campaign team walks while tokens come, and waits by the lantern otherwise.
    private func paintWalk() {
        let team = account.team(.campaign(.first))
        for (i, hero) in team.enumerated().reversed() {
            guard let unit = Art.unit("u/\(hero.kind)") else { continue }
            let foot = CGPoint(x: 230 - CGFloat(i / 2) * 58 - CGFloat(i % 2) * 22, y: StageView.ground + (i % 2 == 0 ? -6 : 10))
            shadow(foot, width: 40)
            let frame = model.isMoving ? unit.frame(.run, after: clock + Double(i) * 0.21) : unit.frame(.stand, after: clock + Double(i) * 0.37)
            if let frame { context.draw(frame, of: unit, foot: foot, scale: 1.3, clock: clock) }
        }
    }

    // MARK: Battles

    private mutating func paintBattle(_ film: BattleFilm, loot: Loot) {
        let t = time, wave = film.wave(at: t), step = film.step(at: t)
        let visible = film.actors.indices.filter { film.actors[$0].isHero || film.actors[$0].wave == wave }
        for i in visible.sorted(by: { film.actors[$0].home.y < film.actors[$1].home.y }) {
            let actor = film.actors[i]
            guard let unit = actor.unit else { continue }
            var foot = actor.home
            let down = film.isDown(i, at: t)
            // The one acting steps toward its target and strikes; those struck flinch.
            var pose = Unit.Pose.stand, phase = 0.0, flash = 0.0
            if let step, !step.isSkipped, step.actor == i, step.skill != nil {
                phase = (t - step.time) / film.beat
                pose = .attack
                if let target = step.targets.first, target < film.actors.count, target != i, film.actors[target].isHero != actor.isHero, !(step.skill?.aim == .enemies) {
                    let go = sin(min(1, phase) * .pi) * 0.45
                    foot.x += (film.actors[target].home.x - actor.home.x) * go
                }
            } else if let step, step.targets.contains(i), !step.isSkipped, (t - step.time) > film.beat * 0.4, (t - step.time) < film.beat * 0.8, film.actors[step.actor].isHero != actor.isHero {
                pose = .hit
                flash = 0.5
            }
            shadow(foot, width: max(30, unit.bounds.width * 0.8) * actor.scale * 0.7)
            if down {
                if let fall = film.falls[i], t - fall < 0.6, let frame = unit.frame(.death, after: t - fall, beat: 0.05, loops: false) {
                    context.draw(frame, of: unit, foot: foot, scale: actor.scale, flipped: !actor.isHero, clock: clock)
                } else if actor.isHero, let frame = unit.frames(.stand).first {
                    context.draw(frame, of: unit, foot: foot, scale: actor.scale, opacity: 0.2, sheen: .shadow)
                }
                continue
            }
            let frame: Unit.Frame? = switch pose {
            case .attack: unit.frame(.attack, after: phase * film.beat, beat: film.beat / Double(max(1, unit.frames(.attack).count)), loops: false)
            case .hit: unit.frame(.hit, after: 0, loops: false)
            default: unit.frame(.stand, after: clock + Double(i) * 0.37)
            }
            if let frame { context.draw(frame, of: unit, foot: foot, scale: actor.scale, flipped: !actor.isHero, clock: clock, flash: flash) }
            paintBar(film, i, foot: foot, at: t)
        }
        if let step, let skill = step.skill, skill.kind == .active, step.actor < film.actors.count { paintSkillName(skill, hero: film.actors[step.actor].isHero, age: t - step.time, beat: film.beat) }
        paintFloaters(film, at: t)
        if film.waves.count > 1 || wave > 0 {
            context.draw(Text(tr("Wave \(wave + 1)/\(max(film.waves.count, wave + 1))", "Vague \(wave + 1)/\(max(film.waves.count, wave + 1))")).font(Letters.figure(13)).foregroundStyle(Ink.bone.opacity(0.8)), at: CGPoint(x: size.width - 12, y: 14), anchor: .trailing)
        }
        if t > film.length - 1.5 { paintVerdict(film, loot: loot) }
    }

    /// Over each fighter: its life, and its effects as small icons above it, blue frames for help, orange for harm.
    private func paintBar(_ film: BattleFilm, _ i: Int, foot: CGPoint, at t: Double) {
        let actor = film.actors[i], width: CGFloat = actor.isBoss ? 64 : 30, share = film.share(i, at: t)
        let frame = CGRect(x: foot.x - width / 2, y: max(64, actor.top - 8), width: width, height: 4)
        context.fill(Path(roundedRect: frame.insetBy(dx: -1, dy: -1), cornerRadius: 2), with: .color(.black.opacity(0.75)))
        context.fill(Path(roundedRect: CGRect(x: frame.minX, y: frame.minY, width: max(2, frame.width * max(0, min(1, share))), height: frame.height), cornerRadius: 1.5),
                     with: .color(actor.isHero ? Ink.tide : Ink.coal))
        let worn = film.wearing(i, at: t)
        for (k, kind) in worn.prefix(Int(width / 9)).enumerated() {
            let cell = CGRect(x: frame.minX + CGFloat(k) * 9, y: frame.minY - 10, width: 8, height: 8)
            context.fill(Path(roundedRect: cell, cornerRadius: 1.5), with: .color(.black.opacity(0.85)))
            context.stroke(Path(roundedRect: cell, cornerRadius: 1.5), with: .color(kind.isBuff ? Ink.tide : Ink.coal), lineWidth: 0.9)
            if let symbol = context.resolveSymbol(id: "effect.\(kind.rawValue)") { context.draw(symbol, at: CGPoint(x: cell.midX, y: cell.midY)) }
        }
    }

    private func paintSkillName(_ skill: SkillData, hero: Bool, age: Double, beat: Double) {
        let shown = min(1, age / 0.1) * min(1, (beat * 1.4 - age) * 5)
        guard shown > 0 else { return }
        var layer = context
        layer.opacity = shown
        layer.addFilter(.shadow(color: .black.opacity(0.85), radius: 2, y: 1))
        layer.draw(Text(skill.name.text).font(Letters.title(16)).foregroundStyle(hero ? Ink.bone : Ink.coal), at: CGPoint(x: hero ? 14 : size.width - 14, y: size.height - 13), anchor: hero ? .leading : .trailing)
    }

    private func paintFloaters(_ film: BattleFilm, at t: Double) {
        var rows: [Int: Int] = [:]
        for floater in film.floaters where floater.time <= t && t < floater.time + 0.8 {
            let age = t - floater.time, actor = film.actors[floater.actor]
            // Above the bar and its effects, each at the same time on its own row: never over them, never over each other.
            let row = rows[floater.actor, default: 0]
            rows[floater.actor] = row + 1
            let bar = max(64, actor.top - 8)
            let point = CGPoint(x: min(size.width - 40, max(40, actor.home.x)), y: max(10, bar - 22 - CGFloat(row) * 16 - CGFloat(age / 0.8) * 8))
            var layer = context
            layer.opacity = min(1, (0.8 - age) * 4)
            layer.addFilter(.shadow(color: .black.opacity(0.9), radius: 1.5, y: 1))
            layer.draw(Text(floater.text).font(Kit.figure(floater.isBig ? 15 : 12.5)).foregroundStyle(floater.color), at: point)
        }
    }

    private func paintVerdict(_ film: BattleFilm, loot: Loot) {
        let isColossus = film.actors.contains { $0.maxHealth >= 1e11 }
        let title = isColossus ? tr("Damage dealt", "Dégâts infligés") : film.won ? tr("Victory", "Victoire") : tr("Defeat", "Défaite")
        let gold = loot.items[Item.gold.id] ?? 0
        let line = isColossus ? Numbers.short(film.dealt)
            : [loot.xp > 0 ? "XP +\(Numbers.short(loot.xp))" : nil, gold > 0 ? "\(tr("Gold", "Or")) +\(Numbers.short(gold))" : nil,
               loot.pieces.isEmpty ? nil : tr("\(loot.pieces.count) gear", "\(loot.pieces.count) équipement\(loot.pieces.count > 1 ? "s" : "")")].compactMap { $0 }.joined(separator: "   ")
        let band = CGRect(x: size.width / 2 - 120, y: 6, width: 240, height: line.isEmpty ? 30 : 50)
        context.fill(Path(roundedRect: band, cornerRadius: 12), with: .color(.black.opacity(0.72)))
        let tone = film.won || isColossus ? Kit.better : Kit.worse
        context.draw(Text(title).font(Kit.title(18)).foregroundStyle(tone), at: CGPoint(x: size.width / 2, y: band.minY + 16))
        if !line.isEmpty { context.draw(Text(line).font(Kit.figure(13)).foregroundStyle(Ink.bone.opacity(0.85)), at: CGPoint(x: size.width / 2, y: band.minY + 36)) }
    }

    // MARK: Tokens

    /// Tokens come in: embers fall from the menu bar to the team, with what they are worth and who burnt them.
    private func paintOffering(_ offering: StageModel.Offering) {
        let age = date.timeIntervalSince(offering.date)
        guard age >= 0, age < StageModel.offeringLength else { return }
        var light = context
        light.blendMode = .plusLighter
        let count = 26 + min(60, Int(log10(Double(max(10, offering.tokens))) * 7))
        for i in 0..<count {
            let seed = Dice.mix(UInt64(i) &* 7919 &+ 13), lean = Double(seed % 1000) / 1000, late = Double(seed / 1000 % 1000) / 1000 * 1.1, wide = Double(seed / 1_000_000 % 1000) / 1000
            let p = (age - late) / 1.1
            guard p > 0, p < 1 else { continue }
            let from = CGPoint(x: size.width / 2 + (lean - 0.5) * 90, y: -6), to = CGPoint(x: 70 + wide * 190, y: StageView.ground - 14 - lean * 26)
            let x = from.x + (to.x - from.x) * p * p, y = from.y + (to.y - from.y) * (0.35 * p + 0.65 * p * p), side: CGFloat = i % 4 == 0 ? 4 : 2.5, shown = min(1, p * 6) * min(1, (1 - p) * 5)
            light.fill(Path(ellipseIn: CGRect(x: x - side * 2, y: y - side * 2, width: side * 4, height: side * 4)), with: .radialGradient(Gradient(colors: [Ink.lantern.opacity(0.55 * shown), .clear]), center: CGPoint(x: x, y: y), startRadius: 0, endRadius: side * 2))
            light.fill(Path(CGRect(x: x - side / 2, y: y - side / 2, width: side, height: side)), with: .color((i % 3 == 0 ? Color.white : Ink.lantern).opacity(shown)))
        }
        let shown = min(1, age * 5) * min(1, (StageModel.offeringLength - age) * 2), rise = 8 * (1 - min(1, age * 3))
        var words = context
        words.opacity = shown
        words.addFilter(.shadow(color: .black.opacity(0.8), radius: 4, y: 1))
        words.draw(Text("+" + Numbers.short(offering.tokens)).font(Letters.figure(30)).foregroundStyle(Ink.lantern), at: CGPoint(x: 334, y: 78 + rise))
        words.draw(Text(offering.tool).font(Letters.figure(13)).foregroundStyle(Ink.bone), at: CGPoint(x: 334, y: 100 + rise))
    }
}
