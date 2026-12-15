import Foundation

/// A buff or a debuff: what it does is in `BattleRules` and the battle; here, what it is called and which side it is on.
public enum EffectKind: String, Codable, CaseIterable, Sendable {
    // Buffs.
    case attackUp, defenseUp, speedUp, critRateUp, critDamageUp, accuracyUp, resistanceUp
    case shield, blockDamage, unkillable, counterattack, protection, regeneration, reflect, blockDebuffs, strengthen, veil
    // Debuffs.
    case attackDown, defenseDown, speedDown, critRateDown, critDamageDown, accuracyDown, resistanceDown
    case weaken, poison, burn, stun, freeze, sleep, provoke, fear, blockBuffs, silence, healReduction, leech, hex, bomb

    public var isBuff: Bool { EffectKind.allCases.firstIndex(of: self)! < EffectKind.allCases.firstIndex(of: .attackDown)! }

    /// Keeps the bearer from acting on its turn.
    public var skipsTurn: Bool { self == .stun || self == .freeze || self == .sleep || self == .fear }

    /// Several of it may be worn at once, each with its own turns.
    public var stacks: Bool { self == .poison || self == .bomb }

    /// The stat a plain "up" or "down" changes, and in which direction.
    public var stat: (Stat, Double)? {
        switch self {
        case .attackUp: (.attack, 1)
        case .defenseUp: (.defense, 1)
        case .speedUp: (.speed, 1)
        case .critRateUp: (.critRate, 1)
        case .critDamageUp: (.critDamage, 1)
        case .accuracyUp: (.accuracy, 1)
        case .resistanceUp: (.resistance, 1)
        case .attackDown: (.attack, -1)
        case .defenseDown: (.defense, -1)
        case .speedDown: (.speed, -1)
        case .critRateDown: (.critRate, -1)
        case .critDamageDown: (.critDamage, -1)
        case .accuracyDown: (.accuracy, -1)
        case .resistanceDown: (.resistance, -1)
        default: nil
        }
    }

    public var name: Phrase {
        switch self {
        case .attackUp: Phrase("Increase ATK", "Hausse d'ATQ")
        case .defenseUp: Phrase("Increase DEF", "Hausse de DÉF")
        case .speedUp: Phrase("Increase SPD", "Hausse de VIT")
        case .critRateUp: Phrase("Increase C.RATE", "Hausse du TX CRIT")
        case .critDamageUp: Phrase("Increase C.DMG", "Hausse des DGT CRIT")
        case .accuracyUp: Phrase("Increase ACC", "Hausse de PRÉC")
        case .resistanceUp: Phrase("Increase RES", "Hausse de RÉS")
        case .shield: Phrase("Shield", "Bouclier")
        case .blockDamage: Phrase("Block Damage", "Blocage des dégâts")
        case .unkillable: Phrase("Unkillable", "Immortel")
        case .counterattack: Phrase("Counterattack", "Riposte")
        case .protection: Phrase("Ally Protection", "Protection")
        case .regeneration: Phrase("Continuous Heal", "Soin continu")
        case .reflect: Phrase("Reflect Damage", "Renvoi des dégâts")
        case .blockDebuffs: Phrase("Block Debuffs", "Blocage des malus")
        case .strengthen: Phrase("Strengthen", "Renforcement")
        case .veil: Phrase("Veil", "Voile")
        case .attackDown: Phrase("Decrease ATK", "Baisse d'ATQ")
        case .defenseDown: Phrase("Decrease DEF", "Baisse de DÉF")
        case .speedDown: Phrase("Decrease SPD", "Baisse de VIT")
        case .critRateDown: Phrase("Decrease C.RATE", "Baisse du TX CRIT")
        case .critDamageDown: Phrase("Decrease C.DMG", "Baisse des DGT CRIT")
        case .accuracyDown: Phrase("Decrease ACC", "Baisse de PRÉC")
        case .resistanceDown: Phrase("Decrease RES", "Baisse de RÉS")
        case .weaken: Phrase("Weaken", "Affaiblissement")
        case .poison: Phrase("Poison", "Poison")
        case .burn: Phrase("HP Burn", "Brûlure")
        case .stun: Phrase("Stun", "Étourdissement")
        case .freeze: Phrase("Freeze", "Gel")
        case .sleep: Phrase("Sleep", "Sommeil")
        case .provoke: Phrase("Provoke", "Provocation")
        case .fear: Phrase("Fear", "Peur")
        case .blockBuffs: Phrase("Block Buffs", "Blocage des bonus")
        case .silence: Phrase("Block Active Skills", "Silence")
        case .healReduction: Phrase("Heal Reduction", "Soins réduits")
        case .leech: Phrase("Leech", "Sangsue")
        case .hex: Phrase("Hex", "Maléfice")
        case .bomb: Phrase("Bomb", "Bombe")
        }
    }
}

/// One effect on a fighter, for so many of its turns.
public struct Effect: Sendable, Hashable, Codable {
    public var kind: EffectKind
    /// The size of it: 25 or 50 for an "up", percent of health for a poison, the shield's points, a bomb's damage.
    public var value: Double
    /// Turns of its bearer left.
    public var turns: Int
    /// Who put it there: a fighter's place in the battle.
    public var source: Int

    public init(_ kind: EffectKind, value: Double, turns: Int, source: Int) {
        self.kind = kind
        self.value = value
        self.turns = turns
        self.source = source
    }
}
