import Foundation

/// How a monster fights, whatever it looks like.
enum Archetype: String, Sendable, CaseIterable {
    case soldier, brute, swarm, skirmisher, bulwark, biter, archer, caster, hexer, shaman, giant

    /// Room it takes in an encounter.
    var weight: Double {
        switch self {
        case .swarm: 0.5
        case .giant: 2.1
        case .brute, .bulwark: 1.25
        default: 1
        }
    }

    var row: Row {
        switch self {
        case .archer, .caster, .hexer, .shaman: .back
        default: .front
        }
    }

    /// Health, power, armor, ward against the floor's reference, and haste.
    var build: (health: Double, power: Double, armor: Double, ward: Double, haste: Double) {
        switch self {
        case .soldier: (1, 1, 1, 0.8, 0)
        case .brute: (1.35, 1.35, 0.8, 0.6, -18)
        case .swarm: (0.45, 0.5, 0.4, 0.4, 20)
        case .skirmisher: (0.75, 0.9, 0.5, 0.7, 25)
        case .bulwark: (1.5, 0.7, 2.4, 1.6, -15)
        case .biter: (0.85, 0.75, 0.7, 0.7, 15)
        case .archer: (0.7, 1.05, 0.5, 0.6, 5)
        case .caster: (0.65, 1.0, 0.3, 1.2, 0)
        case .hexer: (0.75, 0.75, 0.4, 1.2, 0)
        case .shaman: (0.8, 0.7, 0.5, 1.1, 0)
        case .giant: (2.5, 1.7, 1.2, 0.9, -30)
        }
    }

    /// The condition an element leaves.
    private static func mark(_ element: Element, seconds: Double = 5) -> Effect {
        switch element {
        case .physical: .inflict(.bleed, seconds: seconds, 14, chance: 100)
        case .fire: .inflict(.burn, seconds: seconds, 16, chance: 100)
        case .frost: .inflict(.chill, seconds: seconds, 22, chance: 100)
        case .storm: .inflict(.shock, seconds: seconds, 14, chance: 100)
        case .venom: .inflict(.poison, seconds: seconds, 16, chance: 100)
        case .shadow: .inflict(.weak, seconds: seconds, 18, chance: 100)
        case .light: .inflict(.sunder, seconds: seconds, 22, chance: 100)
        }
    }

    func kit(_ element: Element) -> [Skill] {
        let id = "\(rawValue).\(element.rawValue)"
        func attack(_ target: Target, _ amount: Double, ranged: Bool = false, _ more: Effect...) -> Skill {
            Skill("\(id).0", Phrase("Attack", "Attaque"), element, target, ranged: ranged, [.strike(amount, hits: 1)] + more)
        }
        func skill(_ en: String, _ fr: String, _ target: Target, _ cooldown: Double, rule: UseRule = .always, ranged: Bool = false,
                   _ effects: [Effect]) -> Skill {
            Skill("\(id).1", Phrase(en, fr), element, target, cooldown: cooldown, rule: rule, ranged: ranged, effects)
        }
        switch self {
        case .soldier: return [attack(.frontFoe, 100), skill("Heavy Blow", "Coup lourd", .frontFoe, 8, [.strike(170, hits: 1)])]
        case .brute: return [attack(.frontFoe, 105), skill("Crush", "Écrasement", .frontFoe, 11, [.strike(190, hits: 1), .inflict(.stun, seconds: 1.2, 0, chance: 50)])]
        case .swarm: return [attack(.anyFoe, 100)]
        case .skirmisher: return [attack(.frontFoe, 95), skill("Pounce", "Bond", .backFoe, 7, ranged: true, [.strike(165, hits: 1)])]
        case .bulwark: return [attack(.frontFoe, 100), skill("Cover", "À couvert", .allAllies, 13, [.grant(.guarded, seconds: 5, 25)])]
        case .biter: return [attack(.frontFoe, 85), skill("Bite", "Morsure", .frontFoe, 6, [.strike(90, hits: 1), Archetype.mark(element, seconds: 7)])]
        case .archer: return [attack(.anyFoe, 100, ranged: true), skill("Snipe", "Tir précis", .weakestFoe, 9, ranged: true, [.strike(175, hits: 1)])]
        case .caster: return [attack(.anyFoe, 90, ranged: true), skill("Blast", "Déflagration", .allFoes, 10, ranged: true, [.strike(72, hits: 1), Archetype.mark(element)])]
        case .hexer: return [attack(.anyFoe, 90, ranged: true), skill("Curse", "Malédiction", .strongestFoe, 8, ranged: true,
                                                                         [.strike(80, hits: 1), .inflict(.weak, seconds: 6, 25, chance: 100), .inflict(.decay, seconds: 6, 35, chance: 100)])]
        case .shaman: return [attack(.anyFoe, 85, ranged: true), skill("Mending Chant", "Chant de guérison", .weakestAlly, 7, rule: .allyBelow(75), [.healShare(22)])]
        case .giant: return [attack(.frontFoe, 110), skill("Sweep", "Balayage", .frontRow, 9, [.strike(120, hits: 1), Archetype.mark(element, seconds: 4)])]
        }
    }
}

