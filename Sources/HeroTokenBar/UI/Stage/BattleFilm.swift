import SwiftUI

/// A battle turned into something to watch: who moves, who is hit, what flies, at any moment.
@MainActor
final class BattleFilm {
    struct Actor {
        let unit: Unit?
        let sheen: Sheen
        let variant: Variant?
        let isHero: Bool
        let isBoss: Bool
        let isElite: Bool
        let home: CGPoint
        let scale: CGFloat

        /// Where the middle of the body is, and its top.
        var chest: CGPoint { CGPoint(x: home.x, y: home.y - (unit.map { $0.size.height - Unit.ground - $0.bounds.midY } ?? 22) * scale) }
        var top: CGFloat { home.y - (unit.map { $0.size.height - Unit.ground - $0.bounds.minY } ?? 44) * scale }
    }

    struct Mark {
        let time: Double
        let health: Double
        let shield: Double
    }

    enum Pop { case hit(String, Element, crit: Bool), heal(String), dodge, note(String, Color) }

    struct Floater {
        let time: Double
        let actor: Int
        let pop: Pop
        let drift: CGFloat
    }

    struct Move {
        let time: Double
        let actor: Int
        let targets: [Int]
        let element: Element
        let isRanged: Bool
        let isUltimate: Bool
        let isHostile: Bool
        let name: String
    }

    let record: BattleRecord
    let actors: [Actor]
    let heroCount: Int
    private(set) var marks: [[Mark]]
    private(set) var falls: [Double?]
    private(set) var rises: [Double?]
    private(set) var floaters: [Floater] = []
    private(set) var moves: [Move] = []
    private(set) var strikes: [(time: Double, actor: Int, element: Element)] = []
    /// What helps: a healing, a barrier, someone back on their feet.
    private(set) var mercies: [(time: Double, actor: Int, effect: String)] = []
    /// Seconds, as shown.
    let length: Double
    let won: Bool
    /// Battle milliseconds in a second of film.
    let speed: Double

    /// The blow lands this long after the move is decided.
    nonisolated static let reach = 0.14

    /// How an attack is played: so that its blow lands on time, and that it is over soon enough for the next.
    struct Gesture {
        let start: Double
        let beat: Double
        let blow: Double
        let end: Double

        init(_ unit: Unit?, landing: Double) {
            let count = max(1, unit?.frames(.attack).count ?? 8), at = min(count - 1, unit?.blow ?? 4)
            beat = min(0.05, 0.95 / Double(count))
            blow = landing
            start = landing - Double(at) * beat
            end = start + Double(count) * beat
        }
    }

