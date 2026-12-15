import Foundation

/// A text in every language the game speaks, side by side.
public struct Phrase: Sendable, Hashable, Codable {
    public let en: String
    public let fr: String

    public init(_ en: String, _ fr: String) {
        self.en = en
        self.fr = fr
    }

    /// The same in every language: a proper name.
    public init(_ name: String) { self.init(name, name) }
}

extension Phrase {
    /// A place's name inside a sentence: its article in lowercase ("terminer les Profondeurs de cristal", "finish the Crystal
    /// Deep"); the name itself keeps its capitals.
    public static func inSentence(_ name: String) -> String {
        for article in ["Les ", "Le ", "La ", "L'", "The "] where name.hasPrefix(article) {
            return article.lowercased() + name.dropFirst(article.count)
        }
        return name
    }
}

/// What a hero, a piece of gear or a shard is worth. Shown by its color and always by its pips too.
public enum Rarity: Int, Codable, CaseIterable, Sendable, Comparable {
    case common, uncommon, rare, epic, legendary, mythic

    public static func < (lhs: Rarity, rhs: Rarity) -> Bool { lhs.rawValue < rhs.rawValue }

    public var name: Phrase {
        switch self {
        case .common: Phrase("Common", "Commun")
        case .uncommon: Phrase("Uncommon", "Peu commun")
        case .rare: Phrase("Rare", "Rare")
        case .epic: Phrase("Epic", "Épique")
        case .legendary: Phrase("Legendary", "Légendaire")
        case .mythic: Phrase("Mythic", "Mythique")
        }
    }

    public var pips: Int { rawValue + 1 }
}

/// The four affinities. Tide beats ember, ember beats grove, grove beats tide; void has no edge and suffers none.
/// Never told by color alone: each has its glyph.
public enum Affinity: String, Codable, CaseIterable, Sendable {
    case tide, ember, grove, void

    public enum Edge: String, Sendable, Hashable, Codable { case strong, weak, even }

    /// How a blow from `self` lands on `other`.
    public func edge(against other: Affinity) -> Edge {
        switch (self, other) {
        case (.tide, .ember), (.ember, .grove), (.grove, .tide): .strong
        case (.ember, .tide), (.grove, .ember), (.tide, .grove): .weak
        default: .even
        }
    }

    public var name: Phrase {
        switch self {
        case .tide: Phrase("Tide", "Marée")
        case .ember: Phrase("Ember", "Braise")
        case .grove: Phrase("Grove", "Bosquet")
        case .void: Phrase("Void", "Néant")
        }
    }
}

/// What a hero is for in a team.
public enum Role: String, Codable, CaseIterable, Sendable {
    case attack, defense, health, support

    public var name: Phrase {
        switch self {
        case .attack: Phrase("Attack", "Attaque")
        case .defense: Phrase("Defense", "Défense")
        case .health: Phrase("Health", "Vie")
        case .support: Phrase("Support", "Soutien")
        }
    }
}

/// The numbers of a fighter.
public enum Stat: Int, Codable, CaseIterable, Sendable {
    case health, attack, defense, speed, critRate, critDamage, resistance, accuracy

    public var name: Phrase {
        switch self {
        case .health: Phrase("HP", "PV")
        case .attack: Phrase("ATK", "ATQ")
        case .defense: Phrase("DEF", "DÉF")
        case .speed: Phrase("SPD", "VIT")
        case .critRate: Phrase("C.RATE", "TX CRIT")
        case .critDamage: Phrase("C.DMG", "DGT CRIT")
        case .resistance: Phrase("RES", "RÉS")
        case .accuracy: Phrase("ACC", "PRÉC")
        }
    }

    /// Shown and counted in percent.
    public var isPercent: Bool { self == .critRate || self == .critDamage }
}

/// Every stat of a fighter, by `Stat`. Zero where nothing was said.
public struct Stats: Sendable, Hashable, Codable {
    private var values: [Double]

    public init() { values = Array(repeating: 0, count: Stat.allCases.count) }

    public init(_ pairs: [Stat: Double]) {
        self.init()
        for (stat, value) in pairs { self[stat] = value }
    }

    public subscript(stat: Stat) -> Double {
        get { values[stat.rawValue] }
        set { values[stat.rawValue] = newValue }
    }

    public static func + (lhs: Stats, rhs: Stats) -> Stats {
        var out = lhs
        for stat in Stat.allCases { out[stat] += rhs[stat] }
        return out
    }

    public static func * (lhs: Stats, factor: Double) -> Stats {
        var out = lhs
        for stat in Stat.allCases { out[stat] *= factor }
        return out
    }
}
