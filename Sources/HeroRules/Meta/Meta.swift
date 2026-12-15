import Foundation

/// What the steward does with energy and keys while the player works. The player sets it; it has defaults that make sense.
public struct Programme: Sendable, Hashable, Codable {
    public enum Goal: String, Codable, Sendable, CaseIterable {
        /// The next stage not won yet, as long as it is won.
        case progress
        /// The best stage for experience among those won for sure.
        case farm
    }

    /// What the week's energy is for: the player's standing order. `custom` follows `shares`.
    public enum Week: String, Codable, Sendable, CaseIterable {
        /// The campaign, the week's gear dungeon and the keeps.
        case balanced
        /// Mostly the campaign: levels and stages.
        case growth
        /// Mostly the week's gear dungeon.
        case gear
        /// Mostly the keeps: potions for ascensions.
        case potions
        case custom
    }

    public var week = Week.balanced
    /// Shares of energy, by use, when the week is `custom`: "campaign", "dungeon.wyrm"... and "keep".
    public var shares: [String: Double] = ["campaign": 0.6, "dungeon.wyrm": 0.2, "keep": 0.2]
    public var goal = Goal.progress
    public var arena = true
    public var colossus = true
    public var tower = true
    public var trials = true
    /// Ranks fodder up on its own, never a locked hero.
    public var ranksFodder = true
    /// Sells gear below this rarity as it comes, unless it is 6 stars.
    public var sellsBelow: Rarity? = .uncommon
    /// Puts the best gear on the teams' heroes.
    public var equips = true
    /// Claims what is won after this many hours, if the player has not.
    public var claimsAfter: Double = 6

    public init() {}
}

/// A goal of the day, the week or the month, counted on the tally.
public struct Quest: Sendable, Hashable, Codable, Identifiable {
    public enum Span: String, Codable, Sendable { case day, week, month }
    public var id: String
    public var span: Span
    public var counter: String
    public var goal: Double
    /// The tally when it began.
    public var from: Double
    public var claimed: Bool
    public var text: Phrase
    public var reward: Loot

    public func progress(_ tally: [String: Double]) -> Double { min(goal, max(0, (tally[counter] ?? 0) - from)) }
    public func isDone(_ tally: [String: Double]) -> Bool { progress(tally) >= goal }
}

public struct QuestBook: Sendable, Hashable, Codable {
    public var day = ""
    public var week = ""
    public var month = ""
    public var quests: [Quest] = []
    /// The day's chests: at three and five quests done.
    public var chests: [Int] = []
    public init() {}

    static let daily: [(String, Double, Phrase)] = [
        ("wins.campaign", 7, Phrase("Win 7 campaign battles", "Gagner 7 combats de campagne")),
        ("wins.dungeon", 3, Phrase("Win 3 dungeon battles", "Gagner 3 combats de donjon")),
        ("summons", 1, Phrase("Summon a hero", "Invoquer un héros")),
        ("upgrades", 3, Phrase("Upgrade gear 3 times", "Améliorer l'équipement 3 fois")),
        ("wins.arena", 3, Phrase("Win 3 arena fights", "Gagner 3 combats d'Arène")),
        ("hits.colossus", 1, Phrase("Strike the Colossus", "Frapper le Colosse")),
        ("levels", 5, Phrase("Gain 5 hero levels", "Gagner 5 niveaux de héros")),
        ("wins.tower", 2, Phrase("Climb 2 floors of the Spire", "Gravir 2 étages de la Flèche")),
    ]
    static let weekly: [(String, Double, Phrase)] = [
        ("wins.campaign", 80, Phrase("Win 80 campaign battles", "Gagner 80 combats de campagne")),
        ("wins.dungeon", 30, Phrase("Win 30 dungeon battles", "Gagner 30 combats de donjon")),
        ("ranks", 3, Phrase("Rank up 3 heroes", "Faire monter 3 héros d'une étoile")),
        ("summons.ancient", 5, Phrase("Open 5 ancient shards", "Ouvrir 5 éclats anciens")),
    ]
    static let monthly: [(String, Double, Phrase)] = [
        ("ranks.5", 2, Phrase("Rank 2 heroes to 5 stars", "Monter 2 héros à 5 étoiles")),
        ("ascensions", 3, Phrase("Ascend 3 times", "Faire 3 ascensions")),
        ("upgrades.16", 2, Phrase("Take 2 pieces of gear to +16", "Monter 2 pièces d'équipement à +16")),
    ]

