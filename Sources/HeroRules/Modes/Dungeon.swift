import Foundation

/// Places with a boss at the end of every stage: the gear dungeons, the labyrinth of scrolls, the four keeps of potions.
public enum Dungeon: String, Codable, CaseIterable, Sendable {
    case wyrm, golem, knight, spider, labyrinth, tideKeep, emberKeep, groveKeep, voidKeep

    public static let stages = 25

    public var name: Phrase {
        switch self {
        case .wyrm: Phrase("Wyrm's Lair", "L'Antre du Wyrm")
        case .golem: Phrase("Crystal Peak", "Le Pic de cristal")
        case .knight: Phrase("Fortress of Cinders", "La Forteresse des cendres")
        case .spider: Phrase("The Swarm Nest", "Le Nid de l'essaim")
        case .labyrinth: Phrase("The Labyrinth", "Le Labyrinthe")
        case .tideKeep: Phrase("Tide Keep", "Sanctuaire de la marée")
        case .emberKeep: Phrase("Ember Keep", "Sanctuaire de la braise")
        case .groveKeep: Phrase("Grove Keep", "Sanctuaire du bosquet")
        case .voidKeep: Phrase("Void Keep", "Sanctuaire du néant")
        }
    }

    /// What it is for, in a few words.
    public var gives: Phrase {
        switch self {
        case .wyrm: Phrase("Gear: Haste, Assault, Keenness, Momentum, Fury", "Équipement : Célérité, Assaut, Acuité, Élan, Furie")
        case .golem: Phrase("Gear: Frost, Reprisal, Tenacity, Everlasting, Bulwark", "Équipement : Givre, Représailles, Ténacité, Pérenne, Rempart")
        case .knight: Phrase("Gear: Precision, Daze, Venom, Shatter, Ruin", "Équipement : Précision, Vertige, Venin, Fracas, Ruine")
        case .spider: Phrase("Gear: Leech, Aegis, Vigor, Haste", "Équipement : Sangsue, Égide, Vigueur, Célérité")
        case .labyrinth: Phrase("Mastery scrolls", "Parchemins de maîtrise")
        case .tideKeep, .emberKeep, .groveKeep, .voidKeep: Phrase("Ascension potions of its affinity", "Potions d'ascension de son affinité")
        }
    }

    public var sets: [GearSet] {
        switch self {
        case .wyrm: [.haste, .assault, .keenness, .momentum, .fury]
        case .golem: [.frost, .reprisal, .tenacity, .everlasting, .bulwark]
        case .knight: [.precision, .daze, .venom, .shatter, .ruin]
        case .spider: [.leech, .aegis, .vigor, .haste]
        default: []
        }
    }

    public var keep: Affinity? {
        switch self {
        case .tideKeep: .tide
        case .emberKeep: .ember
        case .groveKeep: .grove
        case .voidKeep: .void
        default: nil
        }
    }

    /// The boss: a unit of the pack, with the place's own rules.
    public var boss: String {
        switch self {
        case .wyrm: "boss_skyfalltyrant"
        case .golem: "boss_crystal"
        case .knight: "boss_chaosknight"
        case .spider: "boss_antiswarm"
        case .labyrinth: "boss_sandpanther"
        case .tideKeep: "boss_malyk"
        case .emberKeep: "boss_shadowlord"
        case .groveKeep: "boss_invader"
        case .voidKeep: "boss_umbra"
        }
    }

    public func tier(_ stage: Int) -> Double { (keep != nil ? 8 : 12) + Double(max(1, min(Dungeon.stages, stage)) - 1) * (keep != nil ? 3.2 : 3.6) }

    public func energy(_ stage: Int) -> Int { (keep != nil ? 6 : 8) + stage / 5 * 2 }

