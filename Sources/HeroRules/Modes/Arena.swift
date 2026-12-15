import Foundation

/// Another guild's defense, met in the arena. Rivals are made by the game, close to the player's strength.
public struct Rival: Sendable, Hashable, Codable, Identifiable {
    public var id: String { name }
    public var name: String
    public var rating: Int
    /// Their team, by roster id, the leader first.
    public var team: [String]
    public var tier: Double

    public init(name: String, rating: Int, team: [String], tier: Double) {
        self.name = name
        self.rating = rating
        self.team = team
        self.tier = tier
    }
}

public enum Arena {
    public static let start = 1_000

    public enum League: Int, CaseIterable, Sendable {
        case bronze, silver, gold, platinum, champion

        public var name: Phrase {
            switch self {
            case .bronze: Phrase("Bronze", "Bronze")
            case .silver: Phrase("Silver", "Argent")
            case .gold: Phrase("Gold", "Or")
            case .platinum: Phrase("Platinum", "Platine")
            case .champion: Phrase("Champion", "Champion")
            }
        }

        public var floor: Int { [0, 1_400, 1_900, 2_500, 3_200][rawValue] }

        public static func of(_ rating: Int) -> League { allCases.last { rating >= $0.floor } ?? .bronze }

        /// What the week gives to those who end it here.
        public var weekly: Loot {
            var loot = Loot()
            loot.add(.crystals, Double([50, 120, 250, 400, 600][rawValue]))
            loot.add(.shard(.ancient), Double([1, 2, 3, 5, 8][rawValue]))
            if rawValue >= 3 { loot.add(.shard(.sacred), 1) }
            if rawValue == 4 { loot.add(.shard(.primal), 1) }
            loot.add(.medals, Double([100, 250, 500, 800, 1_200][rawValue]))
            return loot
        }
    }

    static let syllables = ["Val", "dris", "Mor", "nhal", "Kes", "saly", "Thar", "ion", "Bel", "grim", "Ash", "vale", "Cor", "vin", "Ey", "rie",
                            "Hal", "dor", "Iss", "ra", "Lun", "mere", "Nor", "wick", "Os", "tara", "Quel", "lan", "Ryn", "dal", "Sil", "vane"]
    static let houses = ["Order", "House", "Band", "Circle", "Pact", "Watch", "Host", "Legion"]
    static let maisons = ["Ordre", "Maison", "Bande", "Cercle", "Pacte", "Guet", "Ost", "Légion"]

    /// Three rivals to choose from, around the player's rating and strength.
    public static func rivals(rating: Int, strength: Double, seed: UInt64) -> [Rival] {
        var dice = Dice(seed, 0xA4E)
        return [-80, 0, 90].map { gap in
            let name = dice.pick(syllables) + dice.pick(syllables).lowercased()
            let rivalRating = max(800, rating + gap + dice.between(-30, 30))
            // Those of a rating are about as strong as players who hold it: the player settles where they belong.
            let tier = max(1, Arena.tier(rating: rivalRating) * dice.range(0.94, 1.04))
            let team = Foes.pick(4, factions: [], tier: tier, seed: dice.next()).map(\.id)
            return Rival(name: name, rating: rivalRating, team: team, tier: tier)
        }
    }

    /// How strong the guilds of a rating are.
    public static func tier(rating: Int) -> Double { max(4, 10 + Double(rating - 900) / 28) }

    public static func waves(_ rival: Rival) -> [[Fighter]] { [rival.team.compactMap { Roster.byID[$0] }.map { Foes.make($0, tier: rival.tier) }] }

    /// Points won or lost.
    public static func points(won: Bool, rating: Int, against rival: Int) -> Int {
        let expected = 1 / (1 + pow(10, Double(rival - rating) / 400))
        return Int((32 * ((won ? 1 : 0) - expected)).rounded())
    }

    public static func reward(won: Bool, dice: inout Dice) -> Loot {
        var loot = Loot()
        loot.add(.medals, won ? Double(dice.between(4, 7)) : 1)
        loot.add(.gold, won ? 1_500 : 300)
        return loot
    }
}
