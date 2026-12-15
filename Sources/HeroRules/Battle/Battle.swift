import Foundation

/// One thing that happens in a battle, in order. Fighters are numbered heroes first, then the foes of every wave in turn.
public struct Beat: Sendable, Hashable, Codable {
    public enum Kind: Sendable, Hashable, Codable {
        case wave(Int)
        case turn
        case skill(String, targets: [Int])
        case damage(Int, amount: Double, critical: Bool, edge: Affinity.Edge)
        case heal(Int, amount: Double)
        case effect(Int, EffectKind, turns: Int)
        case resisted(Int, EffectKind)
        case removed(Int, EffectKind)
        case meter(Int, delta: Double)
        case falls(Int)
        /// A boss's guard took a blow, or came back: blows left.
        case ward(Int, left: Int)
        case revived(Int)
        case skipped
        case end(won: Bool)
    }

    /// Whose turn it is.
    public var actor: Int
    public var kind: Kind
}

public struct BattleOutcome: Sendable, Hashable, Codable {
    public var won: Bool
    /// Turns taken in all.
    public var turns: Int
    /// Waves beaten.
    public var waves: Int
    /// What each hero dealt, the colossus counts it.
    public var dealt: [Double]
    /// Health left, heroes then the last wave's foes, shares of their maximum.
    public var left: [Double]
    public var beats: [Beat]
}


/// Plays a battle to its end. Pure and deterministic: every draw comes from the setup's seed.
public struct Battle: Sendable {
    struct Unit: Sendable {
        var fighter: Fighter
        var side: Int
        var index: Int
        var meter = 0.0
        var effects: [Effect] = []
        var cooldowns: [Int]
        var isAlive: Bool { fighter.health > 0 }
        var maxHealth: Double { fighter.stats[.health] }
        var share: Double { maxHealth > 0 ? fighter.health / maxHealth : 0 }

        /// Blows the guard still takes (`Power.ward`).
        var ward = 0
        init(_ fighter: Fighter, side: Int, index: Int) {
            self.fighter = fighter
            self.side = side
            self.index = index
            cooldowns = fighter.skills.map { _ in 0 }
        }

        func has(_ kind: EffectKind) -> Bool { effects.contains { $0.kind == kind } }
        func strongest(_ kind: EffectKind) -> Double { effects.filter { $0.kind == kind }.map(\.value).max() ?? 0 }
    }

    var units: [Unit] = []
    var dice: Dice
    var beats: [Beat] = []
    var recording: Bool
    var dealt: [Double]
    var turns = 0
    /// A blow answered by a counter does not set off another.
    var countering = false
    /// Those struck by a weak hit of the skill being used: its debuffs miss them.
    var weakHits: Set<Int> = []
    let setup: BattleSetup
    var wave = -1
    var beaten = 0
    var nextIndex = 0
    var outcome: BattleOutcome?

    public static func run(_ setup: BattleSetup, recording: Bool = true) -> BattleOutcome {
        var battle = Battle(setup, recording: recording)
        battle.advance()
        return battle.outcome!
    }

    init(_ setup: BattleSetup, recording: Bool) {
        self.setup = setup
        dice = Dice(setup.seed, 0xBA77)
        self.recording = recording
        dealt = setup.heroes.map { _ in 0 }
        units = setup.heroes.enumerated().map { Unit($0.element, side: 0, index: $0.offset) }
        nextIndex = units.count
    }

    /// Puts a boss's guard up, at the start and at each of its turns.
    mutating func arm(_ u: Int) {
        for case .ward(let hits) in units[u].fighter.powers where units[u].ward != hits {
            units[u].ward = hits
            note(units[u].index, .ward(units[u].index, left: hits))
        }
    }

    mutating func startWave(_ w: Int) {
        wave = w
        units.removeAll { $0.side == 1 }
        for foe in setup.waves[w] {
            units.append(Unit(foe, side: 1, index: nextIndex))
            nextIndex += 1
        }
        note(-1, .wave(w))
        if w == 0 {
            for i in units.indices where units[i].side == 0 {
                for case .aegis(let share, let turns) in units[i].fighter.powers {
                    units[i].effects.append(Effect(.shield, value: units[i].maxHealth * share, turns: turns, source: units[i].index))
                }
                passives(i, .battleStart)
            }
        }
        for i in units.indices where units[i].side == 1 { passives(i, .battleStart); arm(i) }
    }

