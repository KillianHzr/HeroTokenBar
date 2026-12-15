import Foundation

/// Every hero's skills, made from its role, rarity and faction, the same on every Mac (the seed is its id).
/// A hand-made kit in the roster's data wins over this.
public enum Kit {
    /// What the faction's skills are named after.
    public struct Theme: Sendable {
        public var words: [Phrase]
        public init(_ words: [Phrase]) { self.words = words }
    }

    public static func make(id: String, role: Role, rarity: Rarity, theme: Theme) -> (skills: [SkillData], lead: Lead?) {
        var dice = Dice(Dice.hash("kit:" + id))
        var skills = [basic(id, role, rarity, theme, &dice)]
        let actives = rarity >= .epic ? 2 : rarity >= .uncommon ? 1 : 1
        for n in 0..<actives { skills.append(active(id, n, role, rarity, theme, &dice)) }
        if rarity >= .legendary || (rarity == .epic && dice.chance(0.4)) { skills.append(passive(id, role, rarity, theme, &dice)) }
        return (skills, lead(role, rarity, &dice))
    }

    // MARK: Names

    static let blows: [Phrase] = [Phrase("Blade", "Lame"), Phrase("Strike", "Frappe"), Phrase("Fang", "Croc"), Phrase("Spear", "Lance"), Phrase("Edge", "Tranchant"),
                                  Phrase("Claw", "Griffe"), Phrase("Hammer", "Marteau"), Phrase("Lash", "Fouet"), Phrase("Bolt", "Trait"), Phrase("Fist", "Poing")]
    static let flurries: [Phrase] = [Phrase("Flurry", "Rafale"), Phrase("Barrage", "Salve"), Phrase("Onslaught", "Assaut"), Phrase("Frenzy", "Frénésie")]
    static let waves: [Phrase] = [Phrase("Wave", "Vague"), Phrase("Burst", "Éclat"), Phrase("Quake", "Séisme"), Phrase("Nova", "Nova"), Phrase("Surge", "Déferlante"), Phrase("Cyclone", "Cyclone")]
    static let mends: [Phrase] = [Phrase("Blessing", "Bénédiction"), Phrase("Mending", "Guérison"), Phrase("Grace", "Grâce"), Phrase("Balm", "Baume"), Phrase("Hymn", "Hymne")]
    static let rallies: [Phrase] = [Phrase("Rally", "Ralliement"), Phrase("Oath", "Serment"), Phrase("Standard", "Étendard"), Phrase("Chant", "Chant"), Phrase("Call", "Appel")]
    static let curses: [Phrase] = [Phrase("Curse", "Malédiction"), Phrase("Hex", "Sortilège"), Phrase("Mark", "Marque"), Phrase("Snare", "Piège"), Phrase("Chill", "Frisson")]
    static let hearts: [Phrase] = [Phrase("Instinct", "Instinct"), Phrase("Resolve", "Volonté"), Phrase("Pride", "Fierté"), Phrase("Memory", "Mémoire"), Phrase("Heart", "Cœur")]
    static let returns: [Phrase] = [Phrase("Rebirth", "Renaissance"), Phrase("Return", "Retour"), Phrase("Second Dawn", "Seconde aube")]

    static func name(_ nouns: [Phrase], _ theme: Theme, _ dice: inout Dice) -> Phrase {
        let noun = dice.pick(nouns), word = dice.pick(theme.words)
        return Phrase("\(noun.en) \(word.en)", "\(noun.fr) \(word.fr)")
    }

    // MARK: Skills

    /// What a role's blows are measured on, and how big they are.
    static func scaling(_ role: Role) -> (Scaling, Double) {
        switch role {
        case .attack, .support: (.attack, 1)
        case .defense: (.defense, 0.9)
        case .health: (.health, 0.085)
        }
    }

