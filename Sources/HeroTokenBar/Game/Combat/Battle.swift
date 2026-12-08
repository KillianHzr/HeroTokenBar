import Foundation

/// Whose face a fighter shows.
enum Face: Sendable, Equatable {
    case hero(String)
    case monster(String)
    /// Someone of the cast, in another guild.
    case rival(String)
}

/// One fighter going into a battle: all the battle reads, nothing of the save.
struct Fighter: Sendable {
    var face: Face
    /// Its level, or the depth a monster comes from: what its blows are worth against armor.
    var level: Double
    var row: Row
    var stats: Stats
    /// Health now, kept from one battle to the next; `stats[.health]` is the maximum.
    var health: Double
    /// Attack, first skill, second skill, ultimate; a simple monster stops after the attack.
    var kit: [Skill]
    var perks: [Perk] = []
    var affinities: [Element: Double] = [:]
    var family: Family?
    var isElite = false
    var isBoss = false
    /// Unlike its kind.
    var variant: Variant?

    var maxHealth: Double { stats[.health] }
    var isDown: Bool { health <= 0 }
}

/// Two sides and a seed: the same setup always plays the same battle.
struct BattleSetup: Sendable {
    var heroes: [Fighter]
    var foes: [Fighter]
    var seed: UInt64
    var flasks = 0
    /// What a flask gives back, percent of health.
    var flaskHealing = 40.0
}

/// One thing that happens in a battle, at its time in milliseconds. Fighters are numbered, heroes first, then foes.
struct Beat: Sendable {
    enum Kind: Sendable {
        case act(Int, skill: String, targets: [Int])
        case hit(Int, by: Int, amount: Double, Element, crit: Bool)
        case dodge(Int)
        case heal(Int, amount: Double)
        case barrier(Int, amount: Double)
        case gain(Int, Condition)
        case lose(Int, Condition)
        case fall(Int)
        case rise(Int)
        case flask(Int)
        case rage(Int)
    }

    let time: Int
    let kind: Kind
    /// Health and barrier of the fighter concerned once it happened, as shares of its maximum.
    var health = 0.0
    var shield = 0.0
}

struct BattleOutcome: Sendable {
    var won: Bool
    /// Milliseconds.
    var duration: Int
    var beats: [Beat]
    /// Health left, heroes then foes.
    var health: [Double]
    var dealt: [Double]
    var healed: [Double]
    var taken: [Double]
    var kills: [Int]
    var flasksLeft: Int
}

enum BattleRules {
    /// The time between two actions without any haste.
    static let pace = 2000.0
    /// From then on, foes hit harder and harder: no battle lasts forever.
    static let dusk = 45_000
    static let limit = 120_000
    /// A fighter never dodges more than this, in percent.
    static let maxEvasion = 60.0
    static let maxToughness = 75.0
    static let flaskBelow = 0.3
    static let flaskGap = 4000
    /// Armor or ward equal to this, at the attacker's level, halves a blow.
    static let guardScale = 100.0
    static let barrierCap = 0.6
    static let critBase = 50.0
    static let stacks = 5.0
}

/// Plays a battle to its end. Pure and deterministic: every draw comes from the setup's seed.
struct Battle {
    static func run(_ setup: BattleSetup, recording: Bool = true) -> BattleOutcome {
        var battle = Battle(setup, recording: recording)
        return battle.play()
    }

    private struct Active {
        var kind: Condition
        var until: Int
        /// Percent, or health per second for what hurts and renews.
        var magnitude: Double
        var source: Int
    }

    private struct Unit {
        let spec: Fighter
        let isHero: Bool
        let maxHealth: Double
        var health: Double
        var barrier = 0.0
        var nextAct = 0
        var ready: [Int]
        var active: [Active] = []
        var stunned = 0
        var raging = false
        var secondWind: Double?
        // Its perks, sorted once.
        var versus: [(Against, Double)] = []
        var skillPower = [Double](repeating: 1, count: 4)
        var skillHaste = [Double](repeating: 0, count: 4)
        var skillInflicts: [(SkillSlot, Condition, Double, Double, Double)] = []
        var spreads: [Double?] = [nil, nil, nil, nil]
        var reactions: [(Moment, Double, Reaction)] = []
        var desperate: [(Stat, Double)] = []
        var imbue: Element?
        var dealt = 0.0, healed = 0.0, taken = 0.0, kills = 0

