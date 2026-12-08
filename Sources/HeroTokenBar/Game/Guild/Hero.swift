import Foundation

/// What a hero keeps earning once every talent is chosen.
enum Mastery: String, Codable, CaseIterable, Sendable {
    case vigor, might, resolve, finesse, tempo

    var name: Phrase {
        switch self {
        case .vigor: Phrase("Vigor", "Vigueur")
        case .might: Phrase("Might", "Vaillance")
        case .resolve: Phrase("Resolve", "Résolution")
        case .finesse: Phrase("Finesse", "Finesse")
        case .tempo: Phrase("Tempo", "Tempo")
        }
    }

    /// For each point.
    var perks: [Perk] {
        switch self {
        case .vigor: [.stat(.health, 6)]
        case .might: [.stat(.power, 5)]
        case .resolve: [.stat(.armor, 8), .stat(.ward, 8)]
        case .finesse: [.stat(.critDamage, 10), .stat(.crit, 1)]
        case .tempo: [.stat(.haste, 2.5)]
        }
    }
}

/// Someone who answered the lantern: who they are comes from the cast, what they became is here.
struct Hero: Codable, Sendable, Equatable, Identifiable {
    var id: String
    /// Who they are (`Cast`).
    var cast: String
    /// Of every color, and a little stronger for it.
    var isPrismatic = false
    var level = 1
    var xp = 0.0
    /// Awakenings: one each time they answer again, or bought with crests.
    var stars = 0
    /// The talent chosen at each tier, by its place; missing while the tier is closed or the choice open.
    var talents: [Int?] = [nil, nil, nil, nil]
    var masteries: [String: Int] = [:]
    var gear: [String: Item] = [:]
    /// Health left, 0 to 1, kept through the descent.
    var vitality = 1.0
    var kills = 0
    var deepest = 0
    var joined = Date(timeIntervalSinceReferenceDate: 0)
    var isNew = true

    init(id: String, cast: String) {
        self.id = id
        self.cast = cast
    }

    var figure: Figure { Cast.byID[cast] ?? Cast.all[0] }
    var name: String { figure.name.text }
    var fullName: String { tr("\(name), \(figure.title.en)", "\(name), \(figure.title.fr)") }
    var heroClass: HeroClass { figure.heroClass }
    var rarity: Rarity { figure.rarity }
    var traitData: [Trait] { figure.traitData }
    var isDown: Bool { vitality <= 0 }

    subscript(slot: Slot) -> Item? {
        get { gear[slot.rawValue] }
        set { gear[slot.rawValue] = newValue }
    }

    // MARK: Levels

    /// Experience from one level to the next: what a monster as deep as the hero's level gives, times ever more of them.
    static func xpNeeded(level: Int) -> Double { 10 * Curve.power(level) * (3 + Double(level) * 1.8) }

    /// Adds experience; returns the levels gained.
    @discardableResult
    mutating func gain(xp amount: Double) -> Int {
        guard amount > 0, amount.isFinite else { return 0 }
        xp += amount
        var gained = 0
        while xp >= Hero.xpNeeded(level: level), gained < 500 {
            xp -= Hero.xpNeeded(level: level)
            level += 1
            gained += 1
        }
        return gained
    }

    var levelProgress: Double { min(1, xp / Hero.xpNeeded(level: level)) }

    // MARK: Choices

    /// Tiers open with nothing chosen yet.
    var openTiers: [Int] {
        HeroClass.talentLevels.indices.filter { level >= HeroClass.talentLevels[$0] && chosenTalent($0) == nil }
    }

    func chosenTalent(_ tier: Int) -> Talent? {
        guard talents.indices.contains(tier), let pick = talents[tier], heroClass.data.talents[tier].indices.contains(pick),
              level >= HeroClass.talentLevels[tier] else { return nil }
        return heroClass.data.talents[tier][pick]
    }

    /// One mastery point every ten levels past the last talents.
    static func masteryPoints(level: Int) -> Int { max(0, (level - HeroClass.talentLevels[3]) / 10) }

    var masteryUsed: Int { masteries.values.reduce(0, +) }
    var masteryLeft: Int { max(0, Hero.masteryPoints(level: level) - masteryUsed) }

    // MARK: What it all adds up to

    /// Pieces worn of each set.
    var sets: [(set: GearSet, pieces: Int)] {
        var counts: [String: Int] = [:]
        for item in gear.values { if let set = item.setID { counts[set, default: 0] += 1 } }
        return counts.keys.sorted().compactMap { id in GearSet.byID[id].map { ($0, counts[id]!) } }
    }

    /// Each awakening makes the body stronger by this much, and what is the hero's own by this much. Six at most: however
    /// often a rare hero answers, a legendary one stays a legend.
    static let starStep = 0.04
    /// What being prismatic adds to all their stats, in percent.
    static let prismaticBonus = 5
    static let giftStep = 0.1
    static let starCap = 6

    /// How much stronger the hero's own gifts are for having awakened.
    static func giftFactor(stars: Int) -> Double { 1 + giftStep * Double(min(starCap, stars)) }

    /// What they were born with, as strong as they have awakened: origin, traits and signature.
    var gifts: [Perk] {
        let factor = Hero.giftFactor(stars: stars)
        return ([figure.origin.gift] + traitData.flatMap(\.perks) + (figure.signature?.perks ?? [])).map { $0.scaled(factor) }
    }

    /// Every perk of the hero's own.
    var perks: [Perk] {
        var out = gifts
        for tier in HeroClass.talentLevels.indices { out += chosenTalent(tier)?.perks ?? [] }
        for mastery in Mastery.allCases {
            let points = masteries[mastery.rawValue] ?? 0
            if points > 0 { out += mastery.perks.map { $0.scaled(Double(points)) } }
        }
        for slot in Slot.allCases { out += self[slot]?.perks ?? [] }
        for (set, pieces) in sets {
            if pieces >= 2 { out += set.two }
            if pieces >= 4 { out += set.four }
        }
        return out
    }
}