    static func basic(_ id: String, _ role: Role, _ rarity: Rarity, _ theme: Theme, _ dice: inout Dice) -> SkillData {
        let (scale, unit) = scaling(role)
        let hits = dice.chance(0.3) ? 2 : 1
        var actions: [Action] = [.hit(.aimed, scale, multiplier: (dice.range(3.2, 3.8) * unit / Double(hits) * 100).rounded() / 100, hits: hits)]
        if rarity >= .rare {
            let rider: Action = switch role {
            case .attack: dice.pick([.apply(.defenseDown, .aimed, value: 30, turns: 2, chance: 0.25), .apply(.poison, .aimed, value: 2.5, turns: 2, chance: 0.3), .apply(.weaken, .aimed, value: 15, turns: 2, chance: 0.25)])
            case .defense: dice.pick([.apply(.attackDown, .aimed, value: 25, turns: 2, chance: 0.3), .apply(.provoke, .aimed, value: 0, turns: 1, chance: 0.2)])
            case .health: dice.pick([.heal(.me, share: 0.05), .apply(.leech, .aimed, value: 0, turns: 2, chance: 0.3)])
            case .support: dice.pick([.apply(.speedDown, .aimed, value: 15, turns: 2, chance: 0.3), .meter(.aimed, delta: -10, chance: 0.3)])
            }
            actions.append(rider)
        }
        return SkillData(id: "\(id).1", name: name(hits > 1 ? flurries : blows, theme, &dice), kind: .basic, actions: actions,
                         upgrades: [.damage(0.05), .damage(0.05), .chance(0.05), .damage(0.1)].prefix(rarity.rawValue + 1).map { $0 })
    }

    static func active(_ id: String, _ n: Int, _ role: Role, _ rarity: Rarity, _ theme: Theme, _ dice: inout Dice) -> SkillData {
        let (scale, unit) = scaling(role)
        let strength = 1 + Double(rarity.rawValue) * 0.06 + Double(n) * 0.12
        let cooldown = 3 + n + (dice.chance(0.3) ? 1 : 0)
        var actions: [Action] = []
        var aim = Aim.enemy, nouns = blows
        switch (role, dice.roll(4)) {
        case (.attack, 0):
            actions = [.hit(.aimed, scale, multiplier: 5.2 * unit * strength, hits: 1), .apply(.defenseDown, .aimed, value: 60, turns: 2, chance: 0.75)]
        case (.attack, 1):
            aim = .enemies; nouns = waves
            actions = [.hit(.aimed, scale, multiplier: 3.4 * unit * strength, hits: 1), .apply(.weaken, .aimed, value: 25, turns: 2, chance: 0.5)]
        case (.attack, 2):
            nouns = flurries
            actions = [.hit(.aimed, scale, multiplier: 1.9 * unit * strength, hits: 3), .apply(.poison, .aimed, value: 5, turns: 2, chance: 0.4)]
        case (.attack, _):
            actions = [.hit(.aimed, scale, multiplier: 5.8 * unit * strength, hits: 1), .apply(.stun, .aimed, value: 0, turns: 1, chance: 0.35)]
        case (.defense, 0):
            aim = .enemies; nouns = waves
            actions = [.hit(.aimed, scale, multiplier: 2.8 * unit * strength, hits: 1), .apply(.attackDown, .aimed, value: 50, turns: 2, chance: 0.75)]
        case (.defense, 1):
            aim = .enemies; nouns = curses
            actions = [.hit(.aimed, scale, multiplier: 2.4 * unit * strength, hits: 1), .apply(.provoke, .aimed, value: 0, turns: 1, chance: 0.6)]
        case (.defense, 2):
            aim = .allies; nouns = rallies
            actions = [.apply(.defenseUp, .allies, value: 60, turns: 2, chance: 1), .apply(.shield, .allies, value: 12, turns: 2, chance: 1)]
        case (.defense, _):
            actions = [.hit(.aimed, scale, multiplier: 4.2 * unit * strength, hits: 1), .apply(.speedDown, .aimed, value: 30, turns: 2, chance: 0.75), .meter(.aimed, delta: -25, chance: 0.75)]
        case (.health, 0):
            aim = .allies; nouns = mends
            actions = [.heal(.allies, share: 0.18 * strength)]
        case (.health, 1):
            aim = .allies; nouns = mends
            actions = [.apply(.regeneration, .allies, value: 15, turns: 2, chance: 1), .cleanse(.allies, count: 1)]
        case (.health, 2):
            actions = [.hit(.aimed, scale, multiplier: 4.4 * unit * strength, hits: 1), .apply(.healReduction, .aimed, value: 50, turns: 2, chance: 0.75), .heal(.me, share: 0.1)]
        case (.health, _):
            aim = .allies; nouns = rallies
            actions = [.apply(.protection, .allies, value: 25, turns: 2, chance: 1), .heal(.weakestAlly, share: 0.25 * strength)]
        case (.support, 0):
            aim = .allies; nouns = rallies
            actions = [.apply(.attackUp, .allies, value: 50, turns: 2, chance: 1), .meter(.allies, delta: 15, chance: 1)]
        case (.support, 1):
            aim = .allies; nouns = rallies
            actions = [.apply(.speedUp, .allies, value: 30, turns: 2, chance: 1), .cleanse(.allies, count: 1)]
        case (.support, 2):
            aim = .enemies; nouns = curses
            actions = [.hit(.aimed, scale, multiplier: 2.6 * unit * strength, hits: 1), .apply(.speedDown, .aimed, value: 30, turns: 2, chance: 0.7), .meter(.aimed, delta: -15, chance: 0.6)]
        case (.support, _):
            aim = .allies; nouns = rallies
            actions = [.apply(.critRateUp, .allies, value: 30, turns: 2, chance: 1), .apply(.defenseUp, .allies, value: 30, turns: 2, chance: 1)]
        }
        // The second skill of an epic or better adds something rarer.
        if n == 1 && rarity >= .legendary {
            switch role {
            case .attack: actions.append(.extraTurn(chance: 0.3))
            case .defense: actions.append(.apply(.counterattack, .me, value: 0, turns: 2, chance: 1))
            case .health: if aim == .allies { actions.append(.revive(.fallenAllies, share: 0.3, chance: 1)); nouns = returns }
            case .support: actions.append(.apply(.blockDamage, .allies, value: 0, turns: 1, chance: 1))
            }
        }
        return SkillData(id: "\(id).\(n + 2)", name: name(nouns, theme, &dice), kind: .active, cooldown: cooldown, aim: aim, actions: actions,
                         upgrades: [.damage(0.1), .chance(0.1), .cooldown, .damage(0.1)].prefix(max(1, rarity.rawValue)).map { $0 })
    }