    mutating func finish(won: Bool) {
        note(-1, .end(won: won))
        outcome = BattleOutcome(won: won, turns: turns, waves: beaten, dealt: dealt, left: units.map(\.share), beats: beats)
    }

    /// Plays the battle to its end, wave after wave: `outcome` is then set.
    mutating func advance() {
        while outcome == nil {
            if wave < 0 { startWave(0); continue }
            if !alive(1) {
                beaten += 1
                if wave + 1 < setup.waves.count { startWave(wave + 1); continue }
                return finish(won: true)
            }
            if !alive(0) || turns >= setup.turnLimit { return finish(won: false) }
            guard let a = nextActor() else { return finish(won: false) }
            units[a].meter = 0
            if beginTurn(a) { act(a) }
            endTurn(a)
        }
    }

    func alive(_ side: Int) -> Bool { units.contains { $0.side == side && $0.isAlive } }

    mutating func note(_ actor: Int, _ kind: Beat.Kind) {
        if recording { beats.append(Beat(actor: actor, kind: kind)) }
    }

    // MARK: Turns

    func speed(_ u: Unit) -> Double {
        var s = u.fighter.stats[.speed]
        s *= 1 + (u.strongest(.speedUp) - u.strongest(.speedDown)) / 100
        return max(1, s)
    }

    /// The meter fills until someone is ready; the fullest acts.
    mutating func nextActor() -> Int? {
        let living = units.indices.filter { units[$0].isAlive }
        guard !living.isEmpty else { return nil }
        if !living.contains(where: { units[$0].meter >= BattleRules.meterFull }) {
            let need = living.map { (BattleRules.meterFull - units[$0].meter) / (speed(units[$0]) * BattleRules.meterPerSpeed) }.min() ?? 1
            let ticks = max(1, ceil(need))
            for i in living { units[i].meter += speed(units[i]) * BattleRules.meterPerSpeed * ticks }
        }
        let ready = living.filter { units[$0].meter >= BattleRules.meterFull }
        return ready.max { a, b in (units[a].meter, speed(units[a]), -a) < (units[b].meter, speed(units[b]), -b) }
    }

    /// The start of a turn: cooldowns, what burns and heals, passives. False when the bearer cannot act.
    mutating func beginTurn(_ a: Int) -> Bool {
        turns += 1
        note(units[a].index, .turn)
        for k in units[a].cooldowns.indices { units[a].cooldowns[k] = max(0, units[a].cooldowns[k] - 1) }
        tick(a)
        guard units[a].isAlive else { return false }
        arm(a)
        passives(a, .turnStart)
        guard units[a].isAlive else { return false }
        if units[a].effects.contains(where: { $0.kind.skipsTurn }) {
            note(units[a].index, .skipped)
            return false
        }
        return true
    }

    /// The end of a turn: effects count their bearer's turns.
    mutating func endTurn(_ a: Int) {
        if units[a].isAlive {
            for k in units[a].effects.indices { units[a].effects[k].turns -= 1 }
            for effect in units[a].effects where effect.turns <= 0 && effect.kind != .bomb { note(units[a].index, .removed(units[a].index, effect.kind)) }
            units[a].effects.removeAll { $0.turns <= 0 && $0.kind != .bomb }
        }
    }

    mutating func tick(_ a: Int) {
        let max = units[a].maxHealth
        for case .renewal(let share) in units[a].fighter.powers { mend(a, max * share) }
        for effect in units[a].effects {
            switch effect.kind {
            case .poison: harm(a, max * effect.value / 100, by: effect.source, direct: false)
            case .burn: harm(a, max * effect.value / 100, by: effect.source, direct: false)
            case .regeneration: mend(a, max * effect.value / 100)
            default: break
            }
            guard units[a].isAlive else { return }
        }
        // Bombs go off when their count reaches zero.
        for k in units[a].effects.indices where units[a].effects[k].kind == .bomb { units[a].effects[k].turns -= 1 }
        let gone = units[a].effects.filter { $0.kind == .bomb && $0.turns <= 0 }
        units[a].effects.removeAll { $0.kind == .bomb && $0.turns <= 0 }
        for bomb in gone where units[a].isAlive { harm(a, bomb.value, by: bomb.source, direct: false) }
    }

    // MARK: Choosing

