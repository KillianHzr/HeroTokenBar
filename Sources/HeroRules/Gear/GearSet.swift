import Foundation

/// A power some gear sets give in battle, beyond plain stats.
public enum Power: Sendable, Hashable, Codable {
    /// Heals this share of the damage dealt.
    case lifesteal(Double)
    /// Ignores this share of the target's defense.
    case pierce(Double)
    /// Chance of an extra turn after a turn.
    case relentless(Double)
    /// Chance of a counterattack when struck.
    case retaliate(Double)
    /// Chance, per blow dealt, to put this debuff for a turn or two.
    case onHit(EffectKind, chance: Double, value: Double, turns: Int)
    /// Chance, when struck, to put this debuff on the one who struck.
    case whenStruck(EffectKind, chance: Double, value: Double, turns: Int)
    /// Heals this share of maximum health at the start of each turn.
    case renewal(Double)
    /// A shield of this share of maximum health for the first turns.
    case aegis(Double, turns: Int)
    /// Chance, per blow, to deal this share of the target's maximum health on top (capped on bosses).
    case crush(chance: Double, share: Double)
    /// A boss's guard: it takes this many blows, each cut to a fifth, and blocks debuffs while it stands; it comes back at each of
    /// the bearer's turns. Many quick blows break it; slowing the bearer keeps it broken longer.
    case ward(hits: Int)
}

/// A family of armor pieces: two or four of the same give their bonus, several times if there are enough.
public enum GearSet: String, Codable, CaseIterable, Sendable {
    case vigor, assault, bulwark, haste, precision, tenacity, keenness, ruin
    case leech, shatter, momentum, reprisal, frost, venom, daze, everlasting, aegis, fury

    /// Pieces needed for the bonus.
    public var pieces: Int {
        switch self {
        case .vigor, .assault, .bulwark, .haste, .precision, .tenacity, .keenness, .ruin: 2
        default: 4
        }
    }

    public var stats: [Bonus] {
        switch self {
        case .vigor: [Bonus(.share(.health), 15)]
        case .assault: [Bonus(.share(.attack), 15)]
        case .bulwark: [Bonus(.share(.defense), 15)]
        case .haste: [Bonus(.share(.speed), 12)]
        case .precision: [Bonus(.flat(.accuracy), 40)]
        case .tenacity: [Bonus(.flat(.resistance), 40)]
        case .keenness: [Bonus(.flat(.critRate), 12)]
        case .ruin: [Bonus(.flat(.critDamage), 20)]
        case .everlasting: [Bonus(.share(.health), 15)]
        case .fury: [Bonus(.share(.attack), 10), Bonus(.flat(.critRate), 5)]
        default: []
        }
    }

    public var power: Power? {
        switch self {
        case .leech: .lifesteal(0.3)
        case .shatter: .pierce(0.25)
        case .momentum: .relentless(0.18)
        case .reprisal: .retaliate(0.25)
        case .frost: .whenStruck(.freeze, chance: 0.2, value: 0, turns: 1)
        case .venom: .onHit(.poison, chance: 0.5, value: 2.5, turns: 2)
        case .daze: .onHit(.stun, chance: 0.18, value: 0, turns: 1)
        case .everlasting: .renewal(0.03)
        case .aegis: .aegis(0.3, turns: 2)
        default: nil
        }
    }

    public var name: Phrase {
        switch self {
        case .vigor: Phrase("Vigor", "Vigueur")
        case .assault: Phrase("Assault", "Assaut")
        case .bulwark: Phrase("Bulwark", "Rempart")
        case .haste: Phrase("Haste", "Célérité")
        case .precision: Phrase("Precision", "Précision")
        case .tenacity: Phrase("Tenacity", "Ténacité")
        case .keenness: Phrase("Keenness", "Acuité")
        case .ruin: Phrase("Ruin", "Ruine")
        case .leech: Phrase("Leech", "Sangsue")
        case .shatter: Phrase("Shatter", "Fracas")
        case .momentum: Phrase("Momentum", "Élan")
        case .reprisal: Phrase("Reprisal", "Représailles")
        case .frost: Phrase("Frost", "Givre")
        case .venom: Phrase("Venom", "Venin")
        case .daze: Phrase("Daze", "Vertige")
        case .everlasting: Phrase("Everlasting", "Pérenne")
        case .aegis: Phrase("Aegis", "Égide")
        case .fury: Phrase("Fury", "Furie")
        }
    }

    /// What the set does, said plainly.
    public var effect: Phrase {
        switch self {
        case .vigor: Phrase("HP +15%", "PV +15 %")
        case .assault: Phrase("ATK +15%", "ATQ +15 %")
        case .bulwark: Phrase("DEF +15%", "DÉF +15 %")
        case .haste: Phrase("SPD +12%", "VIT +12 %")
        case .precision: Phrase("ACC +40", "PRÉC +40")
        case .tenacity: Phrase("RES +40", "RÉS +40")
        case .keenness: Phrase("C.RATE +12%", "TX CRIT +12 %")
        case .ruin: Phrase("C.DMG +20%", "DGT CRIT +20 %")
        case .leech: Phrase("Heals 30% of the damage dealt", "Soigne de 30 % des dégâts infligés")
        case .shatter: Phrase("Ignores 25% of the target's DEF", "Ignore 25 % de la DÉF de la cible")
        case .momentum: Phrase("18% chance of an extra turn", "18 % de chances de rejouer")
        case .reprisal: Phrase("25% chance to counterattack when struck", "25 % de chances de riposter quand on est frappé")
        case .frost: Phrase("20% chance to freeze whoever strikes", "20 % de chances de geler l'attaquant")
        case .venom: Phrase("50% chance to poison on each hit", "50 % de chances d'empoisonner à chaque coup")
        case .daze: Phrase("18% chance to stun on each hit", "18 % de chances d'étourdir à chaque coup")
        case .everlasting: Phrase("HP +15%, heals 3% each turn", "PV +15 %, soigne de 3 % à chaque tour")
        case .aegis: Phrase("A shield of 30% HP for the first two turns", "Un bouclier de 30 % des PV pour les deux premiers tours")
        case .fury: Phrase("ATK +10%, C.RATE +5%", "ATQ +10 %, TX CRIT +5 %")
        }
    }

    /// How many times each set's bonus counts for this gear.
    public static func complete(_ pieces: [Piece]) -> [(GearSet, Int)] {
        var counts: [GearSet: Int] = [:]
        for piece in pieces { if let set = piece.set { counts[set, default: 0] += 1 } }
        return counts.keys.sorted { $0.rawValue < $1.rawValue }.compactMap { set in
            let times = counts[set]! / set.pieces
            return times > 0 ? (set, times) : nil
        }
    }
}