    static func passive(_ id: String, _ role: Role, _ rarity: Rarity, _ theme: Theme, _ dice: inout Dice) -> SkillData {
        let (trigger, actions, odds): (Trigger, [Action], Double) = switch (role, dice.roll(3)) {
        case (.attack, 0): (.critical, [.meter(.me, delta: 15, chance: 1)], 1)
        case (.attack, 1): (.enemyFalls, [.meter(.me, delta: 30, chance: 1)], 1)
        case (.attack, _): (.battleStart, [.apply(.attackUp, .me, value: 50, turns: 2, chance: 1)], 1)
        case (.defense, 0): (.struck, [.apply(.counterattack, .me, value: 0, turns: 1, chance: 1)], 0.3)
        case (.defense, 1): (.battleStart, [.apply(.shield, .allies, value: 15, turns: 2, chance: 1)], 1)
        case (.defense, _): (.turnStart, [.cleanse(.me, count: 1)], 1)
        case (.health, 0): (.turnStart, [.heal(.me, share: 0.06)], 1)
        case (.health, 1): (.allyFalls, [.heal(.allies, share: 0.12)], 1)
        case (.health, _): (.falls, [.revive(.me, share: 0.4, chance: 1)], rarity == .mythic ? 0.6 : 0.4)
        case (.support, 0): (.battleStart, [.meter(.allies, delta: 20, chance: 1)], 1)
        case (.support, 1): (.allyFalls, [.meter(.allies, delta: 15, chance: 1)], 1)
        case (.support, _): (.turnStart, [.apply(.speedUp, .me, value: 30, turns: 1, chance: 1)], 0.5)
        }
        return SkillData(id: "\(id).p", name: name(hearts, theme, &dice), kind: .passive, actions: actions, trigger: trigger, odds: odds)
    }

    static func lead(_ role: Role, _ rarity: Rarity, _ dice: inout Dice) -> Lead? {
        guard rarity >= .rare else { return nil }
        let stat: Stat = switch role {
        case .attack: dice.pick([.attack, .critRate, .critDamage])
        case .defense: dice.pick([.defense, .resistance])
        case .health: .health
        case .support: dice.pick([.speed, .accuracy, .resistance])
        }
        let value: Double = switch stat {
        case .speed: [0, 0, 12, 15, 19, 24][rarity.rawValue]
        case .accuracy, .resistance: [0, 0, 40, 50, 70, 90][rarity.rawValue]
        case .critRate, .critDamage: [0, 0, 10, 15, 20, 25][rarity.rawValue]
        default: [0, 0, 15, 20, 24, 33][rarity.rawValue]
        }
        let place: Lead.Place = rarity >= .legendary ? .everywhere : dice.pick([.campaign, .dungeons, .arena, .colossus, .tower, .trials])
        return Lead(stat: stat, value: value, place: place)
    }
}