    mutating func act(_ a: Int, forced: Int? = nil, extra: Bool = false) {
        let unit = units[a]
        let provoker = unit.effects.first { $0.kind == .provoke }.map(\.source).flatMap { s in units.firstIndex { $0.index == s && $0.isAlive } }
        let silenced = unit.has(.silence) || provoker != nil
        let choice = forced ?? choose(a, silenced: silenced)
        let skill = unit.fighter.skills[choice]
        let target = provoker ?? aim(a, skill)
        if skill.kind == .active { units[a].cooldowns[choice] = skill.cooldown }
        use(a, skill, aimedAt: target)
        guard !extra, units[a].isAlive, alive(1 - units[a].side) else { return }
        if case .extraTurn(let chance)? = skill.actions.first(where: { if case .extraTurn = $0 { true } else { false } }), dice.chance(chance) {
            act(a, extra: true)
        } else if let chance = units[a].fighter.powers.compactMap({ if case .relentless(let c) = $0 { c } else { nil } }).max(), dice.chance(chance) {
            act(a, extra: true)
        }
    }

    /// The best ready skill: one that saves an ally when one needs saving, the strongest otherwise.
    func choose(_ a: Int, silenced: Bool) -> Int {
        let unit = units[a], skills = unit.fighter.skills
        let ready = skills.indices.filter { skills[$0].kind == .active && unit.cooldowns[$0] == 0 && !silenced }
        let allies = units.filter { $0.side == unit.side && $0.isAlive }
        let hurting = allies.contains { $0.share < BattleRules.healBelow }
        let fallen = units.contains { $0.side == unit.side && !$0.isAlive }
        func worth(_ i: Int) -> Double {
            var value = Double(skills[i].cooldown)
            for action in skills[i].actions {
                switch action {
                case .heal: value += hurting ? 10 : -3
                case .revive: value += fallen ? 20 : -6
                case .apply(let kind, let reach, _, _, _) where kind.isBuff && (reach == .allies || reach == .me):
                    value += allies.allSatisfy { $0.has(kind) } ? -2 : 2
                default: value += 1
                }
            }
            return value
        }
        return ready.max { (worth($0), $0) < (worth($1), $1) } ?? skills.firstIndex { $0.kind == .basic } ?? 0
    }

    /// Whom to aim at: the weakest foe, a strong hit first; the ally who needs it most.
    func aim(_ a: Int, _ skill: SkillData) -> Int {
        let unit = units[a]
        switch skill.aim {
        case .enemy, .enemies:
            let foes = units.indices.filter { units[$0].side != unit.side && units[$0].isAlive }
            return foes.min { lhs, rhs in
                func key(_ i: Int) -> (Int, Double, Int) {
                    let edge = unit.fighter.affinity.edge(against: units[i].fighter.affinity)
                    return (edge == .strong ? 0 : edge == .even ? 1 : 2, units[i].share, i)
                }
                return key(lhs) < key(rhs)
            } ?? a
        case .ally, .allies:
            return units.indices.filter { units[$0].side == unit.side && units[$0].isAlive }.min { (units[$0].share, $0) < (units[$1].share, $1) } ?? a
        case .me:
            return a
        }
    }

    // MARK: Using

    func reached(_ reach: Reach, caster a: Int, aimed: Int, skill: SkillData) -> [Int] {
        let side = units[a].side
        switch reach {
        case .aimed:
            switch skill.aim {
            case .enemies: return units.indices.filter { units[$0].side != side && units[$0].isAlive }
            case .allies: return units.indices.filter { units[$0].side == side && units[$0].isAlive }
            default: return units[aimed].isAlive ? [aimed] : []
            }
        case .allies: return units.indices.filter { units[$0].side == side && units[$0].isAlive }
        case .enemies: return units.indices.filter { units[$0].side != side && units[$0].isAlive }
        case .me: return [a]
        case .randomEnemy:
            let foes = units.indices.filter { units[$0].side != side && units[$0].isAlive }
            return foes.isEmpty ? [] : [foes[Int(Dice.mix(UInt64(turns) &+ UInt64(a)) % UInt64(foes.count))]]
        case .weakestAlly:
            return units.indices.filter { units[$0].side == side && units[$0].isAlive }.min { (units[$0].share, $0) < (units[$1].share, $1) }.map { [$0] } ?? []
        case .fallenAllies: return units.indices.filter { units[$0].side == side && !units[$0].isAlive }
        }
    }

