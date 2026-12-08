import Foundation

/// What a hit is made of.
enum Element: String, Codable, CaseIterable, Sendable {
    case physical, fire, frost, storm, venom, shadow, light

    var name: Phrase {
        switch self {
        case .physical: Phrase("Physical", "Physique")
        case .fire: Phrase("Fire", "Feu")
        case .frost: Phrase("Frost", "Givre")
        case .storm: Phrase("Storm", "Foudre")
        case .venom: Phrase("Venom", "Venin")
        case .shadow: Phrase("Shadow", "Ombre")
        case .light: Phrase("Light", "Lumière")
        }
    }

    /// "fire damage", "dégâts de feu".
    var damage: Phrase {
        switch self {
        case .physical: Phrase("physical damage", "dégâts physiques")
        case .fire: Phrase("fire damage", "dégâts de feu")
        case .frost: Phrase("frost damage", "dégâts de givre")
        case .storm: Phrase("storm damage", "dégâts de foudre")
        case .venom: Phrase("venom damage", "dégâts de venin")
        case .shadow: Phrase("shadow damage", "dégâts d'ombre")
        case .light: Phrase("light damage", "dégâts de lumière")
        }
    }

    /// The stat that raises its damage.
    var stat: Stat {
        switch self {
        case .physical: .physical
        case .fire: .fire
        case .frost: .frost
        case .storm: .storm
        case .venom: .venom
        case .shadow: .shadow
        case .light: .light
        }
    }
}

/// Everything a hero, a monster or the company can have more of. The first four are amounts that grow with depth and
/// take bonuses in percent; the others are points, most of them percent already.
enum Stat: String, Codable, CaseIterable, Sendable {
    case health, power, armor, ward
    case haste, crit, critDamage, evasion, leech, healing, shielding, affliction, thorns, regen, damage, toughness
    case physical, fire, frost, storm, venom, shadow, light
    case gold, luck, insight

    var index: Int { Stat.indices[self]! }
    private static let indices: [Stat: Int] = Dictionary(uniqueKeysWithValues: allCases.enumerated().map { ($1, $0) })

    /// An amount that grows with depth, rather than points.
    var isAmount: Bool { self == .health || self == .power || self == .armor || self == .ward }

    /// Counts for the whole company whoever has it.
    var isShared: Bool { self == .gold || self == .luck || self == .insight }

    var name: Phrase {
        switch self {
        case .health: Phrase("Health", "Vie")
        case .power: Phrase("Attack", "Attaque")
        case .armor: Phrase("Armor", "Armure")
        case .ward: Phrase("Magic resistance", "Résistance magique")
        case .haste: Phrase("Speed", "Vitesse")
        case .crit: Phrase("Critical chance", "Chances de critique")
        case .critDamage: Phrase("Critical damage", "Dégâts critiques")
        case .evasion: Phrase("Dodge", "Esquive")
        case .leech: Phrase("Life steal", "Vol de vie")
        case .healing: Phrase("Healing", "Soins")
        case .shielding: Phrase("Shields", "Boucliers")
        case .affliction: Phrase("Damage over time", "Dégâts dans la durée")
        case .thorns: Phrase("Thorns", "Épines")
        case .regen: Phrase("Regeneration", "Régénération")
        case .damage: Phrase("Damage", "Dégâts")
        case .toughness: Phrase("Damage reduction", "Réduction des dégâts")
        case .physical, .fire, .frost, .storm, .venom, .shadow, .light: element!.damage
        case .gold: Phrase("Gold found", "Or trouvé")
        case .luck: Phrase("Rare loot chance", "Chance de butin rare")
        case .insight: Phrase("Experience", "Expérience")
        }
    }

    /// One line on what it does, for the hero's sheet.
    var explanation: Phrase {
        switch self {
        case .health: Phrase("How much a hero can take before falling.", "Ce qu'un héros encaisse avant de tomber.")
        case .power: Phrase("The higher it is, the harder their hits, heals and shields.", "Plus elle est haute, plus ses coups, ses soins et ses boucliers sont forts.")
        case .armor: Phrase("Reduces physical damage taken.", "Réduit les dégâts physiques subis.")
        case .ward: Phrase("Reduces fire, frost, storm, venom, shadow and light damage taken.", "Réduit les dégâts de feu, givre, foudre, venin, ombre et lumière subis.")
        case .haste: Phrase("How often the hero acts.", "À quel rythme le héros agit.")
        case .crit: Phrase("The chance for a hit to be critical.", "Les chances qu'un coup soit critique.")
        case .critDamage: Phrase("How much more a critical hit deals.", "Ce qu'un coup critique inflige en plus.")
        case .evasion: Phrase("The chance to dodge a hit entirely.", "Les chances d'éviter complètement un coup.")
        case .leech: Phrase("The share of damage dealt that heals the hero.", "La part des dégâts infligés qui soigne le héros.")
        case .healing: Phrase("How strong their heals are.", "La force des soins donnés.")
        case .shielding: Phrase("How solid their shields are.", "La solidité des boucliers donnés.")
        case .affliction: Phrase("Burns, poisons and bleeds deal more.", "Brûlures, poisons et saignements infligent plus.")
        case .thorns: Phrase("The share of damage taken sent back to the attacker.", "La part des dégâts subis renvoyée à l'attaquant.")
        case .regen: Phrase("Health regained every five seconds of battle.", "Vie récupérée toutes les cinq secondes de combat.")
        case .damage: Phrase("All damage dealt.", "Tous les dégâts infligés.")
        case .toughness: Phrase("Less damage taken from everything.", "Moins de dégâts subis, quels qu'ils soient.")
        case .physical, .fire, .frost, .storm, .venom, .shadow, .light: Phrase("More damage of this element.", "Plus de dégâts de cet élément.")
        case .gold: Phrase("More gold from every room.", "Plus d'or dans chaque salle.")
        case .luck: Phrase("Better odds for rare loot.", "De meilleures chances de butin rare.")
        case .insight: Phrase("More experience for the whole team.", "Plus d'expérience pour toute l'équipe.")
        }
    }

    var element: Element? { Element.allCases.first { $0.stat == self } }
}

/// One value per stat.
struct Stats: Sendable, Equatable {
    private var values = [Double](repeating: 0, count: Stat.allCases.count)

    init() {}

    subscript(_ stat: Stat) -> Double {
        get { values[stat.index] }
        set { values[stat.index] = newValue }
    }

    static func + (lhs: Stats, rhs: Stats) -> Stats {
        var out = lhs
        for i in out.values.indices { out.values[i] += rhs.values[i] }
        return out
    }
}

/// How the game grows with depth, the one place its curves are written.
enum Curve {
    /// Each floor, level or item level is worth this much more than the one before.
    static let step = 1.045

    static func power(_ depth: Double) -> Double { pow(step, min(depth, 14_000)) }

    static func power(_ depth: Int) -> Double { power(Double(depth)) }
}
