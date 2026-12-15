import HeroRules
import SwiftUI

/// What the hero pages say in words: a skill's actions as sentences, a leader's gift, a skill book's effect.
enum HeroWords {
    /// "18%" from 0.18.
    static func share(_ fraction: Double) -> String { Numbers.percent(fraction * 100, digits: 1) }

    /// "60%" from 60.
    static func points(_ percent: Double) -> String { Numbers.percent(percent, digits: 1) }

    /// "3.5 × ATK".
    static func times(_ multiplier: Double, _ stat: Stat) -> String { "\(Numbers.decimal(multiplier, 2))\u{00A0}×\u{00A0}\(stat.name.text)" }

    // MARK: Skills

    static func trigger(_ trigger: Trigger) -> String {
        switch trigger {
        case .battleStart: tr("At the start of a battle", "Au début du combat")
        case .turnStart: tr("At the start of each of its turns", "Au début de chacun de ses tours")
        case .struck: tr("When struck", "Quand il est frappé")
        case .allyFalls: tr("When an ally falls", "Quand un allié tombe")
        case .falls: tr("When it falls", "Quand il tombe")
        case .enemyFalls: tr("When an enemy falls", "Quand un ennemi tombe")
        case .critical: tr("After a critical hit", "Après un coup critique")
        }
    }

    /// When a passive acts, and how often: "When struck, 30% chance:".
    static func when(_ skill: SkillData) -> String? {
        guard skill.kind == .passive, let moment = skill.trigger else { return nil }
        let odds = skill.odds < 1 ? tr(", \(share(skill.odds)) chance", ", \(share(skill.odds)) de chances") : ""
        return trigger(moment) + odds + tr(":", "\u{00A0}:")
    }

    /// The first line of a skill: a passive's moment, then what it does, lowercase after the colon.
    static func opening(_ skill: SkillData) -> String {
        let first = sentences(skill).first ?? ""
        guard let moment = when(skill) else { return first }
        return moment + " " + afterColon(first)
    }

    /// A sentence that follows a colon: its first letter in lowercase, unless the word is all capitals ("ATK", "PV").
    static func afterColon(_ sentence: String) -> String {
        guard let head = sentence.first, sentence.count > 1 else { return sentence }
        let second = sentence[sentence.index(after: sentence.startIndex)]
        guard head.isUppercase, second.isLowercase else { return sentence }
        return head.lowercased() + sentence.dropFirst()
    }

    /// What a skill book gives this skill next.
    static func upgrade(_ upgrade: Upgrade) -> String {
        switch upgrade {
        case .damage(let v): tr("Damage +\(share(v))", "Dégâts +\(share(v))")
        case .chance(let v): tr("Chances +\(share(v))", "Chances +\(share(v))")
        case .heal(let v): tr("Healing +\(share(v))", "Soins +\(share(v))")
        case .cooldown: tr("Cooldown -1 turn", "Recharge -1 tour")
        }
    }

    /// Everything the skill does, one sentence per action, in the language in use.
    static func sentences(_ skill: SkillData) -> [String] {
        skill.actions.map { sentence($0, aim: skill.aim) }
    }

    /// Who an action reaches, in every form the sentences need.
    private struct Who {
        let en: String
        let fr: String
        /// "d'un ennemi", "de tous les alliés".
        let frOf: String
        var isSelf = false

        var text: String { tr(en, fr) }
    }

    private static func who(_ reach: Reach, aim: Aim) -> Who {
        switch reach {
        case .aimed:
            switch aim {
            case .enemy: Who(en: "one enemy", fr: "un ennemi", frOf: "d'un ennemi")
            case .enemies: Who(en: "all enemies", fr: "tous les ennemis", frOf: "de tous les ennemis")
            case .ally: Who(en: "one ally", fr: "un allié", frOf: "d'un allié")
            case .allies: Who(en: "all allies", fr: "tous les alliés", frOf: "de tous les alliés")
            case .me: Who(en: "itself", fr: "lui-même", frOf: "de lui-même", isSelf: true)
            }
        case .allies: Who(en: "all allies", fr: "tous les alliés", frOf: "de tous les alliés")
        case .enemies: Who(en: "all enemies", fr: "tous les ennemis", frOf: "de tous les ennemis")
        case .me: Who(en: "itself", fr: "lui-même", frOf: "de lui-même", isSelf: true)
        case .randomEnemy: Who(en: "a random enemy", fr: "un ennemi au hasard", frOf: "d'un ennemi au hasard")
        case .weakestAlly: Who(en: "the weakest ally", fr: "l'allié le plus faible", frOf: "de l'allié le plus faible")
        case .fallenAllies: Who(en: "fallen allies", fr: "les alliés tombés", frOf: "des alliés tombés")
        }
    }