    mutating func use(_ a: Int, _ skill: SkillData, aimedAt aimed: Int) {
        let first = reached(.aimed, caster: a, aimed: aimed, skill: skill)
        note(units[a].index, .skill(skill.id, targets: first.map { units[$0].index }))
        weakHits = []
        var struck: [Int] = []
        for action in skill.actions {
            guard units[a].isAlive else { return }
            switch action {
            case .hit(let reach, let scaling, let multiplier, let hits):
                for _ in 0..<max(1, hits) {
                    for t in reached(reach, caster: a, aimed: aimed, skill: skill) where units[t].isAlive {
                        strike(a, t, scaling: scaling, multiplier: multiplier)
                        if !struck.contains(t) { struck.append(t) }
                    }
                }
            case .heal(let reach, let share):
                for t in reached(reach, caster: a, aimed: aimed, skill: skill) { mend(t, units[a].maxHealth * share) }
            case .apply(let kind, let reach, let value, let turns, let chance):
                let targets = reach == .aimed && !struck.isEmpty ? struck.filter { units[$0].isAlive } : reached(reach, caster: a, aimed: aimed, skill: skill)
                for t in targets where kind.isBuff || !weakHits.contains(t) { place(kind, on: t, from: a, value: value, turns: turns, chance: chance) }
            case .strip(let reach, let count, let chance):
                for t in reached(reach, caster: a, aimed: aimed, skill: skill) where dice.chance(chance) {
                    let buffs = units[t].effects.filter { $0.kind.isBuff }.prefix(count)
                    for buff in buffs { note(units[t].index, .removed(units[t].index, buff.kind)) }
                    units[t].effects.removeAll { buff in buffs.contains(buff) }
                }
            case .cleanse(let reach, let count):
                for t in reached(reach, caster: a, aimed: aimed, skill: skill) {
                    let bad = units[t].effects.filter { !$0.kind.isBuff }.prefix(count)
                    for debuff in bad { note(units[t].index, .removed(units[t].index, debuff.kind)) }
                    units[t].effects.removeAll { debuff in bad.contains(debuff) }
                }
            case .meter(let reach, let delta, let chance):
                for t in reached(reach, caster: a, aimed: aimed, skill: skill) where units[t].isAlive && dice.chance(chance) {
                    if delta < 0, units[t].side != units[a].side, units[t].fighter.resistsControl || !landed(t, from: a) {
                        note(units[t].index, .resisted(units[t].index, .speedDown))
                        continue
                    }
                    units[t].meter = min(BattleRules.meterFull, max(0, units[t].meter + delta / 100 * BattleRules.meterFull))
                    note(units[t].index, .meter(units[t].index, delta: delta))
                }
            case .extraTurn:
                break
            case .cooldowns(let reach, let delta):
                for t in reached(reach, caster: a, aimed: aimed, skill: skill) {
                    for k in units[t].cooldowns.indices { units[t].cooldowns[k] = max(0, units[t].cooldowns[k] + delta) }
                }
            case .revive(let reach, let share, let chance):
                for t in reached(reach, caster: a, aimed: aimed, skill: skill) where !units[t].isAlive && dice.chance(chance) {
                    units[t].fighter.health = units[t].maxHealth * share
                    units[t].effects = []
                    units[t].meter = 0
                    note(units[t].index, .revived(units[t].index))
                }
            case .extend(let reach, let buffs, let turns):
                for t in reached(reach, caster: a, aimed: aimed, skill: skill) {
                    for k in units[t].effects.indices where units[t].effects[k].kind.isBuff == buffs { units[t].effects[k].turns = max(1, units[t].effects[k].turns + turns) }
                }
            }
        }
        // A struck fighter with a counterattack answers with its basic skill.
        if !countering {
            for t in struck where units[t].isAlive && units[a].isAlive && !units[t].effects.contains(where: { $0.kind.skipsTurn })
                && (units[t].has(.counterattack) || units[t].fighter.powers.contains(where: { if case .retaliate(let c) = $0 { dice.chance(c) } else { false } })) {
                countering = true
                if let basic = units[t].fighter.skills.firstIndex(where: { $0.kind == .basic }) { use(t, units[t].fighter.skills[basic], aimedAt: a) }
                countering = false
            }
        }
    }

    // MARK: Numbers