    init(_ record: BattleRecord) {
        self.record = record
        let outcome = Battle.run(record.setup)
        let count = record.setup.heroes.count
        heroCount = count
        won = outcome.won
        speed = max(1350, Double(outcome.duration) / 17)
        length = Double(outcome.duration) / speed + 0.5
        let everyone = record.setup.heroes + record.setup.foes
        marks = everyone.map { [Mark(time: 0, health: $0.maxHealth > 0 ? $0.health / $0.maxHealth : 0, shield: 0)] }
        falls = everyone.map { $0.isDown ? -10 : nil }
        rises = everyone.map { _ in nil }
        let homes = BattleFilm.places(record.setup.heroes.map(\.row), mirrored: false) + BattleFilm.places(record.setup.foes.map(\.row), mirrored: true)
        actors = zip(everyone, homes).enumerated().map { i, pair in
            let (fighter, home) = pair
            let (name, sheen): (String, Sheen) = switch fighter.face {
            case .hero(let id): BattleFilm.heroes[id].map { ($0.figure.art, Sheen.of($0)) } ?? ("", .plain)
            case .monster(let id): ("monster/\(id)", Sheen.of(fighter.variant, id))
            // A rival nobody here has summoned yet is only a shape: no face is given away.
            case .rival(let id): ("hero/\(id)", BattleFilm.heroes.values.contains { $0.cast == id } ? .plain : .dusk)
            }
            let unit = Art.unit(name)
            // Big enough for a boss, whole pixels on a dense screen.
            let tall = unit?.bounds.height ?? 44
            let most: CGFloat = fighter.isBoss ? 3 : fighter.isElite && i >= count ? 2 : 1.5
            let scale = [3, 2.5, 2].first { $0 <= most && tall * $0 <= 126 } ?? 1.5
            return Actor(unit: unit, sheen: sheen, variant: fighter.variant, isHero: i < count, isBoss: fighter.isBoss, isElite: fighter.isElite,
                         home: fighter.isBoss ? CGPoint(x: 338, y: StageView.ground) : home, scale: scale)
        }
        var drift = 0
        var lastStrike: [Int: Double] = [:]
        // Small mercies add up until they are worth a word.
        var heals: [Int: Double] = [:]
        var lastMercy: [String: Double] = [:]
        // Blows that land together are read together.
        var tallies = [Blows](repeating: Blows(), count: everyone.count)
        for beat in outcome.beats {
            let time = Double(beat.time) / speed
            func mark(_ i: Int, _ delay: Double = BattleFilm.reach) { marks[i].append(Mark(time: time + delay, health: beat.health, shield: beat.shield)) }
            func float(_ i: Int, _ pop: Pop) {
                drift += 1
                floaters.append(Floater(time: time + BattleFilm.reach, actor: i, pop: pop, drift: CGFloat(drift * 17 % 26) - 13))
            }
            func help(_ i: Int, _ effect: String) {
                guard time - (lastMercy["\(i)\(effect)"] ?? -9) > 1.5 else { return }
                lastMercy["\(i)\(effect)"] = time
                mercies.append((time + BattleFilm.reach, i, effect))
            }
            switch beat.kind {
            case .act(let i, let id, let targets):
                guard let slot = everyone[i].kit.firstIndex(where: { $0.id == id }) else { continue }
                let skill = everyone[i].kit[slot]
                moves.append(Move(time: time, actor: i, targets: targets, element: skill.element, isRanged: skill.isRanged, isUltimate: slot == 3,
                                  isHostile: skill.target.isHostile, name: skill.name.text))
            case .hit(let i, _, let amount, let element, let crit):
                mark(i)
                // One burst at a time on the same body.
                if time - (lastStrike[i] ?? -1) > 0.22 {
                    lastStrike[i] = time
                    strikes.append((time + BattleFilm.reach, i, element))
                }
                tallies[i].add(amount, element, crit, at: time)
                if let sum = tallies[i].close(at: time, floaters: &floaters, actor: i) { drift += sum }
            case .heal(let i, let amount):
                mark(i)
                heals[i, default: 0] += amount
                if heals[i]! > everyone[i].maxHealth * 0.12 {
                    float(i, .heal("+" + Numbers.short(heals[i]!)))
                    help(i, "heal")
                    heals[i] = 0
                }
            case .barrier(let i, _):
                mark(i)
                help(i, "guard")
            case .dodge(let i): float(i, .dodge)
            case .fall(let i):
                mark(i)
                falls[i] = time + BattleFilm.reach
            case .rise(let i):
                mark(i)
                rises[i] = time + BattleFilm.reach
                help(i, "rise")
            case .flask(let i): float(i, .note(tr("Potion", "Potion"), Ink.tide))
            case .rage(let i): float(i, .note(tr("Enraged!", "Furie !"), Ink.coal))
            case .gain(let i, let condition) where condition.isDisabling: float(i, .note(condition.name.text, condition.element.color))
            case .gain, .lose: break
            }
        }
    }

    /// The blows one fighter takes in a short while, added up into a single number.
    private struct Blows {
        static let window = 0.55
        var index: Int?
        var start = -1.0
        var total = 0.0
        var element = Element.physical
        var strongest = 0.0
        var crit = false

        mutating func add(_ amount: Double, _ element: Element, _ crit: Bool, at time: Double) {
            if time - start > Blows.window { self = Blows(start: time) }
            total += amount
            self.crit = self.crit || crit
            if amount > strongest {
                strongest = amount
                self.element = element
            }
        }

        /// Writes the sum, over the number already shown for these blows.
        mutating func close(at time: Double, floaters: inout [Floater], actor: Int) -> Int? {
            let pop = Pop.hit(Numbers.short(total), element, crit: crit)
            if let index {
                floaters[index] = Floater(time: floaters[index].time, actor: actor, pop: pop, drift: floaters[index].drift)
                return nil
            }
            index = floaters.count
            floaters.append(Floater(time: start + BattleFilm.reach, actor: actor, pop: pop, drift: CGFloat(floaters.count * 17 % 30) - 15))
            return 1
        }
    }

    /// The heroes by id, set before a film is made: a battle only knows their names.
    static var heroes: [String: Hero] = [:]

    /// Where each one stands, feet on the ground: the front rank, a step, then those behind, none hiding another.
    static func places(_ rows: [Row], mirrored: Bool) -> [CGPoint] {
        let heights: [CGFloat] = [150, 170, 138, 162, 144]
        let front = rows.contains(.front) ? rows.filter { $0 == .front }.count : rows.count
        let gap: CGFloat = rows.count > 4 ? 36 : 43
        var ahead = 0, behind = front
        return rows.map { row in
            let isAhead = row == .front || front == rows.count
            let rank = isAhead ? ahead : behind
            if isAhead { ahead += 1 } else { behind += 1 }
            let x = max(26, 182 - CGFloat(rank) * gap - (isAhead ? 0 : 8))
            return CGPoint(x: mirrored ? StageView.size.width - x : x, y: heights[rank % heights.count])
        }
    }

    func health(_ i: Int, at time: Double) -> (Double, Double) {
        var last = marks[i][0]
        for mark in marks[i] {
            if mark.time > time { break }
            last = mark
        }
        return (last.health, last.shield)
    }

    func isDown(_ i: Int, at time: Double) -> Double? {
        guard let fall = falls[i], fall <= time else { return nil }
        if let rise = rises[i], rise > fall, rise <= time { return nil }
        return time - fall
    }
}