/// The moves bosses are made of: each has three besides its attack.
enum BossMove: Sendable {
    case slam, breath, frenzy, shield, drain, storm, curse, pounce, quake, mend, freeze, mark, roar, rain

    func skill(_ element: Element, slot: Int, boss: String) -> Skill {
        func make(_ en: String, _ fr: String, _ target: Target, _ cooldown: Double, rule: UseRule = .always, ranged: Bool = false,
                  _ effects: [Effect]) -> Skill {
            Skill("\(boss).\(slot)", Phrase(en, fr), element, target, cooldown: cooldown, rule: rule, ranged: ranged, effects)
        }
        let trace: Effect = switch element {
        case .physical: .inflict(.bleed, seconds: 6, 16, chance: 100)
        case .fire: .inflict(.burn, seconds: 6, 18, chance: 100)
        case .frost: .inflict(.chill, seconds: 6, 28, chance: 100)
        case .storm: .inflict(.shock, seconds: 6, 16, chance: 100)
        case .venom: .inflict(.poison, seconds: 6, 18, chance: 100)
        case .shadow: .inflict(.weak, seconds: 6, 20, chance: 100)
        case .light: .inflict(.sunder, seconds: 6, 25, chance: 100)
        }
        switch self {
        case .slam: return make("Slam", "Fracas", .frontFoe, 8, [.strike(200, hits: 1), .inflict(.stun, seconds: 1.5, 0, chance: 60)])
        case .breath: return make("Breath", "Souffle", .allFoes, 11, ranged: true, [.strike(95, hits: 1), trace])
        case .frenzy: return make("Frenzy", "Frénésie", .caster, 16, rule: .unlessActive(.swift), [.grant(.swift, seconds: 7, 45), .grant(.might, seconds: 7, 15)])
        case .shield: return make("Carapace", "Carapace", .caster, 18, rule: .selfBelow(80), [.barrierFromHealth(9)])
        case .drain: return make("Devour", "Dévorer", .weakestFoe, 10, ranged: true, [.strike(170, hits: 1), .drain(90)])
        case .storm: return make("Barrage", "Déluge", .someFoes(5, repeats: true), 10, ranged: true, [.strike(75, hits: 1), trace])
        case .curse: return make("Doom", "Fatalité", .allFoes, 14, ranged: true, [.inflict(.weak, seconds: 8, 22, chance: 100), .inflict(.decay, seconds: 8, 45, chance: 100)])
        case .pounce: return make("Pounce", "Bond", .backFoe, 7, ranged: true, [.strike(185, hits: 1)])
        case .quake: return make("Quake", "Séisme", .frontRow, 9, [.strike(140, hits: 1), .inflict(.sunder, seconds: 7, 30, chance: 100)])
        case .mend: return make("Regrowth", "Repousse", .caster, 20, rule: .selfBelow(60), [.healShare(7)])
        case .freeze: return make("Stasis", "Stase", .someFoes(2, repeats: false), 13, ranged: true, [.strike(80, hits: 1), .inflict(.freeze, seconds: 2.2, 0, chance: 100)])
        case .mark: return make("Sentence", "Sentence", .strongestFoe, 12, ranged: true, [.strike(120, hits: 1), .inflict(.mark, seconds: 8, 30, chance: 100), .inflict(.shock, seconds: 8, 20, chance: 100)])
        case .roar: return make("Roar", "Rugissement", .allFoes, 15, [.inflict(.chill, seconds: 6, 25, chance: 100), .grantSelf(.might, seconds: 8, 25)])
        case .rain: return make("Cataclysm", "Cataclysme", .allFoes, 22, ranged: true, [.strike(165, hits: 1), trace])
        }
    }
}
