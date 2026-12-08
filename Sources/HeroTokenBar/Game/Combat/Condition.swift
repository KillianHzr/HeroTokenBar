import Foundation

/// What can last on a fighter for a while.
enum Condition: String, Codable, CaseIterable, Sendable {
    // Harmful.
    case burn, poison, bleed, chill, freeze, stun, shock, weak, sunder, mark, decay, taunt
    // Helpful.
    case regen, might, swift, guarded, veil

    var isHarmful: Bool {
        switch self {
        case .burn, .poison, .bleed, .chill, .freeze, .stun, .shock, .weak, .sunder, .mark, .decay, .taunt: true
        case .regen, .might, .swift, .guarded, .veil: false
        }
    }

    /// Hurts every second, by the caster's power; applied again, it piles up.
    var isDamaging: Bool { self == .burn || self == .poison || self == .bleed }

    /// The fighter cannot act.
    var isDisabling: Bool { self == .freeze || self == .stun }

    /// The element its damage is made of.
    var element: Element {
        switch self {
        case .burn: .fire
        case .poison: .venom
        case .chill, .freeze: .frost
        case .shock: .storm
        default: .physical
        }
    }

    var name: Phrase {
        switch self {
        case .burn: Phrase("Burn", "Brûlure")
        case .poison: Phrase("Poison", "Poison")
        case .bleed: Phrase("Bleed", "Saignement")
        case .chill: Phrase("Chill", "Froid")
        case .freeze: Phrase("Freeze", "Gel")
        case .stun: Phrase("Stun", "Étourdissement")
        case .shock: Phrase("Shock", "Électrisation")
        case .weak: Phrase("Weakness", "Faiblesse")
        case .sunder: Phrase("Sunder", "Fracture")
        case .mark: Phrase("Mark", "Marque")
        case .decay: Phrase("Decay", "Flétrissure")
        case .taunt: Phrase("Taunt", "Provocation")
        case .regen: Phrase("Renewal", "Récupération")
        case .might: Phrase("Might", "Force")
        case .swift: Phrase("Swiftness", "Rapidité")
        case .guarded: Phrase("Guard", "Garde")
        case .veil: Phrase("Veil", "Voile")
        }
    }

    /// What it does, `magnitude` being its strength.
    func effect(_ magnitude: Double) -> String {
        let value = Numbers.percent(magnitude, digits: 0)
        switch self {
        case .burn, .poison, .bleed:
            return tr("\(value) of the attack as \(element.damage.en) every second", "\(value) de l'attaque en \(element.damage.fr) par seconde")
        case .chill: return tr("acts \(value) slower", "agit \(value) plus lentement")
        case .freeze, .stun: return tr("cannot act", "ne peut pas agir")
        case .shock: return tr("takes \(value) more damage", "subit \(value) de dégâts en plus")
        case .weak: return tr("deals \(value) less damage", "inflige \(value) de dégâts en moins")
        case .sunder: return tr("loses \(value) of armor and magic resistance", "perd \(value) d'armure et de résistance magique")
        case .mark: return tr("\(value) more likely to take critical hits", "\(value) de chances en plus de subir un critique")
        case .decay: return tr("healing received cut by \(value)", "soins reçus réduits de \(value)")
        case .taunt: return tr("must attack the taunter", "doit attaquer le provocateur")
        case .regen: return tr("regains \(value) of the caster's attack every second", "regagne \(value) de l'attaque du lanceur par seconde")
        case .might: return tr("deals \(value) more damage", "inflige \(value) de dégâts en plus")
        case .swift: return tr("acts \(value) faster", "agit \(value) plus vite")
        case .guarded: return tr("takes \(value) less damage", "subit \(value) de dégâts en moins")
        case .veil: return tr("\(value) more evasion", "\(value) d'esquive en plus")
        }
    }
}

/// The kinds of creatures the Delve holds. Each shrugs off some elements and fears others.
enum Family: String, Codable, CaseIterable, Sendable {
    case vermin, beast, plant, folk, aquatic, undead, spirit, elemental, construct, demon, dragon, horror

    var name: Phrase {
        switch self {
        case .vermin: Phrase("Vermin", "Vermine")
        case .beast: Phrase("Beasts", "Bêtes")
        case .plant: Phrase("Plants", "Plantes")
        case .folk: Phrase("Deepfolk", "Peuples d'en bas")
        case .aquatic: Phrase("Drowned", "Créatures noyées")
        case .undead: Phrase("Undead", "Morts-vivants")
        case .spirit: Phrase("Spirits", "Esprits")
        case .elemental: Phrase("Elementals", "Élémentaires")
        case .construct: Phrase("Constructs", "Machines")
        case .demon: Phrase("Demons", "Démons")
        case .dragon: Phrase("Dragons", "Dragons")
        case .horror: Phrase("Horrors", "Horreurs")
        }
    }

    /// Percent more (or less, negative) damage taken by element.
    var affinities: [Element: Double] {
        switch self {
        case .vermin: [.fire: 30, .venom: -25]
        case .beast: [.venom: 20, .fire: 15, .storm: -10]
        case .plant: [.fire: 50, .frost: 15, .venom: -50, .storm: -15]
        case .folk: [.shadow: 15, .venom: 15]
        case .aquatic: [.storm: 50, .frost: 10, .fire: -30]
        case .undead: [.light: 50, .fire: 20, .venom: -60, .shadow: -35, .frost: -15]
        case .spirit: [.light: 40, .shadow: 10, .physical: -35, .venom: -50]
        case .elemental: [.physical: -20, .venom: -50]
        case .construct: [.storm: 40, .physical: -15, .venom: -70, .shadow: -20]
        case .demon: [.light: 45, .frost: 20, .fire: -45, .shadow: -20]
        case .dragon: [.frost: 20, .venom: 10, .fire: -25, .physical: -10]
        case .horror: [.light: 25, .fire: 15, .shadow: -40, .frost: -10]
        }
    }
}