        var isUp: Bool { health > 0 }
        var share: Double { maxHealth > 0 ? max(0, health / maxHealth) : 0 }

        init(_ spec: Fighter, isHero: Bool) {
            self.spec = spec
            self.isHero = isHero
            maxHealth = max(1, spec.stats[.health])
            health = min(maxHealth, max(0, spec.health))
            ready = spec.kit.enumerated().map { slot, skill in
                switch slot {
                case 3: Int(skill.cooldown * 550)
                case 2: Int(skill.cooldown * 350)
                default: 0
                }
            }
            for perk in spec.perks {
                switch perk {
                case .versus(let a, let v): versus.append((a, v))
                case .skillPower(let s, let v): skillPower[s.rawValue] += v / 100
                case .skillHaste(let s, let v): skillHaste[s.rawValue] = min(60, skillHaste[s.rawValue] + v)
                case .skillInflicts(let s, let c, let t, let m, let chance): skillInflicts.append((s, c, t, m, chance))
                case .skillSpreads(let s, let v): spreads[s.rawValue] = max(spreads[s.rawValue] ?? 0, v / 100)
                case .on(let m, let chance, let r): reactions.append((m, chance, r))
                case .desperate(let s, let v): desperate.append((s, v))
                case .imbue(let e): imbue = e
                case .secondWind(let v): secondWind = max(secondWind ?? 0, v)
                default: break
                }
            }
        }

        func stat(_ stat: Stat) -> Double {
            let own = spec.stats[stat]
            guard !desperate.isEmpty, health < maxHealth * 0.4 else { return own }
            return own + desperate.reduce(0) { $0 + ($1.0 == stat ? $1.1 : 0) }
        }

        func magnitude(_ kind: Condition) -> Double { active.first { $0.kind == kind }?.magnitude ?? 0 }
        func has(_ kind: Condition) -> Bool { active.contains { $0.kind == kind } }
    }

    private var units: [Unit]
    private let heroCount: Int
    private var dice: Dice
    private var now = 0
    private var nextTick = 1000
    private var flasks: Int
    private let flaskHealing: Double
    private var nextFlask = 0
    private var beats: [Beat] = []
    private let recording: Bool
    /// A reaction never sets off another: one echo, not a storm.
    private var reacting = false

    private init(_ setup: BattleSetup, recording: Bool) {
        units = setup.heroes.map { Unit($0, isHero: true) } + setup.foes.map { Unit($0, isHero: false) }
        heroCount = setup.heroes.count
        dice = Dice(setup.seed)
        flasks = setup.flasks
        flaskHealing = setup.flaskHealing
        self.recording = recording
    }

    // MARK: The clock

    private mutating func play() -> BattleOutcome {
        for i in units.indices where units[i].isUp {
            units[i].nextAct = Int(dice.range(0.15, 0.75) * interval(i))
        }
        for i in units.indices where units[i].isUp { react(i, .start, about: nil) }
        while now < BattleRules.limit, isOpen {
            var actor: Int?
            var time = nextTick
            for i in units.indices where units[i].isUp && units[i].nextAct < time {
                time = units[i].nextAct
                actor = i
            }
            now = time
            if let actor { act(actor) } else { tick() }
        }
        let heroesUp = units[..<heroCount].contains(where: \.isUp)
        let foesUp = units[heroCount...].contains(where: \.isUp)
        return BattleOutcome(won: heroesUp && !foesUp, duration: now, beats: beats, health: units.map { max(0, $0.health) },
                             dealt: units.map(\.dealt), healed: units.map(\.healed), taken: units.map(\.taken),
                             kills: units.map(\.kills), flasksLeft: flasks)
    }

    private var isOpen: Bool {
        units[..<heroCount].contains(where: \.isUp) && units[heroCount...].contains(where: \.isUp)
    }

