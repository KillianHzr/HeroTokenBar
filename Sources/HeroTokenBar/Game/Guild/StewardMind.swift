import Foundation

/// How the steward chooses: good answers, never the only ones.
enum StewardMind {
    /// The way that suits the default way and the company's health.
    static func route(_ options: [String], stance: Stance, vigor: Double) -> String {
        func worth(_ id: String) -> Double {
            guard let route = Route.byID[id] else { return -10 }
            let risk = Double(route.risk), reward = Double(route.reward)
            let tired = vigor < 0.55 ? 1.6 : 1
            switch stance {
            case .careful: return reward * 0.5 - risk * 1.4 * tired
            case .steady: return reward - risk * 0.7 * tired
            case .bold: return reward * 1.5 - risk * 0.15 * tired
            }
        }
        return options.max { worth($0) < worth($1) } ?? Route.all[0].id
    }

    /// The blessing that helps these four the most.
    static func boon(_ options: [String], for state: GuildState) -> String {
        let heroes = state.marching
        func worth(_ id: String) -> Double { (Boon.byID[id]?.perks ?? []).reduce(0) { $0 + value($1, for: heroes) } }
        return options.max { worth($0) < worth($1) } ?? Boon.all[0].id
    }

    /// The relic that helps most at the rank it would reach, one already carried counting for what it adds.
    static func relic(_ options: [String], for state: GuildState) -> String {
        let heroes = state.marching
        func worth(_ id: String) -> Double {
            guard let relic = Relic.byID[id] else { return 0 }
            let rank = state.relics[id]?.rank ?? 0
            let gain = Relic.factor(rank: rank + 1) - (rank > 0 ? Relic.factor(rank: rank) * 0.6 : 0)
            return relic.perks.reduce(0) { $0 + value($1, for: heroes) } * gain * (state.carried.contains(id) ? 1.3 : 1)
        }
        return options.max { worth($0) < worth($1) } ?? options[0]
    }

    /// The best relics to carry.
    static func loadout(_ state: GuildState) -> [String] {
        let heroes = state.marching
        func worth(_ id: String) -> Double {
            (Relic.byID[id]?.perks(rank: state.relics[id]?.rank ?? 1) ?? []).reduce(0) { $0 + value($1, for: heroes) }
        }
        let scored = state.relics.keys.sorted().map { ($0, worth($0)) }
        return scored.sorted { ($0.1, $1.0) > ($1.1, $0.0) }.prefix(state.relicSlots).map(\.0)
    }

    /// What a shared perk is worth to these heroes, in percent of their strength, roughly.
    static func value(_ perk: Perk, for heroes: [Hero]) -> Double {
        let count = Double(max(1, heroes.count))
        switch perk {
        case .aura(let stat, let v), .stat(let stat, let v):
            if let element = stat.element {
                let users = heroes.filter { hero in hero.heroClass.kit.contains { $0.strikes && $0.element == element } }.count
                return v * 0.75 * Double(users) / count
            }
            switch stat {
            case .power, .damage: return v
            case .health: return v * 0.85
            case .armor, .ward: return v * 0.2
            case .haste: return v * 1.1
            case .crit: return v * 0.9
            case .critDamage: return v * 0.2
            case .evasion: return v * 1.1
            case .leech: return v * 1.6
            case .toughness: return v * 1.2
            case .healing: return v * (heroes.contains { $0.heroClass.role == .healer } ? 0.5 : 0.05)
            case .shielding: return v * 0.15
            case .affliction: return v * 0.12 * Double(heroes.filter { [.reaver, .shadowblade, .pyromancer, .occultist].contains($0.heroClass) }.count)
            case .thorns: return v * 0.12
            case .regen: return v * 3
            case .gold: return v * 0.16
            case .luck: return v * 0.4
            case .insight: return v * 0.4
            default: return v * 0.1
            }
        case .foes(let stat, let v): return -v * (stat == .power || stat == .damage ? 1.1 : stat == .health ? 0.9 : stat == .haste ? 1.1 : 0.2)
        case .flasks(let n): return Double(n) * 5
        case .flaskPower(let v): return v * 0.12
        case .recovery(let v): return v * 1.1
        case .trapSense(let v): return v * 0.06
        default:
            let worth = Sheet.worth(perk)
            return (worth.offense + worth.defense) * 100
        }
    }

    /// The talent of a tier that raises the hero's worth the most.
    static func talent(_ hero: Hero, tier: Int) -> Int {
        func rating(_ pick: Int) -> Double {
            var copy = hero
            copy.talents[tier] = pick
            let shared = copy.heroClass.data.talents[tier][pick].perks.filter(\.isShared)
            let sheet = Sheet(copy, shared: shared.filter { if case .aura = $0 { return true }; return false })
            let team = shared.reduce(0) { $0 + value($1, for: [hero]) }
            return sheet.rating(hero.heroClass, level: hero.level) * (1 + team / 60)
        }
        return hero.heroClass.data.talents[tier].indices.max { rating($0) < rating($1) } ?? 0
    }