    /// A stat with the buffs and debuffs worn: points for the percent stats, a share of the stat for the others.
    func stat(_ u: Unit, _ stat: Stat) -> Double {
        let base = u.fighter.stats[stat]
        var value = base
        // In a fixed order: a set's order changes from one instance to the next, and sums of decimals with it.
        for kind in EffectKind.allCases where u.effects.contains(where: { $0.kind == kind }) {
            guard let (s, sign) = kind.stat, s == stat else { continue }
            let size = u.strongest(kind)
            value += stat.isPercent ? sign * size : sign * base * size / 100
        }
        return max(0, value)
    }

    mutating func strike(_ a: Int, _ t: Int, scaling: Scaling, multiplier: Double) {
        let attacker = units[a], target = units[t]
        let base: Double = switch scaling {
        case .attack: stat(attacker, .attack)
        case .defense: stat(attacker, .defense)
        case .health: attacker.maxHealth
        case .targetHealth: target.maxHealth
        }
        let edge = attacker.fighter.affinity.edge(against: target.fighter.affinity)
        var damage = base * multiplier
        let pierce: Double = attacker.fighter.powers.reduce(0.0) { sum, power in if case .pierce(let p) = power { sum + p } else { sum } }
        damage *= BattleRules.mitigation(defense: stat(target, .defense) * (scaling == .targetHealth ? 0 : 1) * max(0, 1 - pierce))
        var critical = false
        let weak = edge == .weak && dice.chance(BattleRules.weakHitChance)
        if weak {
            damage *= 1 - BattleRules.weakHit
            weakHits.insert(t)
        } else {
            let critRate = stat(attacker, .critRate) + (edge == .strong ? BattleRules.strongCrit : 0)
            if dice.chance(min(100, critRate) / 100) {
                critical = true
                damage *= 1 + stat(attacker, .critDamage) / 100
            } else if edge == .strong, dice.chance(BattleRules.strongHitChance) {
                damage *= 1 + BattleRules.strongHit
            }
        }
        damage *= 1 + target.strongest(.weaken) / 100
        damage *= 1 - target.strongest(.strengthen) / 100
        if units[t].ward > 0 {
            damage *= 0.2
            units[t].ward -= 1
            note(units[t].index, .ward(units[t].index, left: units[t].ward))
        }
        damage *= dice.range(0.9, 1.1)
        // Someone of the target's side may take part of it.
        if let guardian = target.effects.first(where: { $0.kind == .protection }).flatMap({ p in units.firstIndex { $0.index == p.source && $0.isAlive && $0.index != target.index } }) {
            let share = damage * target.strongest(.protection) / 100
            damage -= share
            harm(guardian, share, by: a, direct: true)
        }
        if scaling == .targetHealth, target.fighter.isBoss { damage = min(damage, target.maxHealth * BattleRules.bossShareCap) }
        note(units[a].index, .damage(units[t].index, amount: damage, critical: critical, edge: weak ? .weak : critical || edge != .strong ? .even : .strong))
        let taken = harm(t, damage, by: a, direct: true)
        if attacker.side == 0, a < dealt.count { dealt[a] += taken }
        // Leech heals the one who strikes, reflect hurts them.
        if units[t].has(.leech) { mend(a, taken * BattleRules.leechShare) }
        for power in attacker.fighter.powers {
            switch power {
            case .lifesteal(let share): mend(a, taken * share)
            case .crush(let chance, let share):
                if units[t].isAlive, dice.chance(chance) {
                    let extra = units[t].maxHealth * (units[t].fighter.isBoss ? min(share, BattleRules.bossShareCap * 0.4) : share)
                    note(units[a].index, .damage(units[t].index, amount: extra, critical: false, edge: .even))
                    let more = harm(t, extra, by: a, direct: true)
                    if attacker.side == 0, a < dealt.count { dealt[a] += more }
                }
            case .onHit(let kind, let chance, let value, let turns): if units[t].isAlive { place(kind, on: t, from: a, value: value, turns: turns, chance: chance) }
            default: break
            }
        }
        for case .whenStruck(let kind, let chance, let value, let turns) in units[t].fighter.powers where units[t].isAlive && units[a].isAlive {
            place(kind, on: a, from: t, value: value, turns: turns, chance: chance)
        }
        if units[t].has(.reflect), units[a].isAlive { harm(a, taken * units[t].strongest(.reflect) / 100, by: t, direct: false) }
        if critical { passives(a, .critical) }
        if units[t].isAlive { passives(t, .struck) }
    }