    /// The boss's own ways: what makes each place ask for a different team.
    func rules(_ id: String) -> [SkillData] {
        func skill(_ n: String, _ name: Phrase, _ kind: SkillKind, cooldown: Int = 0, aim: Aim = .enemy, _ actions: [Action], trigger: Trigger? = nil, odds: Double = 1) -> SkillData {
            SkillData(id: "\(rawValue).\(n)", name: name, kind: kind, cooldown: cooldown, aim: aim, actions: actions, trigger: trigger, odds: odds)
        }
        let bite = skill("1", Phrase("Crushing Blow", "Coup écrasant"), .basic, [.hit(.aimed, .attack, multiplier: 3.2, hits: 1)])
        switch self {
        case .wyrm:
            return [bite, skill("2", Phrase("Searing Breath", "Souffle brûlant"), .active, cooldown: 3, aim: .enemies, [.hit(.aimed, .attack, multiplier: 2.6, hits: 1), .apply(.defenseDown, .aimed, value: 60, turns: 2, chance: 0.8)]),
                    skill("p", Phrase("Wrath", "Courroux"), .passive, [.apply(.attackUp, .me, value: 25, turns: 1, chance: 1)], trigger: .struck, odds: 0.15)]
        case .golem:
            return [bite, skill("2", Phrase("Shard Storm", "Tempête d'éclats"), .active, cooldown: 3, aim: .enemies, [.hit(.aimed, .defense, multiplier: 2.2, hits: 1)]),
                    skill("p", Phrase("Mirror Skin", "Peau miroir"), .passive, [.apply(.reflect, .me, value: 20, turns: 99, chance: 1), .apply(.regeneration, .me, value: 2, turns: 99, chance: 1)], trigger: .battleStart)]
        case .knight:
            return [bite, skill("2", Phrase("Fortress Stance", "Posture de forteresse"), .active, cooldown: 3, aim: .me, [.apply(.blockDamage, .me, value: 0, turns: 1, chance: 1), .apply(.counterattack, .me, value: 0, turns: 1, chance: 1)]),
                    skill("3", Phrase("Cinder Charge", "Charge de cendres"), .active, cooldown: 4, aim: .enemies, [.hit(.aimed, .attack, multiplier: 2.8, hits: 1), .apply(.stun, .aimed, value: 0, turns: 1, chance: 0.4)])]
        case .spider:
            return [skill("1", Phrase("Venom Fang", "Croc venimeux"), .basic, [.hit(.aimed, .attack, multiplier: 2.4, hits: 1), .apply(.poison, .aimed, value: 5, turns: 2, chance: 0.75)]),
                    skill("2", Phrase("Swarm", "Essaim"), .active, cooldown: 3, aim: .enemies, [.hit(.aimed, .attack, multiplier: 1.2, hits: 2), .apply(.poison, .aimed, value: 2.5, turns: 3, chance: 0.6), .apply(.healReduction, .aimed, value: 50, turns: 2, chance: 0.6)])]
        case .labyrinth:
            return [bite, skill("2", Phrase("Gore", "Encorner"), .active, cooldown: 2, [.hit(.aimed, .attack, multiplier: 5.5, hits: 1), .apply(.weaken, .aimed, value: 25, turns: 2, chance: 0.75)])]
        case .tideKeep, .emberKeep, .groveKeep, .voidKeep:
            return [bite, skill("2", Phrase("Keeper's Call", "Appel du gardien"), .active, cooldown: 3, aim: .enemies, [.hit(.aimed, .attack, multiplier: 2.4, hits: 1), .meter(.aimed, delta: -20, chance: 0.6)])]
        }
    }

    public func waves(_ stage: Int) -> [[Fighter]] {
        let tier = tier(stage), seed = Dice.hash("dungeon:\(rawValue):\(stage)")
        let guards = Foes.pick(2, factions: [], tier: tier, seed: seed).map { data -> Fighter in
            var f = Foes.make(data, tier: tier)
            if let keep { f.affinity = keep }
            return f
        }
        guard let data = Roster.byID[boss] else { return [guards] }
        var big = Foes.make(data, tier: tier + 4, boss: true, health: 1.2)
        big.skills = rules(id)
        // Named mechanics: power alone does not pass them, the right hero does.
        switch self {
        case .knight: big.powers.append(.ward(hits: 4 + stage / 4))
        case .tideKeep, .emberKeep, .groveKeep, .voidKeep: big.powers.append(.renewal(0.05 + Double(stage) * 0.002))
        default: break
        }
        if let keep { big.affinity = keep }
        return [guards, [big]]
    }

    var id: String { rawValue }

    public func reward(_ stage: Int, dice: inout Dice, nextID: () -> String) -> Loot {
        var loot = Loot()
        let tier = tier(stage)
        loot.xp = (18 * pow(1.112, tier)).rounded()
        loot.add(.gold, (60 * pow(1.05, tier)).rounded())
        if let keep {
            let size = stage < 9 ? 1 : stage < 18 ? 2 : 3
            loot.add(.potion(keep, size: size), Double(dice.between(1, 3)))
            if dice.chance(0.3) { loot.add(.potion(keep, size: max(1, size - 1)), 2) }
        } else if self == .labyrinth {
            loot.add(.scroll(stage < 10 ? .plain : stage < 20 ? .advanced : .divine), Double(dice.between(stage < 10 ? 4 : 2, stage < 10 ? 9 : 5)))
        } else {
            let pieces = stage >= 20 ? 2 : 1
            for _ in 0..<pieces {
                let stars = max(2, min(6, 2 + stage / 5 + (dice.chance(0.3) ? 1 : 0)))
                let rarity: Rarity = dice.weighted([(.uncommon, max(0, 30 - Double(stage))), (.rare, 40), (.epic, 15 + Double(stage) * 1.4), (.legendary, Double(stage) * 0.9), (.mythic, stage >= 22 ? 1.5 : 0)])
                loot.pieces.append(Piece.make(id: nextID(), slot: dice.pick(Array(Slot.allCases.prefix(6))), set: dice.pick(sets), faction: nil, rarity: rarity, stars: stars, dice: &dice))
            }
        }
        if dice.chance(0.01) { loot.add(.shard(.ancient), 1) }
        return loot
    }
}
