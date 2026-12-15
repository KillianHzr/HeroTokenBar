import Foundation

/// The numbers of a battle. Measured on Raid's (docs/research/raid-mechanics.md), then tuned by the balance simulation.
public enum BattleRules {
    /// A turn is taken when the meter reaches this.
    public static let meterFull = 100.0
    /// What each point of speed adds to the meter at each tick.
    public static let meterPerSpeed = 0.07
    /// Turns in all before the battle is lost: none should come close.
    public static let turnLimit = 400
    /// Below this share of health, a healer heals rather than strikes.
    public static let healBelow = 0.6
    /// A strong attacker crits this much more often, and a blow that does not crit may land strong (+30%).
    public static let strongCrit = 15.0
    public static let strongHitChance = 0.4
    public static let strongHit = 0.3
    /// A weak attacker's blows land weak this often: 30% less, never critical, no debuff.
    public static let weakHitChance = 0.35
    public static let weakHit = 0.3
    /// Leech gives back this share of the damage dealt to its bearer.
    public static let leechShare = 0.18
    /// No more of one stacking effect than this on someone.
    public static let stackLimit = 10
    /// No single blow takes more than this share of a boss's health.
    public static let bossBlowCap = 1.0
    /// What bosses never suffer.
    public static let control: Set<EffectKind> = [.stun, .freeze, .sleep, .fear, .provoke, .silence]

    /// What is left of a blow after the target's defense: defense never takes more than 85% away.
    public static func mitigation(defense: Double) -> Double { 1 - 0.85 * (1 - exp(-max(0, defense) / 1_500)) }

    /// The chance a debuff lands, from the caster's accuracy and the target's resistance: never under 3%, never over 97%.
    public static func landing(accuracy: Double, resistance: Double) -> Double {
        let d = (accuracy - resistance) / 100
        return d > -0.3 ? 0.97 - 0.27 * exp(-6 * (d + 0.3)) : 0.03 + 0.67 * exp(3 * (d + 0.3))
    }

    /// A share of the target's health never counts more than this share of a boss's health in one blow.
    public static let bossShareCap = 0.1
}
