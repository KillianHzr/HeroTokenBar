import Foundation

struct Monster: Sendable, Identifiable {
    let id: String
    let name: Phrase
    let family: Family
    let archetype: Archetype
    let element: Element
    let lore: Phrase
    /// How often it shows itself among its neighbours.
    var rarity = Rarity.common
    /// A boss has its own moves.
    var moves: [BossMove] = []

    var art: String { "monster/\(id)" }

    /// The name inside a sentence: "beat the Landlord", "battre le Propriétaire".
    var called: Phrase {
        func small(_ name: String, _ articles: [String]) -> String { articles.contains { name.hasPrefix($0) } ? Perk.lowered(name) : name }
        return Phrase(small(name.en, ["The "]), small(name.fr, ["Le ", "La ", "Les ", "L'"]))
    }
    var isBoss: Bool { !moves.isEmpty }

    /// Out of its neighbours', how many of the creatures met are of its kind.
    var frequency: Double { [.common: 100, .fine: 42, .rare: 6, .epic: 0.9][rarity] ?? 100 }

    var kit: [Skill] {
        guard isBoss else { return archetype.kit(element) }
        let attack = Skill("\(id).0", Phrase("Attack", "Attaque"), element, .frontFoe, [.strike(100, hits: 1)])
        return [attack] + moves.enumerated().map { $1.skill(element, slot: $0 + 1, boss: id) }
    }

    static let all: [Monster] = Biome.allCases.flatMap { $0.data.monsters + $0.data.bosses }
    static let byID: [String: Monster] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    /// The layer each one lives in.
    static let home: [String: Biome] = Dictionary(uniqueKeysWithValues: Biome.allCases.flatMap { biome in
        Bestiary.creatures(of: biome).map { ($0.id, biome) }
    })
}

/// What makes an elite more than its kind.
enum EliteTrait: String, Codable, CaseIterable, Sendable {
    case frenzied, armored, vampiric, molten, frozen, charged, venomous, regenerating, cursed, shielded, giantKin, vengeful

    var name: Phrase {
        switch self {
        case .frenzied: Phrase("Frenzied", "Frénésie")
        case .armored: Phrase("Armored", "Carapace")
        case .vampiric: Phrase("Vampiric", "Vampirisme")
        case .molten: Phrase("Molten", "Lave")
        case .frozen: Phrase("Frostbitten", "Gelure")
        case .charged: Phrase("Charged", "Étincelles")
        case .venomous: Phrase("Venomous", "Venin")
        case .regenerating: Phrase("Regenerating", "Régénération")
        case .cursed: Phrase("Cursed", "Malédiction")
        case .shielded: Phrase("Shielded", "Égide")
        case .giantKin: Phrase("Giant", "Gigantisme")
        case .vengeful: Phrase("Vengeful", "Vengeance")
        }
    }

    var perks: [Perk] {
        switch self {
        case .frenzied: [.stat(.haste, 35)]
        case .armored: [.stat(.armor, 150), .stat(.ward, 80)]
        case .vampiric: [.stat(.leech, 35)]
        case .molten: [.on(.hurt, chance: 35, .inflict(.burn, seconds: 4, 14)), .skillInflicts(.basic, .burn, seconds: 4, 12, chance: 100)]
        case .frozen: [.skillInflicts(.basic, .chill, seconds: 4, 25, chance: 100)]
        case .charged: [.on(.hurt, chance: 20, .strikeAll(.storm, 25))]
        case .venomous: [.skillInflicts(.basic, .poison, seconds: 6, 14, chance: 100)]
        case .regenerating: [.stat(.regen, 6)]
        case .cursed: [.skillInflicts(.basic, .weak, seconds: 4, 18, chance: 100), .on(.start, chance: 100, .inflictAll(.decay, seconds: 12, 30))]
        case .shielded: [.on(.start, chance: 100, .shield(30))]
        case .giantKin: [.stat(.health, 45), .stat(.haste, -12)]
        case .vengeful: [.desperate(.damage, 60)]
        }
    }
}
