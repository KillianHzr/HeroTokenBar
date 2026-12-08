import Foundation

/// A random property of an item: which one, and how well it was rolled, from 0 to 1.
struct Affix: Codable, Sendable, Equatable {
    enum Kind: String, Codable, CaseIterable, Sendable {
        case might, vigor, bulwark, aegis, swiftness, precision, cruelty, agility, vampirism, mercy, shelter, malice
        case briars, renewal, fury, grit, steel, embers, rime, thunder, vipers, dusk, dawn, greed, fortune, wisdom
    }

    var kind: Kind
    var roll: Double

    var stat: Stat { kind.entry.stat }

    /// Deep items roll higher, ever so slowly.
    static func scale(level: Int) -> Double { 1 + 0.12 * log2(1 + Double(level) / 20) }

    func value(level: Int) -> Double {
        let entry = kind.entry
        return (entry.low + (entry.high - entry.low) * roll) * Affix.scale(level: level)
    }

    func perk(level: Int) -> Perk { .stat(stat, value(level: level)) }

    func text(level: Int) -> String { Perk.stat(stat, (value(level: level) * 10).rounded() / 10).text() }
}

extension Affix.Kind {
    struct Entry: Sendable {
        let stat: Stat
        let low: Double, high: Double
        /// What it adds to the item's name.
        let suffix: Phrase
        let slots: [Slot]
    }

    var entry: Entry { Affix.Kind.table[self]! }

    private static let hands: [Slot] = [.weapon, .gloves, .charm]
    private static let guards: [Slot] = [.helm, .armor, .gloves, .boots, .charm]
    private static let every = Slot.allCases

    private static func entry(_ stat: Stat, _ low: Double, _ high: Double, _ en: String, _ fr: String, _ slots: [Slot]) -> Entry {
        Entry(stat: stat, low: low, high: high, suffix: Phrase("of the \(en)", fr), slots: slots)
    }

    private static let table: [Affix.Kind: Entry] = [
        .might: entry(.power, 4, 9, "Bull", "du Taureau", every),
        .vigor: entry(.health, 4, 9, "Bear", "de l'Ours", guards),
        .bulwark: entry(.armor, 8, 18, "Tortoise", "de la Tortue", guards),
        .aegis: entry(.ward, 8, 18, "Owl", "du Hibou", guards),
        .swiftness: entry(.haste, 3, 7, "Hare", "du Lièvre", [.weapon, .gloves, .boots, .charm]),
        .precision: entry(.crit, 3, 6, "Falcon", "du Faucon", [.weapon, .gloves, .helm, .charm]),
        .cruelty: entry(.critDamage, 8, 18, "Tiger", "du Tigre", hands),
        .agility: entry(.evasion, 2, 4.5, "Cat", "du Chat", [.boots, .armor, .gloves, .charm]),
        .vampirism: entry(.leech, 1.5, 3.5, "Bat", "de la Chauve-souris", hands),
        .mercy: entry(.healing, 5, 12, "Dove", "de la Colombe", every),
        .shelter: entry(.shielding, 8, 16, "Beetle", "du Scarabée", every),
        .malice: entry(.affliction, 8, 18, "Scorpion", "du Scorpion", hands),
        .briars: entry(.thorns, 7, 15, "Hedgehog", "du Hérisson", guards),
        .renewal: entry(.regen, 0.6, 1.5, "Salamander", "de la Salamandre", guards),
        .fury: entry(.damage, 3, 6, "Wolf", "du Loup", hands),
        .grit: entry(.toughness, 1.5, 3.5, "Ox", "du Bœuf", guards),
        .steel: entry(.physical, 7, 15, "Boar", "du Sanglier", hands),
        .embers: entry(.fire, 7, 15, "Phoenix", "du Phénix", hands),
        .rime: entry(.frost, 7, 15, "Snow Fox", "du Renard blanc", hands),
        .thunder: entry(.storm, 7, 15, "Eagle", "de l'Aigle", hands),
        .vipers: entry(.venom, 7, 15, "Viper", "de la Vipère", hands),
        .dusk: entry(.shadow, 7, 15, "Raven", "du Corbeau", hands),
        .dawn: entry(.light, 7, 15, "Rooster", "du Coq", hands),
        .greed: entry(.gold, 8, 16, "Magpie", "de la Pie", [.gloves, .boots, .charm, .helm]),
        .fortune: entry(.luck, 4, 9, "Black Cat", "du Chat noir", [.charm, .gloves, .boots, .helm]),
        .wisdom: entry(.insight, 4, 9, "Serpent", "du Serpent", [.helm, .charm]),
    ]

    /// How much a class wants it: what a drop meant for a hero leans toward, and what the armory recommends.
    func appeal(to heroClass: HeroClass) -> Double {
        let stat = entry.stat
        let elements = Set(heroClass.kit.filter(\.strikes).map(\.element))
        if let element = stat.element { return elements.contains(element) ? 1.4 : 0.08 }
        let role = heroClass.role
        switch stat {
        case .power: return 1.4
        case .health: return role == .tank ? 1.8 : 1
        case .armor, .ward: return role == .tank ? 1.5 : 0.7
        case .toughness: return role == .tank ? 1.4 : 0.8
        case .thorns: return role == .tank ? 1 : 0.1
        case .healing: return role == .healer ? 2 : heroClass == .monk || heroClass == .bard ? 0.6 : 0.05
        case .shielding: return [.warden, .runesmith, .frostweaver].contains(heroClass) ? 1.3 : 0.05
        case .affliction: return [.reaver, .shadowblade, .pyromancer, .occultist].contains(heroClass) ? 1.3 : 0.1
        case .crit, .critDamage, .damage: return role == .tank ? 0.4 : role == .healer ? 0.5 : 1.3
        case .leech: return heroClass.row == .front ? 1 : 0.4
        case .evasion: return heroClass.data.points[.evasion] != nil ? 1.3 : 0.6
        default: return 0.7
        }
    }
}