    private func interval(_ i: Int) -> Double {
        let haste = units[i].stat(.haste) + units[i].magnitude(.swift) - units[i].magnitude(.chill)
        return BattleRules.pace / max(0.35, 1 + haste / 100)
    }

    /// Every second: what burns, what renews, what ends.
    private mutating func tick() {
        nextTick += 1000
        for i in units.indices where units[i].isUp {
            for active in units[i].active where active.kind.isDamaging {
                var amount = active.magnitude
                amount *= 1 + (units[i].spec.affinities[active.kind.element] ?? 0) / 100
                lose(i, amount * exposure(i), from: active.source, active.kind.element, crit: false, isDirect: false)
                if !units[i].isUp { break }
            }
            guard units[i].isUp else { continue }
            let renewal = units[i].active.filter { $0.kind == .regen }.reduce(0) { $0 + $1.magnitude }
            if renewal > 0 { restore(i, renewal, by: nil) }
            let regen = units[i].stat(.regen)
            if regen > 0, now % 5000 == 0 { restore(i, units[i].maxHealth * regen / 100, by: nil) }
            let ended = units[i].active.filter { $0.until <= now }.map(\.kind)
            if !ended.isEmpty {
                units[i].active.removeAll { $0.until <= now }
                for kind in ended { note(.lose(i, kind), i) }
            }
        }
    }

    // MARK: Acting

    private mutating func act(_ i: Int) {
        if let held = units[i].active.filter({ $0.kind.isDisabling && $0.until > now }).map(\.until).max() {
            units[i].nextAct = held + 1
            return
        }
        units[i].nextAct = now + max(250, Int(interval(i)))
        for slot in [3, 2, 1] where units[i].spec.kit.count > slot && units[i].ready[slot] <= now {
            let skill = units[i].spec.kit[slot]
            guard isWorth(skill, for: i), let targets = targets(skill, by: i, spread: units[i].spreads[slot] != nil) else { continue }
            units[i].ready[slot] = now + Int(skill.cooldown * 1000 * (1 - units[i].skillHaste[slot] / 100))
            use(skill, SkillSlot(rawValue: slot)!, by: i, on: targets)
            if slot == 3 { react(i, .ultimate, about: targets.first) }
            return
        }
        guard let skill = units[i].spec.kit.first,
              let targets = targets(skill, by: i, spread: units[i].spreads[0] != nil) else { return }
        use(skill, .basic, by: i, on: targets)
    }

    private func foes(of i: Int) -> [Int] {
        (i < heroCount ? heroCount..<units.count : 0..<heroCount).filter { units[$0].isUp }
    }

    private func allies(of i: Int) -> [Int] {
        (i < heroCount ? 0..<heroCount : heroCount..<units.count).filter { units[$0].isUp }
    }

    private func isWorth(_ skill: Skill, for i: Int) -> Bool {
        switch skill.rule {
        case .always: return true
        case .allyBelow(let share): return allies(of: i).contains { units[$0].share < share / 100 }
        case .partyBelow(let share):
            let all = allies(of: i)
            return all.reduce(0) { $0 + units[$1].share } / Double(max(1, all.count)) < share / 100
        case .selfBelow(let share): return units[i].share < share / 100
        case .foesAtLeast(let n): return foes(of: i).count >= n || foes(of: i).contains { units[$0].spec.isBoss }
        case .allyFallen: return fallen(of: i) != nil
        case .unlessActive(let condition):
            let watched = skill.target.isHostile ? foes(of: i) : skill.target == .caster ? [i] : allies(of: i)
            return watched.contains { !units[$0].has(condition) }
        }
    }

    private func fallen(of i: Int) -> Int? {
        (i < heroCount ? 0..<heroCount : heroCount..<units.count).first { !units[$0].isUp }
    }

    private func frontRow(_ side: [Int]) -> [Int] {
        let front = side.filter { units[$0].spec.row == .front }
        return front.isEmpty ? side : front
    }

