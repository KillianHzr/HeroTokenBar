import Foundation

/// Who a skill is aimed at when it is used.
public enum Aim: String, Codable, Sendable {
    case enemy, enemies, ally, allies, me
}

/// Who an action of the skill reaches.
public enum Reach: String, Codable, Sendable {
    /// Whoever the skill was aimed at.
    case aimed
    case allies, enemies, me
    /// One enemy, drawn for each hit.
    case randomEnemy
    /// The ally with the least health left, by share.
    case weakestAlly
    /// The fallen of the caster's side.
    case fallenAllies
}

/// What a blow is worth: a multiple of one of the caster's stats, or of the target's maximum health.
public enum Scaling: String, Codable, Sendable {
    case attack, defense, health, targetHealth
}

/// One thing a skill does. A skill is a list of them, done in order.
public enum Action: Sendable, Hashable, Codable {
    /// Damage: `multiplier` of the caster's stat per hit.
    case hit(Reach, Scaling, multiplier: Double, hits: Int)
    /// Heals a share of the caster's maximum health.
    case heal(Reach, share: Double)
    /// Puts a buff or a debuff, for so many turns, with this chance (a debuff may still be resisted).
    case apply(EffectKind, Reach, value: Double, turns: Int, chance: Double)
    /// Takes buffs off.
    case strip(Reach, count: Int, chance: Double)
    /// Takes debuffs off.
    case cleanse(Reach, count: Int)
    /// Fills (or empties, when negative) the turn meter, in percent.
    case meter(Reach, delta: Double, chance: Double)
    /// The caster acts again at once.
    case extraTurn(chance: Double)
    /// Takes turns off (or adds them to) the cooldowns of the skills of those reached.
    case cooldowns(Reach, delta: Int)
    /// Brings the fallen back with a share of their health.
    case revive(Reach, share: Double, chance: Double)
    /// Lengthens (or shortens) the effects already there.
    case extend(Reach, buffs: Bool, turns: Int)
}

public enum SkillKind: String, Codable, Sendable {
    /// Always ready.
    case basic
    /// Ready again after its cooldown.
    case active
    /// Acts on its own when its moment comes.
    case passive
}

/// When a passive skill acts.
public enum Trigger: String, Codable, Sendable {
    case battleStart, turnStart, struck, allyFalls, falls, enemyFalls, critical
}

/// What the skill gains with its levels (skill books).
public enum Upgrade: Sendable, Hashable, Codable {
    case damage(Double)
    case chance(Double)
    case heal(Double)
    case cooldown
}

public struct SkillData: Sendable, Hashable, Codable, Identifiable {
    public var id: String
    public var name: Phrase
    public var kind: SkillKind
    /// Turns before it is ready again, once used.
    public var cooldown: Int
    public var aim: Aim
    public var actions: [Action]
    public var trigger: Trigger?
    /// Chance that a passive acts when its moment comes.
    public var odds: Double
    public var upgrades: [Upgrade]

    public init(id: String, name: Phrase, kind: SkillKind, cooldown: Int = 0, aim: Aim = .enemy, actions: [Action], trigger: Trigger? = nil, odds: Double = 1, upgrades: [Upgrade] = []) {
        self.id = id
        self.name = name
        self.kind = kind
        self.cooldown = cooldown
        self.aim = aim
        self.actions = actions
        self.trigger = trigger
        self.odds = odds
        self.upgrades = upgrades
    }

    /// The skill at this level (1 is the first): upgrades applied in order.
    public func at(level: Int) -> SkillData {
        guard level > 1 else { return self }
        var out = self, damage = 0.0, chance = 0.0, heal = 0.0
        for upgrade in upgrades.prefix(level - 1) {
            switch upgrade {
            case .damage(let v): damage += v
            case .chance(let v): chance += v
            case .heal(let v): heal += v
            case .cooldown: out.cooldown = max(1, out.cooldown - 1)
            }
        }
        out.actions = actions.map { action in
            switch action {
            case .hit(let reach, let scaling, let m, let hits): .hit(reach, scaling, multiplier: m * (1 + damage), hits: hits)
            case .heal(let reach, let share): .heal(reach, share: share * (1 + heal))
            case .apply(let kind, let reach, let value, let turns, let c): .apply(kind, reach, value: value, turns: turns, chance: min(1, c + chance))
            case .strip(let reach, let count, let c): .strip(reach, count: count, chance: min(1, c + chance))
            case .meter(let reach, let delta, let c): .meter(reach, delta: delta, chance: min(1, c + chance))
            case .extraTurn(let c): .extraTurn(chance: min(1, c + chance))
            case .revive(let reach, let share, let c): .revive(reach, share: share * (1 + heal), chance: min(1, c + chance))
            default: action
            }
        }
        return out
    }
}

/// A leader's gift to the whole team, in some places only.
public struct Lead: Sendable, Hashable, Codable {
    public enum Place: String, Codable, Sendable { case everywhere, campaign, dungeons, arena, colossus, tower, trials }
    public var stat: Stat
    /// Percent, or points for speed, accuracy and resistance.
    public var value: Double
    public var place: Place
    /// Only heroes of this affinity, when set.
    public var affinity: Affinity?

    public init(stat: Stat, value: Double, place: Place = .everywhere, affinity: Affinity? = nil) {
        self.stat = stat
        self.value = value
        self.place = place
        self.affinity = affinity
    }
}
