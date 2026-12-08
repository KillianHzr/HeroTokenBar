import Foundation

/// How rare a hero, an item or a relic is. Shown by its color and always by its number of pips too.
enum Rarity: Int, Codable, CaseIterable, Sendable, Comparable {
    case common, fine, rare, epic, legendary, mythic

    static func < (lhs: Rarity, rhs: Rarity) -> Bool { lhs.rawValue < rhs.rawValue }

    var name: Phrase {
        switch self {
        case .common: Phrase("Common", "Commun")
        case .fine: Phrase("Fine", "Soigné")
        case .rare: Phrase("Rare", "Rare")
        case .epic: Phrase("Epic", "Épique")
        case .legendary: Phrase("Legendary", "Légendaire")
        case .mythic: Phrase("Mythic", "Mythique")
        }
    }

    var pips: Int { rawValue + 1 }

    /// What an item's main stats are multiplied by.
    var itemFactor: Double { [1, 1.1, 1.22, 1.36, 1.52, 1.75][rawValue] }

    /// How many random properties an item has.
    var affixes: Int { [0, 1, 2, 3, 4, 5][rawValue] }

    /// What a hero's stats are multiplied by.
    var heroFactor: Double { [1, 1, 1, 1.14, 1.34, 1.6][rawValue] }
}