    private mutating func targets(_ skill: Skill, by i: Int, spread: Bool) -> [Int]? {
        let enemies = foes(of: i)
        if skill.target.isHostile {
            guard !enemies.isEmpty else { return nil }
            if spread { return enemies }
            if let taunt = units[i].active.first(where: { $0.kind == .taunt }), units[taunt.source].isUp {
                switch skill.target {
                case .frontFoe, .weakestFoe, .strongestFoe, .backFoe, .anyFoe: return [taunt.source]
                default: break
                }
            }
        }
        switch skill.target {
        case .frontFoe:
            let front = frontRow(enemies)
            // Heroes finish what they started; monsters strike whoever is there.
            return [i < heroCount ? front.min { units[$0].share < units[$1].share }! : dice.pick(front)]
        case .weakestFoe: return [enemies.min { units[$0].share < units[$1].share }!]
        case .strongestFoe: return [enemies.max { units[$0].health < units[$1].health }!]
        case .backFoe:
            let back = enemies.filter { units[$0].spec.row == .back }
            return [dice.pick(back.isEmpty ? enemies : back)]
        case .anyFoe: return [dice.weighted(enemies.map { ($0, units[$0].spec.row == .front ? 1.5 : 1) })]
        case .someFoes(let n, let repeats):
            return repeats ? (0..<n).map { _ in dice.pick(enemies) } : dice.sample(enemies, n)
        case .frontRow: return frontRow(enemies)
        case .allFoes: return enemies
        case .caster: return [i]
        case .weakestAlly: return allies(of: i).min { units[$0].share < units[$1].share }.map { [$0] }
        case .strongestAlly:
            let others = allies(of: i).filter { $0 != i }
            return [(others.isEmpty ? [i] : others).max { units[$0].spec.stats[.power] < units[$1].spec.stats[.power] }!]
        case .allAllies: return allies(of: i)
        case .fallenAlly: return fallen(of: i).map { [$0] }
        }
    }

    private mutating func use(_ skill: Skill, _ slot: SkillSlot, by i: Int, on targets: [Int]) {
        note(.act(i, skill: skill.id, targets: targets), i)
        let strength = units[i].skillPower[slot.rawValue] * (units[i].spreads[slot.rawValue] ?? 1)
        let element = slot == .basic ? units[i].imbue ?? skill.element : skill.element
        var pierce = 0.0, precise = 0.0, drain = 0.0, drainAll = 0.0
        for effect in skill.effects {
            switch effect {
            case .pierce(let v): pierce += v
            case .precise(let v): precise += v
            case .drain(let v): drain += v
            case .drainForAll(let v): drainAll += v
            default: break
            }
        }
        var landed: [Int] = []
        for effect in skill.effects {
            switch effect {
            case .strike(let amount, let hits):
                for target in targets {
                    for _ in 0..<hits where units[target].isUp && units[i].isUp {
                        let dealt = strike(target, by: i, percent: amount * strength, element, pierce: pierce, precise: precise, skill: skill)
                        guard let dealt else { continue }
                        if !landed.contains(target) { landed.append(target) }
                        if drain > 0 { restore(i, dealt * drain / 100, by: i) }
                        if drainAll > 0 { for ally in allies(of: i) { restore(ally, dealt * drainAll / 100, by: i) } }
                    }
                }
            case .inflict(let condition, let seconds, let magnitude, let chance):
                let reached = skill.strikes ? landed : targets
                for target in Set(reached).sorted() where units[target].isUp && dice.chance(chance / 100) {
                    inflict(condition, on: target, by: i, seconds: seconds, magnitude * (condition.isDamaging ? strength : 1))
                }
            case .grant(let condition, let seconds, let magnitude):
                for target in targets { give(condition, to: target, by: i, seconds: seconds, magnitude) }
            case .grantSelf(let condition, let seconds, let magnitude):
                give(condition, to: i, by: i, seconds: seconds, magnitude)
            case .heal(let amount):
                for target in targets { restore(target, power(i) * amount / 100 * strength, by: i) }
                if let first = targets.first { react(i, .heal, about: first) }
            case .healShare(let share):
                for target in targets { restore(target, units[target].maxHealth * share / 100 * strength, by: i) }
            case .barrier(let amount):
                for target in targets { shield(target, power(i) * amount / 100 * strength, by: i) }
            case .barrierFromHealth(let share):
                for target in targets { shield(target, units[i].maxHealth * share / 100 * strength, by: i) }
            case .revive(let share):
                for target in targets where !units[target].isUp {
                    units[target].health = units[target].maxHealth * min(1, share / 100 * strength)
                    units[target].active = []
                    units[target].barrier = 0
                    units[target].nextAct = now + Int(interval(target))
                    note(.rise(target), target)
                }
            case .cost(let share):
                units[i].health = max(1, units[i].health - units[i].maxHealth * share / 100)
            case .cleanse:
                for target in targets {
                    let harmful = units[target].active.filter(\.kind.isHarmful).map(\.kind)
                    units[target].active.removeAll(where: \.kind.isHarmful)
                    for kind in harmful { note(.lose(target, kind), target) }
                }
            case .hasten(let seconds):
                for ally in allies(of: i) where units[ally].ready.count > 3 && ally != i { units[ally].ready[3] -= Int(seconds * 1000) }
            case .exploit, .execute, .pierce, .precise, .drain, .drainForAll: break
            }
        }
        for (where_, condition, seconds, magnitude, chance) in units[i].skillInflicts where where_ == slot {
            if condition.isHarmful {
                for target in landed where units[target].isUp && dice.chance(chance / 100) {
                    inflict(condition, on: target, by: i, seconds: seconds, magnitude)
                }
            } else if dice.chance(chance / 100) {
                let friends = skill.target.isHostile ? [i] : targets
                for target in friends { give(condition, to: target, by: i, seconds: seconds, magnitude) }
            }
        }
    }

