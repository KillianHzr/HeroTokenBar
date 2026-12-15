import Foundation

/// A mastery a hero learns with scrolls: three trees, six tiers, a tier opens once two of the one before are learnt.
public struct Mastery: Sendable, Hashable, Identifiable {
    public enum Tree: String, Sendable, CaseIterable { case offense, defense, support }
    public enum Scroll: String, Sendable, Codable, CaseIterable { case plain, advanced, divine }

    public let id: String
    public let tree: Tree
    public let tier: Int
    public let name: Phrase
    public let text: Phrase
    public let stats: [Stat: Double]
    public let power: Power?

    public var scroll: Scroll { tier <= 2 ? .plain : tier <= 4 ? .advanced : .divine }
    public var cost: Int { [0, 100, 150, 350, 500, 900, 1_200][tier] }

    init(_ id: String, _ tree: Tree, _ tier: Int, _ name: Phrase, _ text: Phrase, stats: [Stat: Double] = [:], power: Power? = nil) {
        self.id = id
        self.tree = tree
        self.tier = tier
        self.name = name
        self.text = text
        self.stats = stats
        self.power = power
    }

    public static let all: [Mastery] = [
        Mastery("whetted", .offense, 1, Phrase("Whetted Edge", "Lame affûtée"), Phrase("ATK +5%", "ATQ +5 %"), stats: [.attack: 5]),
        Mastery("deadeye", .offense, 1, Phrase("Deadeye", "Œil mortel"), Phrase("C.RATE +5%", "TX CRIT +5 %"), stats: [.critRate: 5]),
        Mastery("guardbreaker", .offense, 2, Phrase("Guardbreaker", "Brise-garde"), Phrase("Ignores 6% of DEF", "Ignore 6 % de la DÉF"), power: .pierce(0.06)),
        Mastery("rising", .offense, 2, Phrase("Rising Fury", "Fureur montante"), Phrase("C.DMG +10%", "DGT CRIT +10 %"), stats: [.critDamage: 10]),
        Mastery("hunter", .offense, 3, Phrase("Hunter's Eye", "Œil du chasseur"), Phrase("ACC +20", "PRÉC +20"), stats: [.accuracy: 20]),
        Mastery("bloodprice", .offense, 4, Phrase("Blood Price", "Prix du sang"), Phrase("Heals 5% of the damage dealt", "Soigne de 5 % des dégâts infligés"), power: .lifesteal(0.05)),
        Mastery("warpath", .offense, 5, Phrase("Warpath", "Sentier de guerre"), Phrase("5% chance of an extra turn", "5 % de chances de rejouer"), power: .relentless(0.05)),
        Mastery("giantbane", .offense, 6, Phrase("Giantbane", "Fléau des géants"), Phrase("30% chance per hit to deal 5% of the target's max HP more", "30 % de chances par coup d'infliger 5 % des PV max de la cible en plus"), power: .crush(chance: 0.3, share: 0.05)),
        Mastery("warlord", .offense, 6, Phrase("Warlord", "Seigneur de guerre"), Phrase("60% chance per turn to deal 10% of the target's max HP more", "60 % de chances par tour d'infliger 10 % des PV max de la cible en plus"), power: .crush(chance: 0.6, share: 0.1)),
        Mastery("ironskin", .defense, 1, Phrase("Ironskin", "Peau de fer"), Phrase("DEF +5%", "DÉF +5 %"), stats: [.defense: 5]),
        Mastery("stamina", .defense, 1, Phrase("Stamina", "Endurance"), Phrase("HP +4%", "PV +4 %"), stats: [.health: 4]),
        Mastery("willpower", .defense, 2, Phrase("Willpower", "Volonté"), Phrase("RES +15", "RÉS +15"), stats: [.resistance: 15]),
        Mastery("bulwark", .defense, 2, Phrase("Living Bulwark", "Rempart vivant"), Phrase("HP +3%, DEF +3%", "PV +3 %, DÉF +3 %"), stats: [.health: 3, .defense: 3]),
        Mastery("reprisal", .defense, 3, Phrase("Reprisal", "Représailles"), Phrase("10% chance to counterattack when struck", "10 % de chances de riposter quand on est frappé"), power: .retaliate(0.1)),
        Mastery("mending", .defense, 4, Phrase("Mending Flesh", "Chair qui se referme"), Phrase("Heals 2% of max HP each turn", "Soigne de 2 % des PV max à chaque tour"), power: .renewal(0.02)),
        Mastery("aegis", .defense, 5, Phrase("First Guard", "Première garde"), Phrase("A shield of 15% HP on the first turn", "Un bouclier de 15 % des PV au premier tour"), power: .aegis(0.15, turns: 1)),
        Mastery("fortress", .defense, 6, Phrase("Fortress", "Forteresse"), Phrase("DEF +10%, HP +6%", "DÉF +10 %, PV +6 %"), stats: [.defense: 10, .health: 6]),
        Mastery("scout", .support, 1, Phrase("Scout", "Éclaireur"), Phrase("SPD +4%", "VIT +4 %"), stats: [.speed: 4]),
        Mastery("lucid", .support, 1, Phrase("Lucid", "Lucidité"), Phrase("ACC +10", "PRÉC +10"), stats: [.accuracy: 10]),
        Mastery("quickmind", .support, 2, Phrase("Quick Mind", "Esprit vif"), Phrase("ACC +10, RES +10", "PRÉC +10, RÉS +10"), stats: [.accuracy: 10, .resistance: 10]),
        Mastery("tainted", .support, 3, Phrase("Tainted Blades", "Lames souillées"), Phrase("15% chance per hit to poison", "15 % de chances par coup d'empoisonner"), power: .onHit(.poison, chance: 0.15, value: 5, turns: 2)),
        Mastery("shackles", .support, 4, Phrase("Shackles", "Entraves"), Phrase("15% chance per hit to slow", "15 % de chances par coup de ralentir"), power: .onHit(.speedDown, chance: 0.15, value: 30, turns: 2)),
        Mastery("tailwind", .support, 5, Phrase("Tailwind", "Vent porteur"), Phrase("SPD +6%", "VIT +6 %"), stats: [.speed: 6]),
        Mastery("armsmaster", .support, 6, Phrase("Armsmaster", "Maître d'armes"), Phrase("8% chance of an extra turn", "8 % de chances de rejouer"), power: .relentless(0.08)),
    ]

    public static let byID: [String: Mastery] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    public static func bonuses(_ ids: [String]) -> [Stat: Double] {
        var out: [Stat: Double] = [:]
        for id in ids { for (stat, value) in byID[id]?.stats ?? [:] { out[stat, default: 0] += value } }
        return out
    }

    public static func powers(_ ids: [String]) -> [Power] { ids.compactMap { byID[$0]?.power } }

    /// Masteries a hero may learn: one point every five levels.
    public static func points(level: Int) -> Int { level / 5 }

    /// Whether this mastery may be learnt now: its tier is open, a point is free, and the one-of-two of tier six is kept.
    public static func canLearn(_ mastery: Mastery, knowing ids: [String], level: Int) -> Bool {
        guard !ids.contains(mastery.id), ids.count < points(level: level) else { return false }
        let known = ids.compactMap { byID[$0] }
        if mastery.tier > 1, known.filter({ $0.tree == mastery.tree && $0.tier == mastery.tier - 1 }).count < (mastery.tier == 2 ? 1 : 1) { return false }
        if mastery.tier == 6, known.contains(where: { $0.tree == mastery.tree && $0.tier == 6 }) { return false }
        return true
    }
}
