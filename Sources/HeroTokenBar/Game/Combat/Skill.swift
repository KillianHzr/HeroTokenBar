import Foundation

/// Where a fighter stands. The back row is out of reach of blades while someone stands in front.
enum Row: String, Codable, Sendable { case front, back }

/// Who a skill is for.
enum Target: Sendable, Equatable {
    /// One foe: the first a blade can reach, the most hurt, the healthiest, one behind, or any.
    case frontFoe, weakestFoe, strongestFoe, backFoe, anyFoe
    /// Several foes drawn at random, the same one possibly twice when `repeats`.
    case someFoes(Int, repeats: Bool)
    case frontRow, allFoes
    case caster, weakestAlly, strongestAlly, allAllies, fallenAlly

    var isHostile: Bool {
        switch self {
        case .frontFoe, .weakestFoe, .strongestFoe, .backFoe, .anyFoe, .someFoes, .frontRow, .allFoes: true
        case .caster, .weakestAlly, .strongestAlly, .allAllies, .fallenAlly: false
        }
    }

    var phrase: Phrase {
        switch self {
        case .frontFoe: Phrase("the foe in front", "l'ennemi de tête")
        case .weakestFoe: Phrase("the most wounded foe", "l'ennemi le plus blessé")
        case .strongestFoe: Phrase("the healthiest foe", "l'ennemi le plus vaillant")
        case .backFoe: Phrase("a foe in the back row", "un ennemi du rang arrière")
        case .anyFoe: Phrase("a random foe", "un ennemi au hasard")
        case .someFoes(let n, let repeats):
            repeats ? Phrase("random foes, \(n) times", "des ennemis au hasard, \(n) fois") : Phrase("\(n) random foes", "\(n) ennemis au hasard")
        case .frontRow: Phrase("the front row", "le premier rang")
        case .allFoes: Phrase("every foe", "tous les ennemis")
        case .caster: Phrase("self", "soi-même")
        case .weakestAlly: Phrase("the most wounded ally", "l'allié le plus blessé")
        case .strongestAlly: Phrase("the strongest ally", "l'allié le plus puissant")
        case .allAllies: Phrase("the whole team", "toute l'équipe")
        case .fallenAlly: Phrase("a fallen ally", "un allié tombé")
        }
    }
}

/// One thing a skill does. Amounts are percent of the caster's power unless told otherwise.
enum Effect: Sendable, Equatable {
    case strike(Double, hits: Int)
    /// More damage, in percent, against a target under this condition.
    case exploit(Condition, Double)
    /// More damage, in percent, against a target under this share of its health.
    case execute(below: Double, Double)
    /// The share of the target's armor and ward the strike ignores, in percent.
    case pierce(Double)
    /// Points of critical chance for this strike.
    case precise(Double)
    /// The share of the damage dealt that heals the caster, in percent.
    case drain(Double)
    /// The share of the damage dealt that heals the whole company, in percent.
    case drainForAll(Double)
    case inflict(Condition, seconds: Double, Double, chance: Double)
    case grant(Condition, seconds: Double, Double)
    case grantSelf(Condition, seconds: Double, Double)
    case heal(Double)
    /// Percent of the target's maximum health.
    case healShare(Double)
    case barrier(Double)
    /// Percent of the caster's maximum health, as a barrier on the targets.
    case barrierFromHealth(Double)
    /// Back on their feet with this percent of their health.
    case revive(Double)
    /// Percent of the caster's own health paid.
    case cost(Double)
    case cleanse
    /// Seconds taken off the allies' ultimates.
    case hasten(Double)
}

/// When a fighter bothers with a skill.
enum UseRule: Sendable, Equatable {
    case always
    case allyBelow(Double)
    case partyBelow(Double)
    case selfBelow(Double)
    case foesAtLeast(Int)
    case allyFallen
    case unlessActive(Condition)
}

enum SkillSlot: Int, Codable, CaseIterable, Sendable {
    case basic, first, second, ultimate

    var name: Phrase {
        switch self {
        case .basic: Phrase("Basic attack", "Attaque de base")
        case .first, .second: Phrase("Skill", "Sort")
        case .ultimate: Phrase("Ultimate", "Ultime")
        }
    }
}

struct Skill: Sendable, Equatable, Identifiable {
    let id: String
    let name: Phrase
    let element: Element
    let target: Target
    /// Seconds before it can be used again; none for a basic attack.
    let cooldown: Double
    let rule: UseRule
    let effects: [Effect]
    /// Thrown or cast from afar: reaches past the front row, and flies on screen.
    let isRanged: Bool