    // MARK: Hurting

    private func power(_ i: Int) -> Double { units[i].spec.stats[.power] }

    /// What multiplies every damage the fighter takes.
    private func exposure(_ i: Int) -> Double {
        (1 + units[i].magnitude(.shock) / 100) * (1 - min(80, units[i].magnitude(.guarded)) / 100)
            * (1 - min(BattleRules.maxToughness, units[i].stat(.toughness)) / 100)
    }

    private func bonus(_ i: Int, _ element: Element) -> Double {
        1 + (units[i].stat(.damage) + units[i].stat(element.stat) + units[i].magnitude(.might) - units[i].magnitude(.weak)) / 100
    }

    /// The damage dealt, nil when it was dodged.
    private mutating func strike(_ target: Int, by i: Int, percent: Double, _ element: Element, pierce: Double = 0,
                                 precise: Double = 0, skill: Skill? = nil) -> Double? {
        if dice.chance(min(BattleRules.maxEvasion, units[target].stat(.evasion) + units[target].magnitude(.veil)) / 100) {
            note(.dodge(target), target)
            react(target, .dodge, about: i)
            return nil
        }
        var amount = power(i) * percent / 100 * max(0.1, bonus(i, element)) * dice.range(0.92, 1.08)
        let share = units[target].share
        for (against, more) in units[i].versus where applies(against, to: target, share: share) { amount *= 1 + more / 100 }
        for effect in skill?.effects ?? [] {
            switch effect {
            case .exploit(let condition, let more) where units[target].has(condition): amount *= 1 + more / 100
            case .execute(let below, let more) where share < below / 100: amount *= 1 + more / 100
            default: break
            }
        }
        let crit = dice.chance((units[i].stat(.crit) + precise + units[target].magnitude(.mark)) / 100)
        if crit { amount *= 1 + (BattleRules.critBase + units[i].stat(.critDamage)) / 100 }
        let defense = max(0, units[target].spec.stats[element == .physical ? .armor : .ward])
            * (1 - min(90, units[target].magnitude(.sunder)) / 100) * (1 - min(100, pierce) / 100)
        let scale = BattleRules.guardScale * Curve.power(units[i].spec.level)
        amount *= scale / (scale + defense)
        amount *= max(0.1, 1 + (units[target].spec.affinities[element] ?? 0) / 100)
        amount *= exposure(target)
        if i >= heroCount, now > BattleRules.dusk { amount *= 1 + Double(now - BattleRules.dusk) / 1000 * 0.04 }
        let before = units[target].health + units[target].barrier
        lose(target, amount, from: i, element, crit: crit, isDirect: true)
        let dealt = min(amount, before)
        let leech = units[i].stat(.leech)
        if leech > 0, units[i].isUp { restore(i, dealt * leech / 100, by: i) }
        if crit { react(i, .crit, about: target) }
        return dealt
    }

