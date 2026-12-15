import HeroRules
import SwiftUI

/// A battle of the rules turned into something to watch: turn after turn, who strikes, who is hit, what they wear.
@MainActor
final class BattleFilm {
    struct Actor {
        let face: String
        let unit: Unit?
        let isHero: Bool
        let isBoss: Bool
        let affinity: Affinity
        let level: Int
        let maxHealth: Double
        /// The wave the foe belongs to; heroes are -1.
        let wave: Int
        let home: CGPoint
        let scale: CGFloat

        var chest: CGPoint { CGPoint(x: home.x, y: home.y - (unit.map { $0.size.height - Unit.ground - $0.bounds.midY } ?? 22) * scale) }
        var top: CGFloat { home.y - (unit.map { $0.size.height - Unit.ground - $0.bounds.minY } ?? 44) * scale }
    }

    /// One turn as it is shown.
    struct Step {
        let time: Double
        let actor: Int
        let skill: SkillData?
        let targets: [Int]
        let isSkipped: Bool
        /// What happens on the targets once the blow lands, in order.
        var effects: [Beat.Kind]
    }

    struct Floater {
        let time: Double
        let actor: Int
        let text: String
        let color: Color
        let isBig: Bool
    }

    let actors: [Actor]
    let heroCount: Int
    private(set) var steps: [Step] = []
    private(set) var floaters: [Floater] = []
    /// Health share of each actor over time.
    private(set) var health: [[(time: Double, share: Double)]]
    /// Effects worn, over time.
    private(set) var worn: [[(time: Double, effects: [EffectKind])]]
    private(set) var falls: [Double?]
    /// When each wave comes in.
    private(set) var waves: [Double] = []
    let won: Bool
    let length: Double
    /// Seconds a turn lasts.
    let beat: Double
    /// The colossus counts the damage; nothing falls.
    let dealt: Double

    static let size = StageView.size

