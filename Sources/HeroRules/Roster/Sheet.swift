import Foundation

/// What lifts every hero of a player beyond their own: the hall, the index, the team's leader, where they fight.
public struct Boosts: Sendable, Hashable {
    /// Percent for health, attack and defense, points for the others, by affinity.
    public var hall: [Affinity: Stats]
    /// The index's bonuses, by faction.
    public var index: [String: Stats]
    public var lead: Lead?
    public var place: Lead.Place

    public init(hall: [Affinity: Stats] = [:], index: [String: Stats] = [:], lead: Lead? = nil, place: Lead.Place = .campaign) {
        self.hall = hall
        self.index = index
        self.lead = lead
        self.place = place
    }

    public static let none = Boosts()
}

/// A hero's numbers once everything is counted.
public struct Sheet: Sendable, Hashable {
    public let stats: Stats
    public let powers: [Power]
    /// The sets complete on the hero, and how many times.
    public let sets: [GearSet: Int]

    public init(_ hero: Hero, gear: [Piece], boosts: Boosts = .none) {
        let data = hero.data
        var base = data.base
        let growth = Growth.factor(stars: hero.stars, level: hero.level) * (1 + Growth.ascensionStep * Double(hero.ascension))
        for stat in Growth.growing { base[stat] = (base[stat] * growth).rounded() }
        var share = Stats(), flat = Stats(), powers: [Power] = []
        func add(_ bonus: Bonus) {
            switch bonus.kind {
            case .flat(let stat): flat[stat] += bonus.value
            case .share(let stat): share[stat] += bonus.value
            }
        }
        for piece in gear {
            add(Bonus(piece.main, piece.mainValue))
            piece.subs.forEach(add)
        }
        var sets: [GearSet: Int] = [:]
        for (set, times) in GearSet.complete(gear) {
            sets[set] = times
            for _ in 0..<times {
                set.stats.forEach(add)
                if let power = set.power { powers.append(power) }
            }
        }
        for (stat, value) in Mastery.bonuses(hero.masteries) { if Growth.growing.contains(stat) || stat == .speed { share[stat] += value } else { flat[stat] += value } }
        powers += Mastery.powers(hero.masteries)
        if let hall = boosts.hall[data.affinity] {
            for stat in Stat.allCases where hall[stat] != 0 { if Growth.growing.contains(stat) { share[stat] += hall[stat] } else { flat[stat] += hall[stat] } }
        }
        if let index = boosts.index[data.faction] {
            for stat in Stat.allCases where index[stat] != 0 { if Growth.growing.contains(stat) { share[stat] += index[stat] } else { flat[stat] += index[stat] } }
        }
        if let lead = boosts.lead, lead.place == .everywhere || lead.place == boosts.place, lead.affinity == nil || lead.affinity == data.affinity {
            if Growth.growing.contains(lead.stat) { share[lead.stat] += lead.value } else if lead.stat == .speed { share[.speed] += lead.value } else { flat[lead.stat] += lead.value }
        }
        var stats = Stats()
        for stat in Stat.allCases {
            stats[stat] = (base[stat] * (1 + share[stat] / 100) + flat[stat]).rounded()
        }
        self.stats = stats
        self.powers = powers
        self.sets = sets
    }

    public func fighter(_ hero: Hero, health share: Double = 1) -> Fighter {
        var fighter = Fighter(face: hero.data.id, name: hero.data.name, affinity: hero.data.affinity, level: hero.level, stats: stats, skills: hero.skills)
        fighter.health = stats[.health] * max(0, min(1, share))
        fighter.powers = powers
        return fighter
    }

    /// One number for how strong a hero is, as the screens show it.
    public var power: Double {
        let offense = stats[.attack] * (1 + min(100, stats[.critRate]) / 100 * stats[.critDamage] / 100)
        let defense = stats[.health] * (1 + stats[.defense] / 1_000)
        return ((offense * 6 + defense * 0.35) * (stats[.speed] / 100) + (stats[.accuracy] + stats[.resistance]) * 4).rounded()
    }
}
