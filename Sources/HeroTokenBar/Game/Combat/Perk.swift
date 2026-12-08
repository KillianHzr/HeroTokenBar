import Foundation

/// What a bonus against certain foes asks of them.
enum Against: Sendable, Equatable, Hashable {
    case condition(Condition)
    case family(Family)
    case bosses, elites
    /// Under 35% of their health, over 80%.
    case wounded, healthy

    var phrase: Phrase {
        switch self {
        case .condition(let c): Phrase("foes suffering from \(c.name.en)", "les ennemis qui subissent \(c.name.fr)")
        case .family(let f): Phrase(f.name.en.lowercased(), "les \(f.name.fr.lowercased())")
        case .bosses: Phrase("bosses", "les boss")
        case .elites: Phrase("elites and bosses", "les élites et les boss")
        case .wounded: Phrase("foes under 35% health", "les ennemis sous 35 % de vie")
        case .healthy: Phrase("foes over 80% health", "les ennemis au-dessus de 80 % de vie")
        }
    }
}

/// When a triggered perk may go off.
enum Moment: String, Sendable, Equatable {
    case start, kill, crit, hurt, dodge, ultimate, heal, allyFalls

    var phrase: Phrase {
        switch self {
        case .start: Phrase("At the start of battle", "Au début du combat")
        case .kill: Phrase("On a kill", "En tuant un ennemi")
        case .crit: Phrase("On a critical hit", "Sur un coup critique")
        case .hurt: Phrase("When hit", "En étant touché")
        case .dodge: Phrase("After a dodge", "Après une esquive")
        case .ultimate: Phrase("On an ultimate", "En lançant un ultime")
        case .heal: Phrase("When healing", "En soignant")
        case .allyFalls: Phrase("When an ally falls", "Quand un allié tombe")
        }
    }
}

/// What a triggered perk does.
enum Reaction: Sendable, Equatable {
    /// Percent of own health.
    case mend(Double)
    /// Percent of each ally's health.
    case mendAll(Double)
    /// Barrier, percent of own health; or on the whole company.
    case shield(Double)
    case shieldAll(Double)
    case gain(Condition, seconds: Double, Double)
    case gainAll(Condition, seconds: Double, Double)
    case inflict(Condition, seconds: Double, Double)
    case inflictAll(Condition, seconds: Double, Double)
    /// A strike at the foe concerned, percent of power; or at every foe.
    case strike(Element, Double)
    case strikeAll(Element, Double)
    /// Seconds off the ultimate.
    case quicken(Double)

    var phrase: Phrase {
        func p(_ v: Double) -> (String, String) {
            (Numbers.decimal(v, 1) + "%", Numbers.decimal(v, 1) + "\u{202F}%")
        }
        func lasting(_ c: Condition, _ s: Double, _ m: Double) -> String { "\(c.name.text) (\(c.effect(m))), \(Numbers.seconds(s))" }
        switch self {
        case .mend(let v): return Phrase("regains \(p(v).0) of health", "regagne \(p(v).1) de vie")
        case .mendAll(let v): return Phrase("the team regains \(p(v).0) of health", "l'équipe regagne \(p(v).1) de vie")
        case .shield(let v): return Phrase("gains a shield of \(p(v).0) of health", "gagne un bouclier de \(p(v).1) de sa vie")
        case .shieldAll(let v): return Phrase("the team gains shields of \(p(v).0) of health", "l'équipe gagne des boucliers de \(p(v).1) de vie")
        case .gain(let c, let s, let m): return Phrase("gains \(lasting(c, s, m))", "gagne \(lasting(c, s, m))")
        case .gainAll(let c, let s, let m): return Phrase("the team gains \(lasting(c, s, m))", "l'équipe gagne \(lasting(c, s, m))")
        case .inflict(let c, let s, let m): return Phrase("inflicts \(lasting(c, s, m))", "inflige \(lasting(c, s, m))")
        case .inflictAll(let c, let s, let m): return Phrase("inflicts on every foe \(lasting(c, s, m))", "inflige à tous les ennemis \(lasting(c, s, m))")
        case .strike(let e, let v): return Phrase("strikes back for \(p(v).0) of the attack as \(e.damage.en)", "frappe à \(p(v).1) de l'attaque en \(e.damage.fr)")
        case .strikeAll(let e, let v): return Phrase("strikes every foe for \(p(v).0) of the attack as \(e.damage.en)", "frappe tous les ennemis à \(p(v).1) de l'attaque en \(e.damage.fr)")
        case .quicken(let s): return Phrase("the ultimate is ready \(Numbers.seconds(s)) sooner", "l'ultime revient \(Numbers.seconds(s)) plus tôt")
        }
    }
}