    init(_ id: String, _ name: Phrase, _ element: Element, _ target: Target, cooldown: Double = 0,
         rule: UseRule = .always, ranged: Bool = false, _ effects: [Effect]) {
        self.id = id
        self.name = name
        self.element = element
        self.target = target
        self.cooldown = cooldown
        self.rule = rule
        self.effects = effects
        self.isRanged = ranged
    }

    /// Its picture (`Art`).
    var icon: String { "skill/\(id)" }

    var strikes: Bool { effects.contains { if case .strike = $0 { return true }; return false } }

    /// What it does, in full sentences.
    var summary: String {
        var parts: [String] = []
        let who = target.phrase
        for effect in effects {
            switch effect {
            case .strike(let amount, let hits):
                let value = Numbers.percent(amount)
                let times = hits > 1 ? tr(", \(hits) times", ", \(hits) fois") : ""
                parts.append(tr("Hits \(who.en) for \(value) of their attack as \(element.damage.en)\(times).",
                                "Frappe \(who.fr) à \(value) de son attaque en \(element.damage.fr)\(times)."))
            case .exploit(let condition, let more):
                parts.append(tr("\(Numbers.signedPercent(more)) damage if the target suffers from \(condition.name.en).",
                                "\(Numbers.signedPercent(more)) de dégâts si la cible subit \(condition.name.fr)."))
            case .execute(let below, let more):
                parts.append(tr("\(Numbers.signedPercent(more)) damage under \(Numbers.percent(below)) health.",
                                "\(Numbers.signedPercent(more)) de dégâts sous \(Numbers.percent(below)) de vie."))
            case .pierce(let share):
                parts.append(tr("Ignores \(Numbers.percent(share)) of armor and magic resistance.", "Ignore \(Numbers.percent(share)) de l'armure et de la résistance magique."))
            case .precise(let points):
                parts.append(tr("\(Numbers.signedPercent(points)) critical chance.", "\(Numbers.signedPercent(points)) de chances de critique."))
            case .drain(let share):
                parts.append(tr("Heals the caster for \(Numbers.percent(share)) of the damage.", "Soigne le lanceur de \(Numbers.percent(share)) des dégâts."))
            case .drainForAll(let share):
                parts.append(tr("Heals the team for \(Numbers.percent(share)) of the damage.", "Soigne l'équipe de \(Numbers.percent(share)) des dégâts."))
            case .inflict(let condition, let seconds, let magnitude, let chance):
                let odds = chance < 100 ? tr("\(Numbers.percent(chance)) chance of ", "\(Numbers.percent(chance)) de chances d'infliger ") : tr("Inflicts ", "Inflige ")
                parts.append(odds + "\(condition.name.text) (\(condition.effect(magnitude))), \(Numbers.seconds(seconds)).")
            case .grant(let condition, let seconds, let magnitude):
                parts.append(tr("Gives \(who.en) \(condition.name.en)", "Donne à \(who.fr) \(condition.name.fr)") + " (\(condition.effect(magnitude))), \(Numbers.seconds(seconds)).")
            case .grantSelf(let condition, let seconds, let magnitude):
                parts.append(tr("Gains ", "Gagne ") + "\(condition.name.text) (\(condition.effect(magnitude))), \(Numbers.seconds(seconds)).")
            case .heal(let amount):
                parts.append(tr("Heals \(who.en) for \(Numbers.percent(amount)) of the attack.", "Soigne \(who.fr) de \(Numbers.percent(amount)) de l'attaque."))
            case .healShare(let share):
                parts.append(tr("Restores \(Numbers.percent(share)) of their health to \(who.en).", "Rend \(Numbers.percent(share)) de sa vie à \(who.fr)."))
            case .barrier(let amount):
                parts.append(tr("Shields \(who.en) for \(Numbers.percent(amount)) of the attack.", "Protège \(who.fr) d'un bouclier de \(Numbers.percent(amount)) de l'attaque."))
            case .barrierFromHealth(let share):
                parts.append(tr("Shields \(who.en) for \(Numbers.percent(share)) of the caster's health.", "Protège \(who.fr) d'un bouclier de \(Numbers.percent(share)) de la vie du lanceur."))
            case .revive(let share):
                parts.append(tr("Raises \(who.en) with \(Numbers.percent(share)) health.", "Relève \(who.fr) avec \(Numbers.percent(share)) de vie."))
            case .cost(let share):
                parts.append(tr("Costs \(Numbers.percent(share)) of health.", "Coûte \(Numbers.percent(share)) de vie."))
            case .cleanse:
                parts.append(tr("Removes what harms them.", "Retire leurs états néfastes."))
            case .hasten(let seconds):
                parts.append(tr("Ultimates are ready \(Numbers.seconds(seconds)) sooner.", "Les ultimes reviennent \(Numbers.seconds(seconds)) plus tôt."))
            }
        }
        return parts.joined(separator: " ")
    }
}