    /// New quests when a day, a week or a month begins.
    public mutating func renew(day: String, week: String, month: String, tally: [String: Double], seed: UInt64) {
        func make(_ list: [(String, Double, Phrase)], _ span: Quest.Span, _ key: String, count: Int, reward: (Int) -> Loot) -> [Quest] {
            var dice = Dice(seed, Dice.hash("quests:\(key)"))
            return dice.sample(list, count).enumerated().map { k, q in
                Quest(id: "\(span.rawValue).\(key).\(k)", span: span, counter: q.0, goal: q.1, from: tally[q.0] ?? 0, claimed: false, text: q.2, reward: reward(k))
            }
        }
        if self.day != day {
            self.day = day
            chests = []
            quests.removeAll { $0.span == .day }
            quests += make(QuestBook.daily, .day, day, count: 5) { _ in var l = Loot(); l.add(.gold, 3_000); l.add(.crystals, 10); return l }
        }
        if self.week != week {
            self.week = week
            quests.removeAll { $0.span == .week }
            quests += make(QuestBook.weekly, .week, week, count: 4) { _ in var l = Loot(); l.add(.shard(.ancient), 1); l.add(.crystals, 50); return l }
        }
        if self.month != month {
            self.month = month
            quests.removeAll { $0.span == .month }
            quests += make(QuestBook.monthly, .month, month, count: 3) { _ in var l = Loot(); l.add(.shard(.sacred), 1); l.add(.crystals, 150); return l }
        }
    }

    /// The day's chests: three quests done, then five.
    public static func chest(_ n: Int) -> Loot {
        var loot = Loot()
        if n == 3 { loot.add(.shard(.common), 2); loot.add(.gold, 10_000) } else { loot.add(.shard(.ancient), 1); loot.add(.crystals, 30) }
        return loot
    }
}

/// A gift for every day the game was open, twenty-eight days round.
public struct Calendar28: Sendable, Hashable, Codable {
    public var claimed = 0
    public var lastDay = ""
    public init() {}

    public static func gift(_ n: Int) -> Loot {
        var loot = Loot()
        switch (n - 1) % 28 + 1 {
        case 7: loot.add(.shard(.ancient), 2)
        case 10: loot.add(.book(.epic), 1)
        // The first legendary by the second week at the latest, whatever the luck: a primal shard gives one 97 times in 100.
        case 14: loot.add(.shard(.primal), 1)
        case 21: loot.add(.shard(.void), 2)
        case 28: loot.add(.shard(.sacred), 1)
        case let d where d % 3 == 0: loot.add(.crystals, 40)
        case let d where d % 2 == 0: loot.add(.spirit(stars: 3), 1)
        default: loot.add(.gold, 20_000)
        }
        return loot
    }
}

/// The week's tournament: points for one kind of deed, prizes on the way.
public struct EventState: Sendable, Hashable, Codable {
    public enum Theme: String, Codable, CaseIterable, Sendable {
        case summons, dungeons, ranks, arena, gear, campaign

        public var name: Phrase {
            switch self {
            case .summons: Phrase("Summoning tournament", "Tournoi d'invocation")
            case .dungeons: Phrase("Dungeon divers", "Plongeurs de donjons")
            case .ranks: Phrase("Rising stars", "Étoiles montantes")
            case .arena: Phrase("Arena glory", "Gloire de l'Arène")
            case .gear: Phrase("Master smiths", "Maîtres forgerons")
            case .campaign: Phrase("The long march", "La longue marche")
            }
        }

        public var rule: Phrase {
            switch self {
            case .summons: Phrase("Points for each hero summoned, more for the rarer", "Des points pour chaque héros invoqué, plus pour les plus rares")
            case .dungeons: Phrase("Points for each dungeon won, more for the deeper", "Des points pour chaque donjon gagné, plus pour les plus profonds")
            case .ranks: Phrase("Points for each star gained", "Des points pour chaque étoile gagnée")
            case .arena: Phrase("Points for each arena win", "Des points pour chaque victoire d'Arène")
            case .gear: Phrase("Points for each gear level gained", "Des points pour chaque niveau d'équipement gagné")
            case .campaign: Phrase("Points for each campaign battle won", "Des points pour chaque combat de campagne gagné")
            }
        }
    }