/// The one kind of bonus of the game: talents, traits, gear, sets, relics, boons, routes and omens are all made of
/// perks, so a battle only ever reads a list of them.
enum Perk: Sendable, Equatable {
    /// More of a stat: percent for the amounts, points for the rest.
    case stat(Stat, Double)
    /// The same for the whole company.
    case aura(Stat, Double)
    /// The same for every foe.
    case foes(Stat, Double)
    /// While under 40% of own health.
    case desperate(Stat, Double)
    case versus(Against, Double)
    case skillPower(SkillSlot, Double)
    /// Percent off its cooldown.
    case skillHaste(SkillSlot, Double)
    case skillInflicts(SkillSlot, Condition, seconds: Double, Double, chance: Double)
    /// The skill reaches every foe, its strike at this percent of its strength.
    case skillSpreads(SkillSlot, Double)
    case on(Moment, chance: Double, Reaction)
    /// Basic attacks change element.
    case imbue(Element)
    /// Once per battle, a lethal hit leaves this percent of health instead.
    case secondWind(Double)
    /// Flasks heal more; more flasks between two camps.
    case flaskPower(Double)
    case flasks(Int)
    /// Health regained after each battle, percent, for the whole company.
    case recovery(Double)
    /// Traps hurt less, percent.
    case trapSense(Double)

    /// Its strength multiplied: relic ranks, boons, hero stars.
    func scaled(_ factor: Double) -> Perk {
        guard factor != 1 else { return self }
        switch self {
        case .stat(let s, let v): return .stat(s, v * factor)
        case .aura(let s, let v): return .aura(s, v * factor)
        case .foes(let s, let v): return .foes(s, v * factor)
        case .desperate(let s, let v): return .desperate(s, v * factor)
        case .versus(let a, let v): return .versus(a, v * factor)
        case .skillPower(let s, let v): return .skillPower(s, v * factor)
        case .skillHaste(let s, let v): return .skillHaste(s, min(60, v * factor))
        case .skillInflicts(let s, let c, let t, let m, let chance): return .skillInflicts(s, c, seconds: t, m, chance: min(100, chance * factor))
        case .skillSpreads(let s, let v): return .skillSpreads(s, v * factor)
        case .on(let m, let chance, let r): return .on(m, chance: chance, r.scaled(factor))
        case .imbue: return self
        case .secondWind(let v): return .secondWind(min(100, v * factor))
        case .flaskPower(let v): return .flaskPower(v * factor)
        case .flasks(let n): return .flasks(Int((Double(n) * factor).rounded(.down)))
        case .recovery(let v): return .recovery(v * factor)
        case .trapSense(let v): return .trapSense(min(90, v * factor))
        }
    }

    /// Works for the company whoever holds it, so one holder is enough.
    var isShared: Bool {
        switch self {
        case .aura, .foes, .flaskPower, .flasks, .recovery, .trapSense: true
        case .stat(let s, _): s.isShared
        default: false
        }
    }

    /// Good for the company, as opposed to the price of a route or an omen.
    var isBoon: Bool {
        switch self {
        case .stat(_, let v), .aura(_, let v), .desperate(_, let v), .versus(_, let v), .skillPower(_, let v),
             .skillHaste(_, let v), .flaskPower(let v), .recovery(let v), .trapSense(let v): v >= 0
        case .foes(_, let v): v <= 0
        case .flasks(let n): n >= 0
        default: true
        }
    }

