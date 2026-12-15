import Foundation

/// Foes are heroes of the roster too, at a strength measured in tiers: tier 60 is a six-star hero at level 60 in good
/// gear; past it they keep growing.
public enum Foes {
    /// Stars and level a foe of this tier shows.
    public static func standing(_ tier: Double) -> (stars: Int, level: Int) {
        let level = max(1, Int(tier.rounded()))
        return (min(6, max(1, (min(level, 60) - 1) / 10 + 1)), level)
    }

    /// What its gear would add, as a share of its stats.
    public static func outfit(_ tier: Double) -> Double { 1 + 0.85 * min(1, max(0, tier) / 60) + 0.045 * max(0, tier - 60) }

    public static func make(_ data: HeroData, tier: Double, boss: Bool = false, health: Double = 1) -> Fighter {
        let (stars, level) = standing(tier)
        var stats = data.base
        let growth = Growth.factor(stars: stars, level: min(level, Growth.cap(stars: stars))) * outfit(tier)
        for stat in Growth.growing { stats[stat] = (stats[stat] * growth).rounded() }
        stats[.speed] = (stats[.speed] + min(60, tier * 0.45)).rounded()
        stats[.accuracy] += min(250, tier * 2.2)
        stats[.resistance] += min(250, tier * 2)
        stats[.critRate] += min(30, tier * 0.3)
        stats[.critDamage] += min(80, tier * 0.8)
        if boss { stats[.health] *= 4 * health }
        let skillLevels = min(5, Int(tier / 15) + 1)
        var fighter = Fighter(face: data.id, name: data.name, affinity: data.affinity, level: level, stats: stats,
                              skills: data.skills.map { $0.at(level: skillLevels) }, isBoss: boss, resistsControl: boss)
        fighter.health = stats[.health]
        return fighter
    }

    /// Foes of a place: drawn from these factions, the rarer the deeper, the same for the same seed.
    public static func pick(_ count: Int, factions: [String], tier: Double, seed: UInt64, rareFloor: Rarity = .common) -> [HeroData] {
        var dice = Dice(seed, 0xF0E5)
        var pool = Roster.all.filter { !$0.isBoss && (factions.isEmpty || factions.contains($0.faction)) && $0.rarity >= rareFloor }
        // The outer ones are all bosses: their trial is fought against them.
        if pool.isEmpty { pool = Roster.all.filter { factions.contains($0.faction) } }
        guard !pool.isEmpty else { return [] }
        let top = min(Rarity.legendary.rawValue, Int(tier / 14))
        // One foe of epic or better at most: a wave's strength rests on its tier, never on the luck of the draw (two
        // legendaries and two epics in one wave held a team of six stars for weeks, between two easy stages).
        var strong = 0
        return (0..<count).map { _ in
            var wanted = dice.roll(top + 1)
            if strong > 0 { wanted = min(wanted, Rarity.rare.rawValue) }
            var fits = pool.filter { $0.rarity.rawValue <= max(wanted, rareFloor.rawValue) }
            if strong > 0, fits.contains(where: { $0.rarity < .epic }) { fits.removeAll { $0.rarity >= .epic } }
            let foe = dice.pick(fits.isEmpty ? pool : fits)
            if foe.rarity >= .epic { strong += 1 }
            return foe
        }
    }

    /// The bosses of the pack, kept for the places that need one.
    public static let bosses: [HeroData] = Roster.all.filter(\.isBoss)
}
