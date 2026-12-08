import Foundation

/// Draws what the Delve gives: items, relics, heroes.
enum LootMaker {
    /// Out of a hundred finds, without any luck.
    static let odds: [Double] = [47, 33, 14.5, 4.6, 0.75, 0.035]
    /// A legendary comes at the latest after this many finds.
    static let patience = 120

    /// Luck weighs more the rarer the thing.
    static func weights(luck: Double, atLeast least: Rarity = .common) -> [(Rarity, Double)] {
        let factor = max(0.2, 1 + luck / 100)
        return Rarity.allCases.map { rarity in
            let boost = [1, 1, 1, 1.25, 1.45, 1.6][rarity.rawValue]
            let weight = odds[rarity.rawValue] * (rarity >= .rare ? pow(factor, boost) : 1)
            return (rarity, rarity >= least ? weight : 0)
        }
    }

    /// `wearer`: the drop leans toward this class. `state` keeps the count toward a sure legendary.
    static func item(level: Int, luck: Double, atLeast least: Rarity = .common, for wearer: HeroClass?, state: inout GuildState,
                     dice: inout Dice) -> Item {
        var rarity = dice.weighted(weights(luck: luck, atLeast: least))
        state.tally.sinceLegendary += 1
        if state.tally.sinceLegendary >= patience, rarity < .legendary { rarity = .legendary }
        if rarity >= .legendary { state.tally.sinceLegendary = 0 }
        return item(level: level, rarity: rarity, for: wearer, id: state.makeID("i"), dice: &dice)
    }

    static func item(level: Int, rarity: Rarity, for wearer: HeroClass?, slot chosen: Slot? = nil, id: String, dice: inout Dice) -> Item {
        let heroClass = wearer ?? dice.pick(HeroClass.allCases)
        let slot = chosen ?? dice.weighted([(Slot.weapon, 1.3), (.helm, 1), (.armor, 1), (.gloves, 1), (.boots, 1), (.charm, 1.1)])
        if rarity >= .legendary {
            let fitting = Unique.all.filter { $0.kind.slot == slot && $0.kind.fits(heroClass) }
            if !fitting.isEmpty {
                let unique = dice.pick(fitting)
                var item = Item(id: id, base: unique.base, level: level, rarity: rarity)
                item.uniqueID = unique.id
                item.affixes = affixes(rarity.affixes - 1, slot: slot, for: heroClass, dice: &dice)
                return item
            }
        }
        let base = dice.pick(ItemBase.all.filter { $0.slot == slot && $0.fits(heroClass) })
        var item = Item(id: id, base: base.id, level: level, rarity: rarity)
        if rarity >= .epic, GearSet.slots.contains(slot), dice.chance(0.4) {
            item.setID = dice.pick(GearSet.all.filter { $0.weight == heroClass.data.armor }).id
        }
        item.affixes = affixes(rarity.affixes, slot: slot, for: heroClass, dice: &dice)
        return item
    }

    static func affixes(_ count: Int, slot: Slot, for heroClass: HeroClass, besides: [Affix.Kind] = [], dice: inout Dice) -> [Affix] {
        var pool = Affix.Kind.allCases.filter { $0.entry.slots.contains(slot) && !besides.contains($0) }
        var out: [Affix] = []
        while out.count < count, !pool.isEmpty {
            let kind = dice.weighted(pool.map { ($0, 0.12 + $0.appeal(to: heroClass)) })
            pool.removeAll { $0 == kind }
            // Good rolls are common enough, perfect ones are not.
            out.append(Affix(kind: kind, roll: (max(dice.unit(), dice.unit() * 0.9) * 100).rounded() / 100))
        }
        return out
    }

    /// Essence an item gives back.
    static func salvage(_ item: Item, forge: Int) -> Double {
        let base = [1, 2, 5, 14, 45, 140][item.rarity.rawValue]
        return (Double(base) * (1 + Double(item.level) / 40) * (1 + 0.5 * Double(item.temper)) * (1 + 0.05 * Double(forge))).rounded(.up)
    }

    // MARK: Relics

    static func relics(_ count: Int, luck: Double, state: GuildState, dice: inout Dice) -> [String] {
        let factor = max(0.2, 1 + luck / 100)
        var pool = Relic.all
        var out: [String] = []
        while out.count < count, !pool.isEmpty {
            let relic = dice.weighted(pool.map { relic -> (Relic, Double) in
                let weight: Double = switch relic.rarity {
                case .common, .fine: 50 / 8
                case .rare: 34 / 12 * pow(factor, 0.5)
                case .epic: 14 / 8 * factor
                default: 4 / 6 * pow(factor, 1.3)
                }
                // One already carried is welcome a little more often: ranks are what builds are made of.
                return (relic, weight * (state.carried.contains(relic.id) ? 1.6 : 1))
            })
            pool.removeAll { $0.id == relic.id }
            out.append(relic.id)
        }
        return out
    }

    // MARK: Heroes

    /// Someone of this trade and rank, or the nearest there is: rivals, founders and tests.
    static func hero(rarity: Rarity, level: Int, classes: [HeroClass] = HeroClass.allCases, id: String, now: Date, dice: inout Dice) -> Hero {
        let heroClass = dice.pick(classes), wanted = max(.rare, rarity)
        var hero = Hero(id: id, cast: dice.pick(Cast.of(heroClass).filter { $0.rarity == wanted }).id)
        hero.level = max(1, level)
        hero.joined = now
        return hero
    }
}