    private func applies(_ against: Against, to target: Int, share: Double) -> Bool {
        switch against {
        case .condition(let condition): units[target].has(condition)
        case .family(let family): units[target].spec.family == family
        case .bosses: units[target].spec.isBoss
        case .elites: units[target].spec.isElite || units[target].spec.isBoss
        case .wounded: share < 0.35
        case .healthy: share > 0.8
        }
    }

    private mutating func lose(_ target: Int, _ amount: Double, from source: Int, _ element: Element, crit: Bool, isDirect: Bool) {
        guard units[target].isUp, amount > 0, amount.isFinite else { return }
        let absorbed = min(units[target].barrier, amount)
        units[target].barrier -= absorbed
        units[target].health -= amount - absorbed
        units[target].taken += amount
        units[source].dealt += min(amount, absorbed + max(0, units[target].health + amount - absorbed))
        if units[target].health <= 0, let wind = units[target].secondWind {
            units[target].secondWind = nil
            units[target].health = units[target].maxHealth * wind / 100
        }
        note(.hit(target, by: source, amount: amount, element, crit: crit), target)
        if units[target].health <= 0 {
            fall(target, by: source)
            return
        }
        drinkIfNeeded(target)
        rageIfNeeded(target)
        guard isDirect else { return }
        let thorns = units[target].stat(.thorns)
        if thorns > 0, units[source].isUp { lose(source, amount * thorns / 100, from: target, .physical, crit: false, isDirect: false) }
        if units[target].isUp { react(target, .hurt, about: source) }
    }

    private mutating func fall(_ target: Int, by source: Int) {
        units[target].health = 0
        units[target].barrier = 0
        units[target].active = []
        units[source].kills += 1
        note(.fall(target), target)
        if units[source].isUp, units[source].isHero != units[target].isHero { react(source, .kill, about: nil) }
        for ally in allies(of: target) { react(ally, .allyFalls, about: nil) }
    }

    private mutating func drinkIfNeeded(_ target: Int) {
        guard target < heroCount, flasks > 0, now >= nextFlask, units[target].share < BattleRules.flaskBelow else { return }
        flasks -= 1
        nextFlask = now + BattleRules.flaskGap
        note(.flask(target), target)
        restore(target, units[target].maxHealth * flaskHealing / 100, by: nil)
    }

    private mutating func rageIfNeeded(_ target: Int) {
        guard units[target].spec.isBoss, !units[target].raging, units[target].share < 0.5 else { return }
        units[target].raging = true
        units[target].active.append(Active(kind: .might, until: .max, magnitude: 20, source: target))
        units[target].active.append(Active(kind: .swift, until: .max, magnitude: 15, source: target))
        note(.rage(target), target)
    }

    // MARK: Helping and hindering

    private mutating func restore(_ target: Int, _ amount: Double, by source: Int?) {
        guard units[target].isUp, amount > 0, amount.isFinite else { return }
        let given = amount * (1 + (source.map { units[$0].stat(.healing) } ?? 0) / 100) * (1 - min(90, units[target].magnitude(.decay)) / 100)
        let real = min(given, units[target].maxHealth - units[target].health)
        guard real > units[target].maxHealth * 0.001 else { return }
        units[target].health += real
        if let source { units[source].healed += real }
        note(.heal(target, amount: real), target)
    }

    private mutating func shield(_ target: Int, _ amount: Double, by source: Int) {
        guard units[target].isUp, amount > 0, amount.isFinite else { return }
        let cap = units[target].maxHealth * BattleRules.barrierCap
        let real = min(amount * (1 + units[source].stat(.shielding) / 100), max(0, cap - units[target].barrier))
        guard real > 0 else { return }
        units[target].barrier += real
        units[source].healed += real
        note(.barrier(target, amount: real), target)
    }

