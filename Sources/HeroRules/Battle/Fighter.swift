import Foundation

/// One fighter going into a battle: all the battle reads, nothing of the save.
public struct Fighter: Sendable, Hashable, Codable {
    /// The hero or the creature it shows: an id of the roster.
    public var face: String
    public var name: Phrase
    public var affinity: Affinity
    public var level: Int
    /// Everything counted: base, stars, gear, masteries, hall, leader.
    public var stats: Stats
    /// Health now; `stats[.health]` is the maximum.
    public var health: Double
    /// Basic first, then actives, then passives, each at its level.
    public var skills: [SkillData]
    public var isBoss: Bool
    /// Damage taken is shared with nobody and every debuff of control is refused: a boss's guard.
    public var resistsControl: Bool
    /// What the gear's sets give in battle.
    public var powers: [Power] = []

    public init(face: String, name: Phrase, affinity: Affinity, level: Int, stats: Stats, skills: [SkillData], health: Double? = nil, isBoss: Bool = false, resistsControl: Bool = false) {
        self.face = face
        self.name = name
        self.affinity = affinity
        self.level = level
        self.stats = stats
        self.health = health ?? stats[.health]
        self.skills = skills
        self.isBoss = isBoss
        self.resistsControl = resistsControl
    }
}

/// Two sides, waves of foes, and a seed: the same setup always plays the same battle.
public struct BattleSetup: Sendable, Hashable, Codable {
    public var heroes: [Fighter]
    /// One team after the other; the battle is won when the last falls.
    public var waves: [[Fighter]]
    public var seed: UInt64
    /// Turns of each side before it is a loss: a battle never lasts forever.
    public var turnLimit: Int

    public init(heroes: [Fighter], waves: [[Fighter]], seed: UInt64, turnLimit: Int = BattleRules.turnLimit) {
        self.heroes = heroes
        self.waves = waves
        self.seed = seed
        self.turnLimit = turnLimit
    }
}