    /// `kit`: the hero's skills, to name the one concerned.
    func text(kit: [Skill]? = nil) -> String {
        func skill(_ slot: SkillSlot) -> String {
            if let kit, kit.indices.contains(slot.rawValue) { return kit[slot.rawValue].name.text }
            switch slot {
            case .basic: return tr("Attacks", "Attaques")
            case .first: return tr("First skill", "Premier sort")
            case .second: return tr("Second skill", "Deuxième sort")
            case .ultimate: return tr("Ultimate", "Ultime")
            }
        }
        func amount(_ stat: Stat, _ value: Double) -> String { Numbers.signedPercent(value) + " " + Perk.of(stat.name) }
        switch self {
        case .stat(let s, let v): return amount(s, v)
        case .aura(let s, let v): return (s.isShared ? "" : tr("Team: ", "Équipe\u{00A0}: ")) + amount(s, v)
        case .foes(let s, let v): return tr("Enemies: ", "Ennemis\u{00A0}: ") + amount(s, v)
        case .desperate(let s, let v): return amount(s, v) + tr(" under 40% health", " sous 40\u{202F}% de vie")
        case .versus(let a, let v): return Numbers.signedPercent(v) + tr(" damage against \(a.phrase.en)", " de dégâts contre \(a.phrase.fr)")
        case .skillPower(let s, let v): return "\(skill(s))\(Lang.colon)" + Numbers.signedPercent(v) + tr(" effect", " d'effet")
        case .skillHaste(let s, let v): return "\(skill(s))\(Lang.colon)" + tr("ready \(Numbers.percent(v, digits: 1)) sooner", "disponible \(Numbers.percent(v, digits: 1)) plus tôt")
        case .skillInflicts(let s, let c, let t, let m, let chance):
            let odds = c.isHarmful ? (chance < 100 ? Numbers.percent(chance) + tr(" chance of ", " de chances d'infliger ") : tr("inflicts ", "inflige "))
                : (chance < 100 ? Numbers.percent(chance) + tr(" chance to give ", " de chances de donner ") : tr("gives ", "donne "))
            return "\(skill(s))\(Lang.colon)" + odds + "\(c.name.text) (\(c.effect(m))), \(Numbers.seconds(t))"
        case .skillSpreads(let s, let v): return "\(skill(s))\(Lang.colon)" + tr("hits every foe at \(Numbers.percent(v)) strength", "touche tous les ennemis à \(Numbers.percent(v)) de sa force")
        case .on(let m, let chance, let r):
            let odds = chance < 100 ? tr(" (\(Numbers.percent(chance)) chance)", " (\(Numbers.percent(chance)) de chances)") : ""
            return m.phrase.text + odds + Lang.colon + r.phrase.text
        case .imbue(let e): return tr("Attacks deal \(e.damage.en)", "Les attaques infligent des \(e.damage.fr)")
        case .secondWind(let v): return tr("Once per battle, survives a lethal hit with \(Numbers.percent(v)) health", "Une fois par combat, survit à un coup mortel avec \(Numbers.percent(v)) de vie")
        case .flaskPower(let v): return Numbers.signedPercent(v) + tr(" healing from potions", " de soins des potions")
        case .flasks(let n): return (n >= 0 ? "+" : "-") + count(abs(n), "potion between camps", "potions between camps", "potion entre deux camps", "potions entre deux camps")
        case .recovery(let v): return Numbers.signedPercent(v) + tr(" health regained after each battle", " de vie regagnée après chaque combat")
        case .trapSense(let v): return v >= 0 ? tr("Traps hurt \(Numbers.percent(v)) less", "Les pièges blessent \(Numbers.percent(v)) de moins")
            : tr("Traps hurt \(Numbers.percent(-v)) more", "Les pièges blessent \(Numbers.percent(-v)) de plus")
        }
    }

    /// "power", "de puissance", "d'armure": a name after an amount.
    static func of(_ name: Phrase) -> String {
        let fr = lowered(name.fr)
        return tr(lowered(name.en), de(fr))
    }

    /// "de sources", "d'autels".
    static func de(_ name: String) -> String { ("aeiouyéèêàœh".contains(name.prefix(1).lowercased()) ? "d'" : "de ") + name }

    /// The name inside a sentence: its first letter small.
    static func lowered(_ text: String) -> String { text.prefix(1).lowercased() + text.dropFirst() }
}

extension Reaction {
    func scaled(_ factor: Double) -> Reaction {
        switch self {
        case .mend(let v): .mend(v * factor)
        case .mendAll(let v): .mendAll(v * factor)
        case .shield(let v): .shield(v * factor)
        case .shieldAll(let v): .shieldAll(v * factor)
        case .gain(let c, let s, let m): .gain(c, seconds: s, m * factor)
        case .gainAll(let c, let s, let m): .gainAll(c, seconds: s, m * factor)
        case .inflict(let c, let s, let m): .inflict(c, seconds: s, m * factor)
        case .inflictAll(let c, let s, let m): .inflictAll(c, seconds: s, m * factor)
        case .strike(let e, let v): .strike(e, v * factor)
        case .strikeAll(let e, let v): .strikeAll(e, v * factor)
        case .quicken(let s): .quicken(s * factor)
        }
    }
}
