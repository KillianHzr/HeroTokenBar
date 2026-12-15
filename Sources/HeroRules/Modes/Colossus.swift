import Foundation

/// The colossus: one huge boss, struck twice a day. It never falls; what counts is the damage dealt, which opens a chest.
public enum Colossus {
    public static let unit = "boss_borealjuggernaut"
    /// The colossus's own turns before it leaves.
    public static let turns = 50

    public enum Level: Int, Codable, CaseIterable, Sendable {
        case easy, normal, hard, brutal, nightmare, ultra

        public var name: Phrase {
            switch self {
            case .easy: Phrase("Easy", "Facile")
            case .normal: Phrase("Normal", "Normal")
            case .hard: Phrase("Hard", "Difficile")
            case .brutal: Phrase("Brutal", "Brutal")
            case .nightmare: Phrase("Nightmare", "Cauchemar")
            case .ultra: Phrase("Ultra nightmare", "Ultra-cauchemar")
            }
        }

        public var tier: Double { [20.0, 38, 55, 70, 85, 105][rawValue] }

        /// Damage for each chest, from the smallest to the best.
        public var chests: [Double] {
            let unit = [25_000.0, 90_000, 300_000, 900_000, 2_500_000, 7_000_000][rawValue]
            return [0.2, 0.5, 1, 2, 4, 8].map { ($0 * unit).rounded() }
        }
    }

    public static func boss(_ level: Level) -> Fighter {
        let data = Roster.byID[unit] ?? Roster.all[0]
        var big = Foes.make(data, tier: level.tier, boss: true, health: 1)
        // It is not meant to fall: what matters is how much it takes.
        big.stats[.health] = 1e12
        big.health = 1e12
        big.stats[.speed] = 150 + Double(level.rawValue) * 10
        big.skills = [
            SkillData(id: "colossus.1", name: Phrase("Stomp", "Piétinement"), kind: .basic, aim: .enemies, actions: [.hit(.aimed, .attack, multiplier: 1.6, hits: 1), .apply(.defenseDown, .aimed, value: 60, turns: 2, chance: 0.5)]),
            SkillData(id: "colossus.2", name: Phrase("Frozen Fist", "Poing gelé"), kind: .active, cooldown: 2, actions: [.hit(.aimed, .attack, multiplier: 4.5, hits: 1), .apply(.stun, .aimed, value: 0, turns: 1, chance: 0.6)]),
            SkillData(id: "colossus.3", name: Phrase("Glacier Fall", "Chute du glacier"), kind: .active, cooldown: 3, aim: .enemies, actions: [.hit(.aimed, .attack, multiplier: 2.4, hits: 1), .apply(.speedDown, .aimed, value: 30, turns: 2, chance: 0.6)]),
        ]
        return big
    }

    public static func setup(_ heroes: [Fighter], level: Level, seed: UInt64) -> BattleSetup {
        // Its turns are what is counted: with the heroes' turns, a fight lasts about this long.
        BattleSetup(heroes: heroes, waves: [[boss(level)]], seed: seed, turnLimit: turns * (heroes.count + 1) * 2)
    }

    /// The chest for this damage: 0 none, 1 to 6.
    public static func chest(_ damage: Double, level: Level) -> Int { level.chests.lastIndex { damage >= $0 }.map { $0 + 1 } ?? 0 }

    public static func reward(chest: Int, level: Level, dice: inout Dice, nextID: () -> String) -> Loot {
        var loot = Loot()
        guard chest > 0 else { return loot }
        let worth = Double(chest) * (1 + Double(level.rawValue) * 0.6)
        loot.add(.gold, (2_000 * worth).rounded())
        if dice.chance(min(0.9, 0.1 * worth)) { loot.add(.shard(.ancient), 1) }
        if dice.chance(min(1, 0.12 * worth)) { loot.add(.book(level.rawValue >= 4 ? .legendary : level.rawValue >= 2 ? .epic : .rare), 1) }
        if level.rawValue >= 3, dice.chance(0.05 * worth) { loot.add(.shard(.sacred), 1) }
        if level.rawValue >= 4, chest == 6, dice.chance(level == .ultra ? 0.2 : 0.06) { loot.add(.shard(.primal), 1) }
        if level.rawValue >= 2, dice.chance(0.2 * worth) { loot.add(.shard(.void), 1) }
        // Trinkets come from here, bound to a faction.
        let trinkets = min(4, chest / 2 + 1)
        for _ in 0..<trinkets {
            let rarity: Rarity = dice.weighted([(.rare, 50), (.epic, 30 + worth * 2), (.legendary, worth * 2.5), (.mythic, level == .ultra ? 3 : 0)])
            loot.pieces.append(Piece.make(id: nextID(), slot: dice.pick([.ring, .amulet, .banner]), set: nil, faction: dice.pick(Faction.all).id, rarity: rarity,
                                          stars: min(6, 3 + level.rawValue / 2 + (dice.chance(0.4) ? 1 : 0)), dice: &dice))
        }
        loot.add(.potion(dice.pick(Affinity.allCases), size: level.rawValue >= 3 ? 2 : 1), Double(chest))
        return loot
    }
}

/// The spire: a hundred and twenty floors, a boss every ten, a floor at a time.
public enum Tower {
    public static let floors = 120

