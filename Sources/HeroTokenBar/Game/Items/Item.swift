import Foundation

/// One piece of equipment.
struct Item: Codable, Sendable, Equatable, Identifiable {
    var id: String
    var base: String
    var level: Int
    var rarity: Rarity
    var affixes: [Affix] = []
    /// The unique item it is (`Unique`), the set it belongs to (`GearSet`).
    var uniqueID: String?
    var setID: String?
    /// How many times it was tempered at the forge.
    var temper = 0
    /// Kept whatever happens: never salvaged by the steward.
    var isLocked = false
    /// Not looked at yet.
    var isNew = true

    var kind: ItemBase { ItemBase.byID[base] ?? ItemBase.all[0] }
    var slot: Slot { kind.slot }
    var look: Int { ItemBase.look(rarity) }

    var icon: String { uniqueData?.icon ?? kind.icon(look) }

    var uniqueData: Unique? { uniqueID.flatMap { Unique.byID[$0] } }
    var setData: GearSet? { setID.flatMap { GearSet.byID[$0] } }

    var name: String {
        if let uniqueData { return uniqueData.name.text }
        let noun = kind.noun
        if let setData { return tr("\(setData.name.en) \(noun.en)", "\(noun.fr) \(setData.of)") }
        let (material, cycle) = kind.material(level: level)
        let numeral = cycle > 0 ? " " + Item.roman(cycle + 1) : ""
        let suffix = affixes.first?.kind.entry.suffix
        return tr("\(material.en) \(noun.en)\(numeral)\(suffix.map { " " + $0.en } ?? "")",
                  "\(noun.fr) \(material.fr)\(numeral)\(suffix.map { " " + $0.fr } ?? "")")
    }

    static func roman(_ value: Int) -> String {
        var left = max(1, min(value, 3999)), out = ""
        for (amount, text) in [(1000, "M"), (900, "CM"), (500, "D"), (400, "CD"), (100, "C"), (90, "XC"), (50, "L"), (40, "XL"),
                               (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")] {
            while left >= amount {
                out += text
                left -= amount
            }
        }
        return out
    }

    /// What each temper adds to the main stats.
    static let temperStep = 0.05

    /// A hero draws from an item at most what it gives this many levels above their own.
    static let reach = 8

    var mains: [(Stat, Double)] { mains(heroLevel: .max) }

    /// The piece's own stats in these hands: amounts, before the class and the bonuses.
    func mains(heroLevel: Int) -> [(Stat, Double)] {
        let drawn = heroLevel < level - Item.reach ? heroLevel + Item.reach : level
        let factor = Curve.power(drawn) * rarity.itemFactor * (1 + Item.temperStep * Double(temper))
        return slot.mains.map { stat, amount in
            var value = amount * factor
            switch (kind.weight, stat) {
            case (.heavy?, .armor): value *= 1.35
            case (.heavy?, .ward): value *= 0.75
            case (.light?, .armor): value *= 0.6
            case (.light?, .ward): value *= 1.35
            default: break
            }
            return (stat, value)
        }
    }

    /// Everything it gives besides, its unique power included; a set's bonuses are counted for the hero.
    var perks: [Perk] { affixes.map { $0.perk(level: level) } + (uniqueData?.perks ?? []) }

    /// How close its properties are to their best, 0 to 1. Nil without any.
    var quality: Double? { affixes.isEmpty ? nil : affixes.reduce(0) { $0 + $1.roll } / Double(affixes.count) }
}