    /// Takes health away, through shields and guards. Returns what was really taken.
    @discardableResult
    mutating func harm(_ t: Int, _ amount: Double, by source: Int, direct: Bool) -> Double {
        guard units[t].isAlive, amount > 0 else { return 0 }
        var left = amount
        if direct && units[t].has(.blockDamage) { return 0 }
        if let k = units[t].effects.firstIndex(where: { $0.kind == .shield }) {
            let absorbed = min(units[t].effects[k].value, left)
            units[t].effects[k].value -= absorbed
            left -= absorbed
            if units[t].effects[k].value <= 0 {
                units[t].effects.remove(at: k)
                note(units[t].index, .removed(units[t].index, .shield))
            }
        }
        if units[t].fighter.isBoss, left > 0 { left = min(left, units[t].maxHealth * BattleRules.bossBlowCap) }
        let before = units[t].fighter.health
        units[t].fighter.health = max(units[t].has(.unkillable) ? 1 : 0, before - left)
        let taken = before - units[t].fighter.health
        if !units[t].isAlive { fall(t) }
        return taken
    }

    mutating func mend(_ t: Int, _ amount: Double) {
        guard units[t].isAlive, amount > 0 else { return }
        let heal = amount * (1 - units[t].strongest(.healReduction) / 100)
        let before = units[t].fighter.health
        units[t].fighter.health = min(units[t].maxHealth, before + heal)
        if units[t].fighter.health > before { note(units[t].index, .heal(units[t].index, amount: units[t].fighter.health - before)) }
    }

    mutating func fall(_ t: Int) {
        units[t].effects = []
        units[t].meter = 0
        note(units[t].index, .falls(units[t].index))
        passives(t, .falls)
        for i in units.indices where units[i].isAlive && i != t {
            passives(i, units[i].side == units[t].side ? .allyFalls : .enemyFalls)
        }
    }

    mutating func place(_ kind: EffectKind, on t: Int, from a: Int, value: Double, turns: Int, chance: Double) {
        guard units[t].isAlive else { return }
        var effect = Effect(kind, value: value, turns: turns, source: units[a].index)
        if kind == .shield { effect.value = units[a].maxHealth * value / 100 }
        if kind == .bomb { effect.value = stat(units[a], .attack) * value }
        if kind.isBuff {
            guard dice.chance(chance), !units[t].has(.blockBuffs) else { return }
        } else {
            guard dice.chance(chance) else { return }
            if units[t].ward > 0 {
                note(units[t].index, .resisted(units[t].index, kind))
                return
            }
            if units[t].has(.blockDebuffs) || (units[t].fighter.resistsControl && BattleRules.control.contains(kind)) || !landed(t, from: a) {
                note(units[t].index, .resisted(units[t].index, kind))
                return
            }
        }
        if !kind.stacks, let k = units[t].effects.firstIndex(where: { $0.kind == kind }) {
            // The stronger or the longer stays.
            if units[t].effects[k].value < effect.value || units[t].effects[k].turns < effect.turns { units[t].effects[k] = effect }
        } else {
            if units[t].effects.filter({ $0.kind == kind }).count >= BattleRules.stackLimit { return }
            units[t].effects.append(effect)
        }
        note(units[t].index, .effect(units[t].index, kind, turns: turns))
    }

    mutating func landed(_ t: Int, from a: Int) -> Bool {
        dice.chance(BattleRules.landing(accuracy: stat(units[a], .accuracy), resistance: stat(units[t], .resistance)))
    }

    mutating func passives(_ u: Int, _ trigger: Trigger) {
        let skills = units[u].fighter.skills
        for skill in skills where skill.kind == .passive && skill.trigger == trigger {
            guard units[u].isAlive || trigger == .falls, dice.chance(skill.odds) else { continue }
            if trigger == .falls {
                // A last word: only a revive of oneself means anything now.
                for action in skill.actions {
                    if case .revive(.me, let share, let chance) = action, dice.chance(chance) {
                        units[u].fighter.health = units[u].maxHealth * share
                        note(units[u].index, .revived(units[u].index))
                    }
                }
                continue
            }
            let target = aim(u, skill)
            use(u, skill, aimedAt: target)
        }
    }
}