    init(_ fought: Play.Fought) {
        let setup = fought.setup, outcome = fought.outcome
        var actors: [Actor] = []
        func place(_ i: Int, of n: Int, hero: Bool, boss: Bool) -> CGPoint {
            let rows: [CGFloat] = [StageView.ground - 6, StageView.ground + 10]
            if boss { return CGPoint(x: hero ? 110 : 372, y: StageView.ground + 4) }
            // Evenly apart, front and back rows in turn: neighbours never share a row, bars never meet.
            let row = rows[i % 2]
            let x: CGFloat = hero ? 186 - CGFloat(i) * 36 : 256 + CGFloat(i) * 40
            _ = n
            return CGPoint(x: x, y: row)
        }
        for (i, hero) in setup.heroes.enumerated() {
            actors.append(Actor(face: hero.face, unit: Art.unit("u/\(hero.face)"), isHero: true, isBoss: false, affinity: hero.affinity, level: hero.level, maxHealth: hero.stats[.health], wave: -1,
                                home: place(i, of: setup.heroes.count, hero: true, boss: false), scale: 1.25))
        }
        for (w, wave) in setup.waves.enumerated() {
            for (i, foe) in wave.enumerated() {
                actors.append(Actor(face: foe.face, unit: Art.unit("u/\(foe.face)"), isHero: false, isBoss: foe.isBoss, affinity: foe.affinity, level: foe.level, maxHealth: foe.stats[.health], wave: w,
                                    home: place(i, of: wave.count, hero: false, boss: foe.isBoss && wave.count == 1), scale: foe.isBoss ? 1.9 : 1.25))
            }
        }
        self.actors = actors
        heroCount = setup.heroes.count
        won = outcome.won
        dealt = outcome.dealt.reduce(0, +)
        let turns = max(1, outcome.beats.filter { $0.kind == .turn }.count)
        beat = max(0.22, min(0.8, 36 / Double(turns)))
        health = actors.map { [(0, $0.maxHealth >= 1e11 ? 1 : 1)] }
        worn = actors.map { _ in [(0, [])] }
        falls = actors.map { _ in nil }
        let skills = Dictionary((setup.heroes + setup.waves.flatMap { $0 }).flatMap(\.skills).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var time = 0.4, current: Step?, effects: [Int: [EffectKind]] = [:], hp = actors.map(\.maxHealth)
        var steps: [Step] = [], floaters: [Floater] = [], health = self.health, worn = self.worn, falls = self.falls, waves: [Double] = []
        func close() {
            if let step = current { steps.append(step) }
            current = nil
        }
        for beat in outcome.beats {
            switch beat.kind {
            case .wave:
                close()
                waves.append(time)
                time += 0.6
            case .turn:
                close()
                current = Step(time: time, actor: beat.actor, skill: nil, targets: [], isSkipped: false, effects: [])
                time += self.beat
            case .skipped:
                if let step = current { current = Step(time: step.time, actor: step.actor, skill: nil, targets: [], isSkipped: true, effects: []) }
            case .skill(let id, let targets):
                if let step = current, step.skill == nil { current = Step(time: step.time, actor: step.actor, skill: skills[id], targets: targets, isSkipped: false, effects: []) }
            default:
                let at = (current?.time ?? time) + self.beat * 0.45
                current?.effects.append(beat.kind)
                switch beat.kind {
                case .damage(let t, let amount, let critical, let edge) where t < actors.count:
                    hp[t] = max(0, hp[t] - amount)
                    health[t].append((at, actors[t].maxHealth >= 1e11 ? 1 : hp[t] / max(1, actors[t].maxHealth)))
                    let color: Color = critical ? Ink.gold : edge == .strong ? Ink.coal : edge == .weak ? Ink.ash : Ink.bone
                    floaters.append(Floater(time: at, actor: t, text: Numbers.short(amount) + (critical ? "!" : ""), color: color, isBig: critical))
                case .heal(let t, let amount) where t < actors.count:
                    hp[t] = min(actors[t].maxHealth, hp[t] + amount)
                    health[t].append((at, hp[t] / max(1, actors[t].maxHealth)))
                    floaters.append(Floater(time: at, actor: t, text: "+" + Numbers.short(amount), color: Ink.tide, isBig: false))
                case .effect(let t, let kind, _) where t < actors.count:
                    effects[t, default: []].append(kind)
                    worn[t].append((at, Array(Set(effects[t] ?? [])).sorted { $0.rawValue < $1.rawValue }))
                    if !kind.isBuff { floaters.append(Floater(time: at, actor: t, text: kind.name.text, color: Ink.coal, isBig: false)) }
                case .removed(let t, let kind) where t < actors.count:
                    effects[t]?.removeAll { $0 == kind }
                    worn[t].append((at, Array(Set(effects[t] ?? [])).sorted { $0.rawValue < $1.rawValue }))
                case .resisted(let t, _) where t < actors.count:
                    floaters.append(Floater(time: at, actor: t, text: tr("Resisted", "Résisté"), color: Ink.ash, isBig: false))
                case .falls(let t) where t < actors.count:
                    falls[t] = at
                    effects[t] = []
                    worn[t].append((at, []))
                case .revived(let t) where t < actors.count:
                    falls[t] = nil
                    hp[t] = actors[t].maxHealth * 0.3
                    health[t].append((at, 0.3))
                default: break
                }
            }
        }
        close()
        self.steps = steps
        self.floaters = floaters
        self.health = health
        self.worn = worn
        self.falls = falls
        self.waves = waves
        length = time + 1.6
    }

    func share(_ i: Int, at t: Double) -> Double { health[i].last { $0.time <= t }?.share ?? 1 }
    func wearing(_ i: Int, at t: Double) -> [EffectKind] { worn[i].last { $0.time <= t }?.effects ?? [] }
    func isDown(_ i: Int, at t: Double) -> Bool { falls[i].map { $0 <= t } ?? false }

    /// The wave on the field at this moment.
    func wave(at t: Double) -> Int { max(0, (waves.lastIndex { $0 <= t } ?? 0)) }

    func step(at t: Double) -> Step? { steps.last { $0.time <= t && t < $0.time + beat } }
}
