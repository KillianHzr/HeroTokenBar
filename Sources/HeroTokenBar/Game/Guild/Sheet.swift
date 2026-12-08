import Foundation

/// A hero's numbers once everything is counted: level, class, gear, perks and what the company shares.
struct Sheet: Sendable {
    let stats: Stats
    /// The perks a battle reads, the plain bonuses already counted in the stats.
    let battle: [Perk]

    /// The reference hero at level one.
    static let base: [(Stat, Double)] = [(.health, 100), (.power, 10), (.armor, 20), (.ward, 20)]

    /// `shared`: the company's perks: auras, relics, boons, route, omens, hall.
    init(_ hero: Hero, shared: [Perk] = []) {
        let data = hero.heroClass.data
        let growth = Curve.power(hero.level)
        let worth = hero.rarity.heroFactor * (1 + Hero.starStep * Double(hero.stars)) * (hero.isPrismatic ? 1 + Double(Hero.prismaticBonus) / 100 : 1)
        var amounts = Stats(), bonus = Stats()
        for (stat, value) in Sheet.base { amounts[stat] = value * growth }
        // In the slots' order: a dictionary's changes from one launch to the next, and sums of decimals with it.
        for slot in Slot.allCases { for (stat, value) in hero[slot]?.mains(heroLevel: hero.level) ?? [] { amounts[stat] += value } }
        for (stat, value) in data.points { bonus[stat] += value }
        var battle: [Perk] = []
        for perk in hero.perks + shared {
            switch perk {
            case .stat(let stat, let value): bonus[stat] += value
            // A hero's own aura reaches them through `shared`, with everyone else's.
            case .aura, .foes, .flaskPower, .flasks, .recovery, .trapSense: break
            default: battle.append(perk)
            }
        }
        for perk in shared { if case .aura(let stat, let value) = perk { bonus[stat] += value } }
        var stats = bonus
        func total(_ stat: Stat, _ share: Double) -> Double { amounts[stat] * share * worth * max(0.1, 1 + bonus[stat] / 100) }
        stats[.health] = total(.health, data.health)
        stats[.power] = total(.power, data.power)
        stats[.armor] = total(.armor, data.guardShare)
        stats[.ward] = total(.ward, data.wardShare)
        self.stats = stats
        self.battle = battle
    }

    func fighter(_ hero: Hero) -> Fighter {
        Fighter(face: .hero(hero.id), level: Double(hero.level), row: hero.heroClass.row, stats: stats,
                health: stats[.health] * min(1, max(0, hero.vitality)), kit: hero.heroClass.kit, perks: battle)
    }

    // MARK: Worth

    /// How hard the hero hits, in one number: power, speed, criticals and bonuses together.
    func offense(_ heroClass: HeroClass) -> Double {
        let elements = heroClass.kit.filter(\.strikes).map(\.element)
        let elemental = elements.isEmpty ? 0 : elements.reduce(0) { $0 + stats[$1.stat] } / Double(elements.count)
        var value = stats[.power] * max(0.3, 1 + stats[.haste] / 100) * (1 + (stats[.damage] + elemental) / 100)
        value *= 1 + min(100, stats[.crit]) / 100 * (BattleRules.critBase + stats[.critDamage]) / 100
        if heroClass.role == .healer { value *= 1 + stats[.healing] / 130 }
        value *= 1 + stats[.affliction] / 500 + stats[.shielding] / 600
        for perk in battle { value *= 1 + Sheet.worth(perk).offense }
        return value
    }

    /// How much the hero takes before falling.
    func defense(_ heroClass: HeroClass, level: Int) -> Double {
        let scale = BattleRules.guardScale * Curve.power(level)
        let physical = 1 + stats[.armor] / scale, magical = 1 + stats[.ward] / scale
        var value = stats[.health] * (physical * 0.55 + magical * 0.45)
        value /= (1 - min(BattleRules.maxToughness, stats[.toughness]) / 100) * (1 - min(BattleRules.maxEvasion, stats[.evasion]) / 100)
        value *= 1 + stats[.leech] / 60 + stats[.regen] / 30 + stats[.thorns] / 600
        for perk in battle { value *= 1 + Sheet.worth(perk).defense }
        return value
    }

    /// One number to compare two heroes or two pieces of gear on the same hero.
    func rating(_ heroClass: HeroClass, level: Int) -> Double {
        let share = heroClass.role.offense
        return pow(offense(heroClass), share) * pow(defense(heroClass, level: level) / 12, 1 - share)
    }

    /// A rough worth for what the numbers do not show.
    static func worth(_ perk: Perk) -> (offense: Double, defense: Double) {
        switch perk {
        case .versus(let against, let v):
            let share: Double = switch against {
            case .condition: 0.5
            case .family: 0.12
            case .bosses: 0.22
            case .elites: 0.35
            case .wounded: 0.35
            case .healthy: 0.3
            }
            return (v / 100 * share, 0)
        case .skillPower(let slot, let v): return (v / 100 * [0.4, 0.22, 0.22, 0.25][slot.rawValue], 0)
        case .skillHaste(let slot, let v): return (v / 100 * [0, 0.2, 0.2, 0.25][slot.rawValue], 0)
        case .skillInflicts(_, let condition, let seconds, let m, let chance):
            if condition.isDamaging { return (m / 100 * min(seconds, 6) / 2.5 * chance / 100, 0) }
            if condition.isDisabling { return (0.02, seconds * chance / 100 * 0.12) }
            return (m / 100 * chance / 100 * 0.3, m / 100 * chance / 100 * 0.2)
        case .skillSpreads(_, let v): return (max(0.05, v / 100 * 0.45 - 0.08), 0)
        case .desperate(let stat, let v): return stat == .toughness || stat == .evasion || stat == .regen ? (0, v / 100 * 0.4) : (v / 100 * 0.25, 0.01)
        case .secondWind(let v): return (0.02, 0.06 + v / 100 * 0.25)
        case .imbue: return (0.02, 0)
        case .on(let moment, let chance, let reaction):
            let often = chance / 100 * (moment == .crit || moment == .hurt ? 1 : moment == .heal || moment == .dodge ? 0.8 : moment == .allyFalls ? 0.15 : 0.45)
            switch reaction {
            case .mend(let v), .shield(let v): return (0, often * v / 100 * 1.6)
            case .mendAll(let v), .shieldAll(let v): return (0, often * v / 100 * 3)
            case .gain(let c, _, let v): return c == .might || c == .swift ? (often * v / 100 * 0.6, 0) : (0, often * v / 100 * 0.6)
            case .gainAll(let c, _, let v): return c == .might || c == .swift ? (often * v / 100 * 1.2, 0) : (0, often * v / 100 * 1.2)
            case .inflict(let c, let s, let v): return c.isDamaging ? (often * v / 100 * s / 4, 0) : (often * 0.05, often * 0.12)
            case .inflictAll(let c, let s, let v): return c.isDamaging ? (often * v / 100 * s / 2.5, 0) : (often * 0.08, often * 0.2)
            case .strike(_, let v): return (often * v / 100 * 0.35, 0)
            case .strikeAll(_, let v): return (often * v / 100 * 0.6, 0)
            case .quicken(let s): return (often * s / 100, 0)
            }
        default: return (0, 0)
        }
    }
}