    public var week = ""
    /// Counts from the epoch: which of the month's four fusion parts this week gives.
    public var weekIndex = 0
    public var theme = Theme.summons
    public var points = 0.0
    /// Milestones reached and claimed.
    public var claimed = 0
    public init() {}

    public static let milestones: [Double] = [100, 300, 700, 1_500, 3_000, 6_000]

    /// What each milestone gives; the last two of a week bring a part of the month's fusion.
    public static func prize(_ n: Int, fusion: Fusion, week: Int) -> Loot {
        var loot = Loot()
        switch n {
        case 0: loot.add(.gold, 30_000)
        case 1: loot.add(.shard(.ancient), 1)
        case 2: loot.add(.book(.epic), 1)
        case 3: loot.add(.shard(.ancient), 2)
        case 4: if !fusion.parts.isEmpty { loot.heroes.append(fusion.parts[max(0, min(fusion.parts.count - 1, week))]) }
        default: loot.add(.shard(.sacred), 1); loot.add(.crystals, 100)
        }
        return loot
    }
}

/// Today's offers.
public struct MarketState: Sendable, Hashable, Codable {
    public struct Offer: Sendable, Hashable, Codable, Identifiable {
        public var id: String
        public var item: String
        public var amount: Double
        public var price: Double
        public var currency: String
        public var bought: Bool
    }

    public var day = ""
    public var offers: [Offer] = []
    public init() {}

    public static func offers(day: String, seed: UInt64) -> [Offer] {
        var dice = Dice(seed, Dice.hash("market:\(day)"))
        let catalog: [(Item, Double, Double, Item)] = [
            (.spirit(stars: 2), 3, 8_000, .gold), (.spirit(stars: 3), 2, 30_000, .gold), (.spirit(stars: 4), 1, 90_000, .gold),
            (.shard(.common), 1, 15_000, .gold), (.shard(.ancient), 1, 300, .crystals), (.shard(.void), 1, 350, .crystals),
            (.book(.rare), 1, 40_000, .gold), (.book(.epic), 1, 250, .crystals), (.potion(.tide, size: 1), 5, 12_000, .gold),
            (.potion(.ember, size: 1), 5, 12_000, .gold), (.potion(.grove, size: 1), 5, 12_000, .gold), (.potion(.void, size: 1), 5, 12_000, .gold),
            (.scroll(.plain), 10, 20_000, .gold), (.scroll(.advanced), 4, 200, .crystals), (.key(.arena), 5, 50, .crystals),
        ]
        return dice.sample(catalog, 6).enumerated().map { k, o in
            Offer(id: "\(day).\(k)", item: o.0.id, amount: o.1, price: o.2, currency: o.3.id, bought: false)
        }
    }
}

/// The hall: every affinity's heroes made stronger, stat by stat, with medals.
public enum Hall {
    public static let stats: [Stat] = [.health, .attack, .defense, .critDamage, .resistance, .accuracy]
    public static let maxLevel = 10

    /// What one level gives: percent for health, attack, defense and crit damage, points for the others.
    public static func step(_ stat: Stat) -> Double {
        switch stat {
        case .critDamage: 2.5
        case .resistance, .accuracy: 5
        default: 2
        }
    }

    public static func cost(level: Int) -> (medals: Double, gold: Double) { (Double(40 + level * level * 25), Double(20_000 * (level + 1))) }

    public static func bonuses(_ hall: [String: Int]) -> [Affinity: Stats] {
        var out: [Affinity: Stats] = [:]
        for affinity in Affinity.allCases {
            var s = Stats()
            for stat in stats { s[stat] = Double(hall["\(affinity.rawValue).\(stat.rawValue)"] ?? 0) * step(stat) }
            out[affinity] = s
        }
        return out
    }
}

/// The index: heroes ever owned make their whole faction stronger.
public enum Index {
    public static let steps: [(count: Int, bonus: Double)] = [(3, 2), (6, 4), (10, 6), (15, 8), (25, 10)]

    public static func bonuses(_ owned: [String]) -> [String: Stats] {
        var counts: [String: Int] = [:]
        for id in Set(owned) { if let data = Roster.byID[id] { counts[data.faction, default: 0] += 1 } }
        var out: [String: Stats] = [:]
        for (faction, count) in counts {
            let bonus = steps.last { count >= $0.count }?.bonus ?? 0
            guard bonus > 0 else { continue }
            out[faction] = Stats([.health: bonus, .attack: bonus, .defense: bonus])
        }
        return out
    }
}
