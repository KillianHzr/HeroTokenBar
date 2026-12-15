import Foundation

/// Where a piece of gear is worn. The first six are armor, the last three trinkets, bound to a faction.
public enum Slot: String, Codable, CaseIterable, Sendable {
    case weapon, helmet, shield, gloves, chest, boots, ring, amulet, banner

    public var isTrinket: Bool { self == .ring || self == .amulet || self == .banner }

    public var name: Phrase {
        switch self {
        case .weapon: Phrase("Weapon", "Arme")
        case .helmet: Phrase("Helmet", "Casque")
        case .shield: Phrase("Shield", "Bouclier")
        case .gloves: Phrase("Gloves", "Gants")
        case .chest: Phrase("Chest", "Plastron")
        case .boots: Phrase("Boots", "Bottes")
        case .ring: Phrase("Ring", "Anneau")
        case .amulet: Phrase("Amulet", "Amulette")
        case .banner: Phrase("Banner", "Bannière")
        }
    }

    /// The main stats this slot can carry.
    public var mains: [Bonus.Kind] {
        switch self {
        case .weapon: [.flat(.attack)]
        case .helmet: [.flat(.health)]
        case .shield: [.flat(.defense)]
        case .gloves: [.share(.health), .share(.attack), .share(.defense), .flat(.critRate), .flat(.critDamage)]
        case .chest: [.share(.health), .share(.attack), .share(.defense), .flat(.accuracy), .flat(.resistance)]
        case .boots: [.share(.health), .share(.attack), .share(.defense), .flat(.speed)]
        case .ring: [.flat(.health), .flat(.attack), .flat(.defense)]
        case .amulet: [.flat(.health), .flat(.attack), .flat(.defense), .flat(.critDamage)]
        case .banner: [.flat(.health), .flat(.attack), .flat(.defense), .flat(.accuracy), .flat(.resistance)]
        }
    }
}

/// A stat a piece of gear gives: points, or a share of the hero's base stat.
public struct Bonus: Sendable, Hashable, Codable {
    public enum Kind: Sendable, Hashable, Codable {
        case flat(Stat)
        case share(Stat)

        public var stat: Stat { switch self { case .flat(let s), .share(let s): s } }
    }

    public var kind: Kind
    public var value: Double
    /// Times a sub-stat was raised by the upgrades.
    public var rolls: Int

    public init(_ kind: Kind, _ value: Double, rolls: Int = 0) {
        self.kind = kind
        self.value = value
        self.rolls = rolls
    }
}

/// One piece of gear.
public struct Piece: Sendable, Hashable, Codable, Identifiable {
    public var id: String
    public var slot: Slot
    /// Armor only: the set it belongs to.
    public var set: GearSet?
    /// Trinkets only: the faction whose heroes may wear it.
    public var faction: String?
    public var rarity: Rarity
    /// 1 to 6.
    public var stars: Int
    /// +0 to +16.
    public var level: Int
    public var main: Bonus.Kind
    public var subs: [Bonus]
    public var isLocked: Bool
    /// The hero wearing it.
    public var wornBy: String?

    public init(id: String, slot: Slot, set: GearSet?, faction: String? = nil, rarity: Rarity, stars: Int, level: Int = 0, main: Bonus.Kind, subs: [Bonus], isLocked: Bool = false, wornBy: String? = nil) {
        self.id = id
        self.slot = slot
        self.set = set
        self.faction = faction
        self.rarity = rarity
        self.stars = stars
        self.level = level
        self.main = main
        self.subs = subs
        self.isLocked = isLocked
        self.wornBy = wornBy
    }

    /// The main stat's value now.
    public var mainValue: Double { GearRules.main(main, stars: stars, level: level) }
}

/// What gear does, in numbers.
public enum GearRules {
    public static let maxLevel = 16
    /// Sub-stats at +0, by rarity: common none, legendary four, mythic four of a higher roll.
    public static func startingSubs(_ rarity: Rarity) -> Int { min(4, rarity.rawValue) }

    /// The main stat at +0 of a 1-star piece, and at +16 of a 6-star one.
    static let mainRange: [Bonus.Kind: (Double, Double)] = [
        .flat(.attack): (10, 265), .flat(.health): (150, 4_080), .flat(.defense): (10, 265),
        .share(.attack): (1, 60), .share(.health): (1, 60), .share(.defense): (1, 60),
        .flat(.speed): (1, 45), .flat(.critRate): (1, 60), .flat(.critDamage): (1, 80),
        .flat(.accuracy): (2, 96), .flat(.resistance): (2, 96),
    ]