    /// Where the next mastery point goes: the class's two strengths first, the others now and then.
    static func mastery(_ hero: Hero) -> Mastery {
        let order: [Mastery] = switch hero.heroClass.role {
        case .tank: [.vigor, .resolve, .might, .tempo, .finesse]
        case .healer, .support: [.might, .vigor, .tempo, .resolve, .finesse]
        default: [.might, .finesse, .vigor, .tempo, .resolve]
        }
        let weights: [Double] = [1, 0.8, 0.5, 0.35, 0.2]
        return zip(order, weights).max { a, b in
            a.1 / Double(1 + (hero.masteries[a.0.rawValue] ?? 0)) < b.1 / Double(1 + (hero.masteries[b.0.rawValue] ?? 0))
        }!.0
    }

    /// How much better (or worse) an item would make the hero, as a share of their worth.
    static func improvement(_ item: Item, on hero: Hero, before known: Double? = nil) -> Double {
        guard item.kind.fits(hero.heroClass) else { return -1 }
        let before = known ?? Sheet(hero).rating(hero.heroClass, level: hero.level)
        var copy = hero
        copy[item.slot] = item
        let shared = Sheet(copy).rating(hero.heroClass, level: hero.level)
        // What an item does for the others counts too.
        let given = item.perks.filter(\.isShared).reduce(0) { $0 + value($1, for: [hero]) }
        let taken = (hero[item.slot]?.perks ?? []).filter(\.isShared).reduce(0) { $0 + value($1, for: [hero]) }
        return shared / max(0.0001, before) - 1 + (given - taken) / 160
    }

    /// The hero in plain clothes of their level: what they are worth without their finds.
    static func bare(_ hero: Hero) -> Hero {
        var bare = hero
        for slot in Slot.allCases {
            guard let base = ItemBase.all.first(where: { $0.slot == slot && $0.fits(hero.heroClass) }) else { continue }
            bare[slot] = Item(id: "", base: base.id, level: hero.level, rarity: .fine)
        }
        return bare
    }

    /// A hero's worth, gear aside.
    static func promise(_ hero: Hero) -> Double { strength(bare(hero)) }

    /// A hero's worth as they are dressed: how much better than an ordinary hero of the same trade in plain clothes, so
    /// that a healer and a fighter can be compared.
    static func strength(_ hero: Hero) -> Double { strength(hero, against: ordinary(hero)) }

    /// The same, the ordinary hero being known: they do not change with the clothes.
    static func strength(_ hero: Hero, against ordinary: Double) -> Double {
        let gifts = hero.perks.filter(\.isShared).reduce(0) { $0 + value($1, for: [hero]) }
        return Sheet(hero).rating(hero.heroClass, level: hero.level) / ordinary * (1 + gifts / 150) * Curve.power(hero.level)
    }

    static func ordinary(_ hero: Hero) -> Double {
        var plain = bare(hero)
        plain.cast = Cast.nobody(hero.heroClass).id
        plain.stars = 0
        plain.talents = [nil, nil, nil, nil]
        plain.masteries = [:]
        plain.isPrismatic = false
        return Sheet(plain).rating(hero.heroClass, level: hero.level)
    }

    /// Those of the team this hero would be stronger than, were they all of the same level: who is worth training.
    static func outgrown(by hero: Hero, _ team: [Hero]) -> [Hero] {
        let level = max(hero.level, team.map(\.level).max() ?? 1)
        func grown(_ hero: Hero) -> Double {
            var copy = hero
            copy.level = level
            copy.masteries = [:]
            copy.talents = [nil, nil, nil, nil]
            return promise(copy)
        }
        let mine = grown(hero)
        return team.filter { $0.id != hero.id && mine > grown($0) * 1.03 }
    }

    /// What four are worth together, not each alone. A front that holds and someone who mends count for much.
    static func teamWorth(_ team: [(Hero, Double)]) -> Double {
        let classes = team.map(\.0.heroClass)
        var worth = team.reduce(0) { $0 + $1.1 }
        let front = classes.filter { $0.row == .front }.count
        let tanks = classes.filter { $0.role == .tank }.count, menders = classes.filter { $0.role == .healer }.count
        if front == 0 { worth *= 0.7 }
        if front == team.count, team.count > 2 { worth *= 0.9 }
        if tanks > 0 { worth *= 1.28 } else if classes.contains(.monk) || classes.contains(.reaver) { worth *= 1.06 }
        if tanks > 1 { worth *= 0.9 }
        if menders > 0 { worth *= 1.3 } else if classes.contains(.monk) || classes.contains(.occultist) || classes.contains(.frostweaver) { worth *= 1.08 }
        if menders > 1 { worth *= 0.88 }
        if classes.contains(where: { $0.role == .support }) { worth *= 1.07 }
        // The same trade twice is half a trade.
        worth *= pow(0.82, Double(classes.count - Set(classes).count))
        return worth
    }
}