    /// A floor is as strong as the campaign somewhere on its first five acts (one wave only, so a little easier): the first
    /// floors lag behind the road (the boss of floor 10 must fall in the first days), the top comes with the fifth act's
    /// end, four or five months in.
    public static func tier(_ floor: Int) -> Double {
        let share = Double(max(1, min(floors, floor))) / Double(floors), road = 5 * Campaign.chapters * Campaign.stages - 1
        return Campaign.tier(StageID.all[Int((pow(share, 1.5) * Double(road)).rounded())])
    }

    /// The bosses of the month, one for each tenth floor.
    public static func boss(floor: Int, month: Int) -> HeroData {
        let pool = Foes.bosses.filter { $0.id != Colossus.unit && !Dungeon.allCases.map(\.boss).contains($0.id) }
        var dice = Dice(Dice.hash("tower:\(month)"))
        let order = dice.sample(pool, pool.count)
        return order.isEmpty ? Roster.all[0] : order[(floor / 10 - 1 + order.count) % order.count]
    }

    public static func waves(_ floor: Int, month: Int) -> [[Fighter]] {
        let tier = tier(floor), seed = Dice.hash("tower:\(month):\(floor)")
        if floor % 10 == 0 {
            let guards = Foes.pick(2, factions: [], tier: tier, seed: seed).map { Foes.make($0, tier: tier) }
            // A boss at its floor's own strength: its kit makes the wall, not a jump in level (a jump held the team for weeks).
            return [guards + [Foes.make(boss(floor: floor, month: month), tier: tier, boss: true, health: 0.8)]]
        }
        return [Foes.pick(floor % 3 == 0 ? 4 : 3, factions: [], tier: tier, seed: seed).map { Foes.make($0, tier: tier) }]
    }

    public static func reward(_ floor: Int, dice: inout Dice, nextID: () -> String) -> Loot {
        var loot = Loot()
        let tier = tier(floor)
        loot.add(.gold, (90 * pow(1.05, tier)).rounded())
        if floor % 10 == 0 {
            loot.add(.shard(floor % 40 == 0 ? .sacred : .ancient), floor >= 60 ? 2 : 1)
            if floor == Tower.floors { loot.add(.shard(.primal), 1) }
            loot.add(.book(floor >= 80 ? .legendary : floor >= 40 ? .epic : .rare), 1)
        } else if floor % 5 == 0 {
            loot.add(.crystals, 30)
        } else if dice.chance(0.4) {
            let stars = max(3, min(6, 3 + floor / 30))
            loot.pieces.append(Piece.make(id: nextID(), slot: dice.pick(Array(Slot.allCases.prefix(6))), set: dice.pick(GearSet.allCases), faction: nil,
                                          rarity: dice.weighted([(.rare, 40), (.epic, 40), (.legendary, Double(floor) / 6)]), stars: stars, dice: &dice))
        }
        return loot
    }
}

/// A trial for each faction: twenty-one stages, only its own heroes may enter.
public enum Trial {
    public static let stages = 21

    public static func tier(_ stage: Int) -> Double { 18 + Double(max(1, min(stages, stage)) - 1) * 3.6 }

    public static func waves(faction: String, stage: Int) -> [[Fighter]] {
        let tier = tier(stage), seed = Dice.hash("trial:\(faction):\(stage)")
        return (0..<2).map { wave in
            let foes = Foes.pick(wave == 1 ? 4 : 3, factions: [faction], tier: tier, seed: seed &+ UInt64(wave))
            return foes.enumerated().map { Foes.make($0.element, tier: tier, boss: wave == 1 && $0.offset == 0 && stage % 7 == 0, health: 0.8) }
        }
    }

    public static func reward(faction: String, stage: Int, dice: inout Dice, nextID: () -> String) -> Loot {
        var loot = Loot()
        loot.add(.gold, (80 * pow(1.05, tier(stage))).rounded())
        if dice.chance(0.5) {
            loot.pieces.append(Piece.make(id: nextID(), slot: dice.pick([.ring, .amulet, .banner]), set: nil, faction: faction,
                                          rarity: dice.weighted([(.rare, 40), (.epic, 30 + Double(stage)), (.legendary, Double(stage))]), stars: max(2, min(6, 2 + stage / 4)), dice: &dice))
        }
        return loot
    }

    /// The first time a seventh, fourteenth or twenty-first stage falls: a hero of the faction.
    public static func firstReward(faction: String, stage: Int, seed: UInt64) -> Loot {
        var loot = Loot()
        loot.add(.crystals, 20)
        var dice = Dice(seed, Dice.hash("trialprize:\(faction):\(stage)"))
        let heroes = Roster.of(faction: faction).filter { !$0.isBoss }
        switch stage {
        case 7: if let pick = heroes.filter({ $0.rarity == .epic }).randomElement(using: &dice) { loot.heroes.append(pick.id) }
        case 14: loot.add(.book(.legendary), 1); loot.add(.shard(.sacred), 1)
        case 21: if let pick = heroes.filter({ $0.rarity == .legendary }).randomElement(using: &dice) { loot.heroes.append(pick.id) }
        default: break
        }
        return loot
    }
}