    /// "75% chance to " or "", in front of a verb.
    private static func chance(_ c: Double) -> (en: String, fr: String)? {
        c >= 0.999 ? nil : ("\(share(c)) chance to ", "\(share(c)) de chances de ")
    }

    private static func turns(_ n: Int) -> String { count(n, "turn", "turns", "tour", "tours") }

    /// What an effect's number means, after its name.
    private static func detail(_ kind: EffectKind, _ value: Double) -> String {
        if kind.stat != nil { return value > 0 ? " " + points(value) : "" }
        switch kind {
        case .weaken: return tr(" (+\(points(value)) damage taken)", " (+\(points(value)) de dégâts subis)")
        case .strengthen: return tr(" (-\(points(value)) damage taken)", " (-\(points(value)) de dégâts subis)")
        case .poison, .burn, .regeneration: return tr(" (\(points(value)) of max HP each turn)", " (\(points(value)) des PV max à chaque tour)")
        case .shield: return tr(" (\(points(value)) of the caster's max HP)", " (\(points(value)) des PV max du lanceur)")
        case .protection: return tr(" (the caster takes \(points(value)) of the blows)", " (le lanceur encaisse \(points(value)) des coups)")
        case .reflect: return tr(" (\(points(value)) of the damage sent back)", " (\(points(value)) des dégâts renvoyés)")
        case .healReduction: return " " + points(value)
        case .bomb: return " (\(times(value, .attack)))"
        default: return ""
        }
    }

    private static func sentence(_ action: Action, aim: Aim) -> String {
        switch action {
        case .hit(let reach, let scaling, let m, let hits):
            let w = who(reach, aim: aim)
            let amount: String = switch scaling {
            case .attack: times(m, .attack)
            case .defense: times(m, .defense)
            case .health: times(m, .health)
            case .targetHealth: tr("\(share(m)) of the target's max HP", "\(share(m)) des PV max de la cible")
            }
            return hits > 1 ? tr("Hits \(w.en) \(hits) times, \(amount) each.", "Frappe \(w.fr) \(hits) fois, \(amount) par coup.")
                : tr("Hits \(w.en) for \(amount).", "Frappe \(w.fr) pour \(amount).")
        case .heal(let reach, let s):
            let w = who(reach, aim: aim)
            return w.isSelf ? tr("Heals itself by \(share(s)) of its max HP.", "Se soigne de \(share(s)) de ses PV max.")
                : tr("Heals \(w.en) by \(share(s)) of its own max HP.", "Soigne \(w.fr) de \(share(s)) de ses propres PV max.")
        case .apply(let kind, let reach, let value, let n, let c):
            let w = who(reach, aim: aim), name = kind.name.text + detail(kind, value)
            if let c = chance(c) { return tr("\(c.en)place \(name) on \(w.en) for \(turns(n)).", "\(c.fr)poser \(name) sur \(w.fr) pendant \(turns(n)).") }
            return tr("Places \(name) on \(w.en) for \(turns(n)).", "Pose \(name) sur \(w.fr) pendant \(turns(n)).")
        case .strip(let reach, let n, let c):
            let w = who(reach, aim: aim), buffs = tr(n == 1 ? "1 buff" : "\(n) buffs", "\(n) bonus")
            if let c = chance(c) { return tr("\(c.en)remove \(buffs) from \(w.en).", "\(c.fr)retirer \(buffs) \(w.frOf).") }
            return tr("Removes \(buffs) from \(w.en).", "Retire \(buffs) \(w.frOf).")
        case .cleanse(let reach, let n):
            let w = who(reach, aim: aim), debuffs = tr(n == 1 ? "1 debuff" : "\(n) debuffs", "\(n) malus")
            return w.isSelf ? tr("Removes \(debuffs) from itself.", "Se défait de \(debuffs).") : tr("Removes \(debuffs) from \(w.en).", "Retire \(debuffs) \(w.frOf).")
        case .meter(let reach, let delta, let c):
            let w = who(reach, aim: aim), size = points(abs(delta)), fills = delta >= 0
            let en = w.isSelf ? "its own turn meter by \(size)" : "the turn meter of \(w.en) by \(size)"
            let fr = w.isSelf ? "sa jauge de tour de \(size)" : "la jauge de tour \(w.frOf) de \(size)"
            if let c = chance(c) { return tr("\(c.en)\(fills ? "fill" : "drain") \(en).", "\(c.fr)\(fills ? "remplir" : "vider") \(fr).") }
            return tr("\(fills ? "Fills" : "Drains") \(en).", "\(fills ? "Remplit" : "Vide") \(fr).")
        case .extraTurn(let c):
            if let c = chance(c) { return tr("\(c.en)take another turn at once.", "\(c.fr)rejouer aussitôt.") }
            return tr("Takes another turn at once.", "Rejoue aussitôt.")
        case .cooldowns(let reach, let delta):
            let w = who(reach, aim: aim), n = turns(abs(delta))
            let en = w.isSelf ? "its own skills" : "the skills of \(w.en)", fr = w.isSelf ? "de ses compétences" : "des compétences \(w.frOf)"
            return delta < 0 ? tr("Takes \(n) off the cooldowns of \(en).", "Retire \(n) à l'attente \(fr).") : tr("Adds \(n) to the cooldowns of \(en).", "Ajoute \(n) à l'attente \(fr).")
        case .revive(let reach, let s, let c):
            let w = who(reach, aim: aim)
            if w.isSelf {
                if let c = chance(c) { return tr("\(c.en)come back to life with \(share(s)) of its HP.", "\(c.fr)revenir à la vie avec \(share(s)) de ses PV.") }
                return tr("Comes back to life with \(share(s)) of its HP.", "Revient à la vie avec \(share(s)) de ses PV.")
            }
            if let c = chance(c) { return tr("\(c.en)bring \(w.en) back with \(share(s)) of their HP.", "\(c.fr)ramener \(w.fr) avec \(share(s)) de leurs PV.") }
            return tr("Brings \(w.en) back with \(share(s)) of their HP.", "Ramène \(w.fr) avec \(share(s)) de leurs PV.")
        case .extend(let reach, let buffs, let n):
            let w = who(reach, aim: aim), t = turns(abs(n))
            let en = w.isSelf ? "its own \(buffs ? "buffs" : "debuffs")" : "the \(buffs ? "buffs" : "debuffs") of \(w.en)"
            let fr = w.isSelf ? "ses \(buffs ? "bonus" : "malus")" : "les \(buffs ? "bonus" : "malus") \(w.frOf)"
            return n >= 0 ? tr("Extends \(en) by \(t).", "Prolonge de \(t) \(fr).") : tr("Shortens \(en) by \(t).", "Raccourcit de \(t) \(fr).")
        }
    }