    private mutating func inflict(_ kind: Condition, on target: Int, by source: Int, seconds: Double, _ magnitude: Double) {
        guard units[target].isUp else { return }
        var length = seconds
        var strength = magnitude
        if kind.isDisabling {
            // Each time it works less; a boss hardly stops.
            length *= pow(0.6, Double(units[target].stunned)) * (units[target].spec.isBoss ? 0.35 : 1)
            units[target].stunned += 1
            guard length >= 0.3 else { return }
        }
        if kind.isDamaging {
            strength = power(source) * magnitude / 100 * max(0.1, bonus(source, kind.element)) * (1 + units[source].stat(.affliction) / 100)
        }
        let until = now + Int(length * 1000)
        if let k = units[target].active.firstIndex(where: { $0.kind == kind }) {
            units[target].active[k].until = max(units[target].active[k].until, until)
            units[target].active[k].magnitude = kind.isDamaging
                ? min(units[target].active[k].magnitude + strength, max(units[target].active[k].magnitude, strength * BattleRules.stacks))
                : max(units[target].active[k].magnitude, strength)
            units[target].active[k].source = source
        } else {
            units[target].active.append(Active(kind: kind, until: until, magnitude: strength, source: source))
            note(.gain(target, kind), target)
        }
        if kind.isDisabling { units[target].nextAct = max(units[target].nextAct, until + 1) }
    }

    private mutating func give(_ kind: Condition, to target: Int, by source: Int, seconds: Double, _ magnitude: Double) {
        guard units[target].isUp else { return }
        let strength = kind == .regen ? power(source) * magnitude / 100 * (1 + units[source].stat(.healing) / 100) : magnitude
        let until = now + Int(seconds * 1000)
        if let k = units[target].active.firstIndex(where: { $0.kind == kind && $0.until != .max }) {
            units[target].active[k].until = max(units[target].active[k].until, until)
            units[target].active[k].magnitude = max(units[target].active[k].magnitude, strength)
        } else {
            units[target].active.append(Active(kind: kind, until: until, magnitude: strength, source: source))
            note(.gain(target, kind), target)
        }
    }

    // MARK: Reactions

    private mutating func react(_ i: Int, _ moment: Moment, about other: Int?) {
        guard !reacting, !units[i].reactions.isEmpty, units[i].isUp else { return }
        reacting = true
        defer { reacting = false }
        for (when, chance, reaction) in units[i].reactions where when == moment && units[i].isUp && dice.chance(chance / 100) {
            let enemy = other.flatMap { units[$0].isUp && units[$0].isHero != units[i].isHero ? $0 : nil }
            switch reaction {
            case .mend(let v): restore(i, units[i].maxHealth * v / 100, by: i)
            case .mendAll(let v): for ally in allies(of: i) { restore(ally, units[ally].maxHealth * v / 100, by: i) }
            case .shield(let v): shield(i, units[i].maxHealth * v / 100, by: i)
            case .shieldAll(let v): for ally in allies(of: i) { shield(ally, units[ally].maxHealth * v / 100, by: i) }
            case .gain(let c, let s, let m): give(c, to: i, by: i, seconds: s, m)
            case .gainAll(let c, let s, let m): for ally in allies(of: i) { give(c, to: ally, by: i, seconds: s, m) }
            case .inflict(let c, let s, let m):
                if let foe = enemy ?? foes(of: i).first { inflict(c, on: foe, by: i, seconds: s, m) }
            case .inflictAll(let c, let s, let m): for foe in foes(of: i) { inflict(c, on: foe, by: i, seconds: s, m) }
            case .strike(let e, let v):
                if let foe = enemy ?? frontRow(foes(of: i)).first { _ = strike(foe, by: i, percent: v, e) }
            case .strikeAll(let e, let v): for foe in foes(of: i) { _ = strike(foe, by: i, percent: v, e) }
            case .quicken(let s): if units[i].ready.count > 3 { units[i].ready[3] -= Int(s * 1000) }
            }
        }
    }

    private mutating func note(_ kind: Beat.Kind, _ about: Int) {
        guard recording else { return }
        beats.append(Beat(time: now, kind: kind, health: units[about].share, shield: units[about].barrier / units[about].maxHealth))
    }
}