    public static func main(_ kind: Bonus.Kind, stars: Int, level: Int) -> Double {
        guard let (low, high) = mainRange[kind] else { return 0 }
        // Stars weigh more than levels: a 6-star at +0 beats a 4-star at +16 on most stats.
        let starShare = Double(max(1, min(6, stars)) - 1) / 5, levelShare = Double(max(0, min(maxLevel, level))) / Double(maxLevel)
        let top = low + (high - low) * (0.25 + 0.75 * starShare)
        return (low + (top - low) * (0.22 + 0.78 * levelShare)).rounded()
    }

    /// A sub-stat's roll, by stars: the low and the high.
    static let subRange: [Bonus.Kind: (Double, Double)] = [
        .flat(.attack): (5, 20), .flat(.health): (70, 280), .flat(.defense): (5, 20),
        .share(.attack): (1, 6), .share(.health): (1, 6), .share(.defense): (1, 6),
        .flat(.speed): (1, 6), .flat(.critRate): (1, 6), .flat(.critDamage): (1, 7),
        .flat(.accuracy): (2, 10), .flat(.resistance): (2, 10),
    ]

    public static let subKinds: [Bonus.Kind] = Array(subRange.keys).sorted { "\($0)" < "\($1)" }

    public static func subRoll(_ kind: Bonus.Kind, stars: Int, dice: inout Dice) -> Double {
        guard let (low, high) = subRange[kind] else { return 0 }
        let scale = 0.45 + 0.11 * Double(max(1, min(6, stars)))
        return max(1, (dice.range(low, high) * scale).rounded())
    }

    /// The chance an upgrade from `level` to the next succeeds.
    public static func upgradeChance(from level: Int, rarity: Rarity) -> Double {
        let base = [1.0, 0.95, 0.9, 0.85, 0.8, 0.75, 0.7, 0.65, 0.6, 0.55, 0.5, 0.45, 0.4, 0.3, 0.25, 0.2][max(0, min(15, level))]
        return max(0.1, base - Double(rarity.rawValue) * 0.02)
    }

    /// Gold for one try.
    public static func upgradeCost(from level: Int, stars: Int, rarity: Rarity) -> Double {
        (Double(stars) * 140 + Double(rarity.rawValue) * 90) * pow(1.32, Double(level))
    }

    /// Gold when sold.
    public static func price(_ piece: Piece) -> Double { (Double(piece.stars * piece.stars) * 60 + Double(piece.rarity.rawValue) * 250) * (1 + Double(piece.level) / 8) }
}

extension Bonus.Kind: Comparable {
    public static func < (lhs: Bonus.Kind, rhs: Bonus.Kind) -> Bool { "\(lhs)" < "\(rhs)" }
}

extension Piece {
    /// One try at the next level: on success, at +4, +8, +12 and +16 a sub-stat is added or raised.
    public mutating func upgrade(dice: inout Dice) -> Bool {
        guard level < GearRules.maxLevel else { return false }
        guard dice.chance(GearRules.upgradeChance(from: level, rarity: rarity)) else { return false }
        level += 1
        if level % 4 == 0 {
            if subs.count < 4 {
                let taken = Set(subs.map(\.kind) + [main])
                if let kind = GearRules.subKinds.filter({ !taken.contains($0) }).sorted().randomElement(using: &dice) {
                    subs.append(Bonus(kind, GearRules.subRoll(kind, stars: stars, dice: &dice)))
                }
            } else if !subs.isEmpty {
                let k = dice.roll(subs.count)
                subs[k].value += GearRules.subRoll(subs[k].kind, stars: stars, dice: &dice)
                subs[k].rolls += 1
            }
        }
        return true
    }

    /// A new piece, as a dungeon or a chest gives it.
    public static func make(id: String, slot: Slot, set: GearSet?, faction: String?, rarity: Rarity, stars: Int, dice: inout Dice) -> Piece {
        let main = dice.pick(slot.mains)
        var subs: [Bonus] = []
        var pool = GearRules.subKinds.filter { $0 != main }
        for _ in 0..<GearRules.startingSubs(rarity) where !pool.isEmpty {
            let kind = pool.remove(at: dice.roll(pool.count))
            subs.append(Bonus(kind, GearRules.subRoll(kind, stars: stars, dice: &dice) * (rarity == .mythic ? 1.3 : 1)))
        }
        return Piece(id: id, slot: slot, set: slot.isTrinket ? nil : set, faction: slot.isTrinket ? faction : nil, rarity: rarity, stars: stars, main: main, subs: subs)
    }
}