    // MARK: Leaders

    static func place(_ place: Lead.Place) -> String {
        switch place {
        case .everywhere: tr("everywhere", "partout")
        case .campaign: tr("in the campaign", "dans la campagne")
        case .dungeons: tr("in dungeons and keeps", "dans les donjons et sanctuaires")
        case .arena: tr("in the Arena", "à l'Arène")
        case .colossus: tr("against the Colossus", "contre le Colosse")
        case .tower: tr("in the Spire", "dans la Flèche")
        case .trials: tr("in faction trials", "dans les épreuves de faction")
        }
    }

    /// "ATK +20%" or "ACC +50".
    static func gift(_ lead: Lead) -> String {
        let isPoints = lead.stat == .accuracy || lead.stat == .resistance
        return "\(lead.stat.name.text) +\(isPoints ? Numbers.plain(lead.value) : points(lead.value))"
    }

    /// "ATK +20% for the whole team, in the campaign".
    static func lead(_ lead: Lead) -> String {
        let whom = lead.affinity.map { a in tr("for the team's \(a.name.en) heroes", "pour les héros \(a.name.fr) de l'équipe") } ?? tr("for the whole team", "pour toute l'équipe")
        return "\(gift(lead)) \(whom), \(place(lead.place))"
    }

    /// The skill book a hero reads: its rarity, between rare and legendary (`Play.read`).
    static func book(_ data: HeroData) -> Item { .book(max(.rare, data.rarity > .legendary ? .legendary : data.rarity)) }

    /// The level a hero's masteries count from: stars bring ten levels each (`Play.learn`).
    static func masteryLevel(_ hero: Hero) -> Int { hero.level + (hero.stars - 1) * 10 }

    // MARK: Symbols

    /// What a skill is, in a word: "Basic", "Passive", or its cooldown in turns.
    static func short(_ skill: SkillData) -> String {
        switch skill.kind {
        case .basic: tr("Basic", "Base")
        case .active: turns(skill.cooldown)
        case .passive: tr("Passive", "Passif")
        }
    }

    static func symbol(_ skill: SkillData) -> String {
        switch skill.kind {
        case .basic: "hand.raised.fill"
        case .active: skill.actions.contains { if case .heal = $0 { true } else { false } } ? "cross.fill" : "bolt.fill"
        case .passive: "sparkle"
        }
    }

    static func symbol(_ stat: Stat) -> String {
        switch stat {
        case .health: "heart.fill"
        case .attack: "burst.fill"
        case .defense: "shield.fill"
        case .speed: "hare.fill"
        case .critRate: "scope"
        case .critDamage: "bolt.fill"
        case .resistance: "hand.raised.fill"
        case .accuracy: "target"
        }
    }

    /// A mastery's stat, or a star for a power.
    static func symbol(_ mastery: Mastery) -> String {
        if let stat = Stat.allCases.first(where: { mastery.stats[$0] != nil }) { return symbol(stat) }
        return "sparkles"
    }
}
