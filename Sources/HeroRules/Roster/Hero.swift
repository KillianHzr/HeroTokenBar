import Foundation

/// A hero a player owns: one of the roster, with its own stars, level, skills and gear. Two of the same are two heroes.
public struct Hero: Sendable, Hashable, Codable, Identifiable {
    public var id: String
    /// Who it is in the roster.
    public var kind: String
    public var stars: Int
    public var level: Int
    public var xp: Double
    /// 0 to 6.
    public var ascension: Int
    /// The level of each skill, in the roster's order, from 1.
    public var skillLevels: [Int]
    /// Masteries learnt, by id.
    public var masteries: [String]
    /// Gear worn, by slot.
    public var gear: [String: String]
    /// Never used as fodder nor sold.
    public var isLocked: Bool
    /// When it joined.
    public var joined: Date

    public init(id: String, kind: String, stars: Int? = nil, level: Int = 1, joined: Date) {
        self.id = id
        self.kind = kind
        let data = Roster.byID[kind]
        self.stars = stars ?? data?.startingStars ?? 1
        self.level = level
        xp = 0
        ascension = 0
        skillLevels = (data?.skills ?? []).map { _ in 1 }
        masteries = []
        gear = [:]
        isLocked = (data?.rarity ?? .common) >= .epic
        self.joined = joined
    }

    public var data: HeroData { Roster.byID[kind] ?? Roster.all[0] }
    public var cap: Int { Growth.cap(stars: stars) }
    public var isMaxed: Bool { level >= cap }

    /// Gains experience up to its cap; returns the levels gained.
    @discardableResult
    public mutating func gain(xp amount: Double) -> Int {
        guard amount > 0, amount.isFinite, !isMaxed else { return 0 }
        xp += amount
        var gained = 0
        while level < cap, xp >= Growth.xpNeeded(level: level, stars: stars) {
            xp -= Growth.xpNeeded(level: level, stars: stars)
            level += 1
            gained += 1
        }
        if level >= cap { xp = 0 }
        return gained
    }

    /// Each skill at its level.
    public var skills: [SkillData] { data.skills.enumerated().map { $0.element.at(level: skillLevels.indices.contains($0.offset) ? skillLevels[$0.offset] : 1) } }

    /// Skill books that could still go into its skills.
    public var booksLeft: Int { data.skills.enumerated().reduce(0) { $0 + max(0, $1.element.upgrades.count + 1 - (skillLevels.indices.contains($1.offset) ? skillLevels[$1.offset] : 1)) } }
}
