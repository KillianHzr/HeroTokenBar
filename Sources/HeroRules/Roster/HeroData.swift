import Foundation

/// Someone of the roster: the same for every player. What a player owns is a `Hero`, made from this.
public struct HeroData: Sendable, Hashable, Codable, Identifiable {
    /// The unit's file in the art pack, which is also its picture.
    public var id: String
    public var name: Phrase
    /// A few words under the name.
    public var title: Phrase
    public var faction: String
    public var affinity: Affinity
    public var rarity: Rarity
    public var role: Role
    /// Its kind in the pack (golem, mech, arcanist...), when it has one.
    public var tribe: String?
    /// At 6 stars, level 60, before anything else.
    public var base: Stats
    /// Basic, actives, passives.
    public var skills: [SkillData]
    public var lead: Lead?
    /// Never summoned: only given (the rewards of a trial, a fusion, an event).
    public var isGiven: Bool
    /// A boss of the pack: a foe first, a hero for the patient.
    public var isBoss: Bool

    public init(id: String, name: Phrase, title: Phrase, faction: String, affinity: Affinity, rarity: Rarity, role: Role, tribe: String?, base: Stats, skills: [SkillData], lead: Lead?, isGiven: Bool = false, isBoss: Bool = false) {
        self.id = id
        self.name = name
        self.title = title
        self.faction = faction
        self.affinity = affinity
        self.rarity = rarity
        self.role = role
        self.tribe = tribe
        self.base = base
        self.skills = skills
        self.lead = lead
        self.isGiven = isGiven
        self.isBoss = isBoss
    }

    /// The stars a hero of this rarity arrives with.
    public var startingStars: Int { min(6, rarity.rawValue + 1) }
}

/// How stats grow with stars and levels. A 6-star hero at level 60 has its base stats.
public enum Growth {
    public static let maxStars = 6
    /// The level cap of each star.
    public static func cap(stars: Int) -> Int { max(1, min(maxStars, stars)) * 10 }

    /// The share of the base a hero has at these stars and this level. A new star starts again at level 1, weaker
    /// than the star before at its cap, and ends far above it.
    public static func factor(stars: Int, level: Int) -> Double {
        let s = max(1, min(maxStars, stars)), cap = Growth.cap(stars: s), l = Double(max(1, min(cap, level)))
        let low = [0.10, 0.15, 0.22, 0.32, 0.45, 0.60][s - 1], high = [0.16, 0.26, 0.40, 0.57, 0.77, 1.0][s - 1]
        return low + (high - low) * pow((l - 1) / Double(cap - 1), 1.1)
    }

    /// Only health, attack and defense grow; the other stats are the hero's own from the start.
    public static let growing: Set<Stat> = [.health, .attack, .defense]

    /// Experience to go from `level` to the next, at these stars.
    public static func xpNeeded(level: Int, stars: Int) -> Double { 60 * pow(1.115, Double(level)) * (1 + Double(stars) * 0.12) }

    /// Ascension: six steps, each a little more of every growing stat.
    public static let ascensionStep = 0.025
}

/// Base stats by role, for a rare hero; other rarities scale them.
public enum BaseStats {
    public static func of(_ role: Role, rarity: Rarity, dice: inout Dice) -> Stats {
        let r = [0.8, 0.88, 1.0, 1.12, 1.25, 1.4][rarity.rawValue]
        func around(_ v: Double, _ spread: Double = 0.06) -> Double { (v * dice.range(1 - spread, 1 + spread)).rounded() }
        var s = Stats()
        switch role {
        case .attack: s = Stats([.health: around(13_500 * r), .attack: around(1_300 * r), .defense: around(900 * r), .speed: around(102, 0.04)])
        case .defense: s = Stats([.health: around(13_500 * r), .attack: around(850 * r), .defense: around(1_350 * r), .speed: around(98, 0.04)])
        case .health: s = Stats([.health: around(19_500 * r), .attack: around(900 * r), .defense: around(950 * r), .speed: around(97, 0.04)])
        case .support: s = Stats([.health: around(15_000 * r), .attack: around(1_000 * r), .defense: around(1_050 * r), .speed: around(106, 0.04)])
        }
        s[.critRate] = 15
        s[.critDamage] = [50, 50, 50, 57, 63, 63][rarity.rawValue]
        s[.resistance] = [30, 30, 30, 40, 45, 50][rarity.rawValue]
        s[.accuracy] = role == .support ? 10 : 0
        s[.speed] = (s[.speed] + Double(rarity.rawValue)).rounded()
        return s
    }
}
