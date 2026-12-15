import HeroRules
import SwiftUI

/// Where a battle was fought, as precisely as can be told.
enum HomeSpot: Hashable {
    case campaign(StageID?)
    /// A dungeon or a keep; nil when only "a keep" is known.
    case dungeon(Dungeon?, stage: Int?)
    case colossus(Colossus.Level?)
    case tower(Int?)
    case trial(String, stage: Int?)
    case arena

    /// A battle keeps only the key of its team ("campaign", "dungeon.wyrm", "keep", "trial.abyss"). Its stage is found again
    /// from the foes it met: every place draws them the same way each time.
    @MainActor
    static func of(_ key: String, fought: Play.Fought?, account: Account) -> HomeSpot {
        if let fought, let known = found[fought.setup.seed] { return known }
        let spot = guess(key, fought: fought, account: account)
        if let fought { found[fought.setup.seed] = spot }
        return spot
    }

    @MainActor private static var found: [UInt64: HomeSpot] = [:]

    private static func guess(_ key: String, fought: Play.Fought?, account: Account) -> HomeSpot {
        let faces = fought?.setup.waves.map { $0.map(\.face) }
        func same(_ waves: [[Fighter]]) -> Bool { waves.map { $0.map(\.face) } == faces }
        /// The likeliest first: the one being pushed, the last won, then the rest.
        func order(_ best: Int, _ last: Int) -> [Int] { ([best + 1, best] + (1...last).reversed()).filter { (1...last).contains($0) } }
        switch key {
        case "campaign":
            guard faces != nil else { return .campaign(nil) }
            let near = [account.frontier, account.furthest].compactMap { $0 }
            let id = (near + StageID.all.filter { $0 <= account.frontier }.reversed()).first { same(Campaign.waves($0)) }
            return .campaign(id)
        case "keep":
            let boss = fought?.setup.waves.last?.first?.face
            guard let keep = Dungeon.allCases.first(where: { $0.keep != nil && $0.boss == boss }) else { return .dungeon(nil, stage: nil) }
            return .dungeon(keep, stage: order(account.dungeons[keep.rawValue] ?? 0, Dungeon.stages).first { same(keep.waves($0)) })
        case "colossus":
            let level = fought?.setup.waves.first?.first?.level
            return .colossus(Colossus.Level.allCases.first { Int($0.tier.rounded()) == level })
        case "tower":
            guard faces != nil else { return .tower(nil) }
            return .tower(order(account.tower, Tower.floors).first { same(Tower.waves($0, month: account.towerMonth)) })
        case "arena":
            return .arena
        default:
            if key.hasPrefix("dungeon."), let dungeon = Dungeon(rawValue: String(key.dropFirst(8))) {
                guard faces != nil else { return .dungeon(dungeon, stage: nil) }
                return .dungeon(dungeon, stage: order(account.dungeons[dungeon.rawValue] ?? 0, Dungeon.stages).first { same(dungeon.waves($0)) })
            }
            if key.hasPrefix("trial.") {
                let faction = String(key.dropFirst(6))
                guard faces != nil else { return .trial(faction, stage: nil) }
                return .trial(faction, stage: order(account.trials[faction] ?? 0, Trial.stages).first { same(Trial.waves(faction: faction, stage: $0)) })
            }
            return .campaign(nil)
        }
    }

    /// "Chapter 3-5 (Hard)", "Wyrm's Lair, stage 12".
    var sentence: String {
        switch self {
        case .campaign(let id?): return tr("Campaign \(id.label)", "Campagne \(id.label)")
        case .campaign(nil): return tr("Campaign", "Campagne")
        case .dungeon(let d?, let stage?): return tr("\(d.name.en), stage \(stage)", "\(d.name.fr), étape \(stage)")
        case .dungeon(let d?, nil): return d.name.text
        case .dungeon(nil, _): return tr("Keeps", "Sanctuaires")
        case .colossus(let level?): return tr("The Colossus, \(level.name.en.lowercased())", "Le Colosse, \(level.name.fr.lowercased())")
        case .colossus(nil): return tr("The Colossus", "Le Colosse")
        case .tower(let floor?): return tr("The Spire, floor \(floor)", "La Flèche, étage \(floor)")
        case .tower(nil): return tr("The Spire", "La Flèche")
        case .trial(let f, let stage):
            let name = Faction.byID[f]?.name ?? HeroRules.Phrase(f)
            return stage.map { tr("\(name.en) trial, stage \($0)", "Épreuve \(name.fr), étape \($0)") } ?? tr("\(name.en) trial", "Épreuve \(name.fr)")
        case .arena: return tr("Arena", "Arène")
        }
    }

    /// Over the stage: a big number, a line, a name.
    func banner(_ account: Account) -> (number: String?, line: String, title: String) {
        switch self {
        case .campaign(let id):
            let id = id ?? account.frontier
            return (id.label, tr("Campaign, \(id.difficulty.name.en)", "Campagne, \(id.difficulty.name.fr)"), Campaign.place(id).name.text)
        case .dungeon(let d, let stage):
            let isKeep = d?.keep != nil || d == nil
            return (stage.map(String.init), isKeep ? tr("Keep", "Sanctuaire") + (stage != nil ? tr(", stage", ", étape") : "") : tr("Dungeon", "Donjon") + (stage != nil ? tr(", stage", ", étape") : ""),
                    d?.name.text ?? tr("A keep", "Un sanctuaire"))
        case .colossus(let level): return (nil, level?.name.text ?? "", Topic.colossus.title)
        case .tower(let floor): return (floor.map(String.init), tr("Floor", "Étage"), Topic.tower.title)
        case .trial(let f, let stage): return (stage.map(String.init), tr("Faction trial", "Épreuve de faction") + (stage != nil ? tr(", stage", ", étape") : ""), Faction.byID[f]?.name.text ?? f)
        case .arena: return (nil, Arena.League.of(account.arena.rating).name.text, Topic.arena.title)
        }
    }

    /// The place painted behind it, as the stage paints it.
    static func place(_ key: String?, _ account: Account) -> Place {
        guard let key else { return Place.of(chapter: account.frontier.number) }
        if key.hasPrefix("dungeon.") || key == "keep" { return .infernal }
        if key == "colossus" { return .frozen }
        if key == "tower" { return .vaults }
        if key.hasPrefix("trial.") { return Place.of(faction: String(key.dropFirst(6))) }
        if key == "arena" { return .court }
        return Place.of(chapter: account.frontier.number)
    }
}

/// A battle of the journal, with the fight itself while it is still kept.
struct HomeBattle: Identifiable {
    let entry: Entry
    let key: String
    let won: Bool
    /// Its place in `store.battles`, to watch it again.
    let index: Int?
    let fought: Play.Fought?
    var id: Int { entry.id }

    /// The journal's battles, the latest first, each matched with its fight when it is one of the last ones kept. Both are
    /// written by the same `Play.fight`, in the same order: they are matched from the end, as long as they agree.
    @MainActor
    static func latest(_ store: AccountStore, limit: Int? = nil) -> [HomeBattle] {
        let battles = store.battles
        var out: [HomeBattle] = [], k = battles.count - 1, matching = true
        for entry in store.account.journal.reversed() {
            guard case .battle(let key, let won, _) = entry.kind else { continue }
            var index: Int?
            if matching, k >= 0, battles[k].venue == key, battles[k].outcome.won == won { index = k; k -= 1 } else { matching = false }
            out.append(HomeBattle(entry: entry, key: key, won: won, index: index, fought: index.map { battles[$0] }))
            if let limit, out.count >= limit { break }
        }
        return out
    }

    /// Where, in words, with the damage dealt to the colossus.
    @MainActor
    func sentence(_ account: Account) -> String {
        let spot = HomeSpot.of(key, fought: fought, account: account)
        if case .colossus = spot {
            if let dealt = fought?.outcome.dealt.reduce(0, +) { return spot.sentence + tr(" · \(Numbers.short(dealt)) damage", " · \(Numbers.short(dealt)) de dégâts") }
            // An older strike: its chest is the journal's line just before it.
            if case .chest(let n, let level)? = account.journal.last(where: { $0.id < entry.id })?.kind {
                let name = Colossus.Level(rawValue: level)?.name ?? HeroRules.Phrase("\(level)")
                return n > 0 ? tr("The Colossus, \(name.en.lowercased()) · chest \(n)", "Le Colosse, \(name.fr.lowercased()) · coffre \(n)") : tr("The Colossus, \(name.en.lowercased()) · no chest", "Le Colosse, \(name.fr.lowercased()) · sans coffre")
            }
            return spot.sentence
        }
        // Won or lost in a word too: the seal's color is never alone.
        return spot.sentence + (won ? tr(" · won", " · gagné") : tr(" · lost", " · perdu"))
    }
}

/// A line of the journal, told: an icon, a sentence, maybe a hero.
struct HomeEntryWords {
    let symbol: String
    let color: Color
    let text: String
    /// The hero it is about, by roster id: always one who was owned, so named.
    let hero: String?
    /// Good or bad news, when it is one or the other.
    let mood: Bool?

    @MainActor
    init(_ entry: Entry, _ store: AccountStore) {
        func name(_ kind: String) -> String { Roster.byID[kind]?.shortName ?? kind }
        let account = store.account
        switch entry.kind {
        case .battle(let key, let won, _):
            let spot = HomeSpot.of(key, fought: nil, account: account).sentence
            (symbol, color, text, hero, mood) = ("flag.2.crossed.fill", won ? Ink.tide : Ink.coal, won ? tr("Won: \(spot)", "Victoire\u{00A0}: \(spot)") : tr("Lost: \(spot)", "Défaite\u{00A0}: \(spot)"), nil, won)
        case .summoned(let kind, let shard):
            (symbol, color, text, hero, mood) = ("sparkles", Ink.lantern, tr("\(name(kind)) joined you (\(shard.name.en))", "\(name(kind)) te rejoint (\(shard.name.fr))"), kind, nil)
        case .ranked(let kind, let stars):
            (symbol, color, text, hero, mood) = ("star.circle.fill", Ink.gold, tr("\(name(kind)) now has \(stars) stars", "\(name(kind)) a maintenant \(stars) étoiles"), kind, true)
        case .ascended(let kind, let step):
            (symbol, color, text, hero, mood) = ("flask.fill", Ink.essence, tr("\(name(kind)) ascended: step \(step) of 6", "\(name(kind)) fait son ascension\u{00A0}: palier \(step) sur 6"), kind, true)
        case .leveled(let kind, let level):
            (symbol, color, text, hero, mood) = ("arrow.up.circle.fill", Ink.tide, tr("\(name(kind)) reached level \(level)", "\(name(kind)) atteint le niveau \(level)"), kind, true)
        case .gear(let rarity, let stars):
            (symbol, color, text, hero, mood) = ("shield.fill", rarity.color, tr("\(rarity.name.en) gear found, \(stars) stars", "Équipement \(rarity.name.fr.lowercased()) trouvé, \(stars) étoiles"), nil, nil)
        case .stage(let label):
            (symbol, color, text, hero, mood) = ("flag.fill", Ink.lantern, tr("Stage \(label) won for the first time", "Étape \(label) gagnée pour la première fois"), nil, true)
        case .league(let n):
            let league = Arena.League(rawValue: n)?.name ?? HeroRules.Phrase("\(n)")
            (symbol, color, text, hero, mood) = ("trophy.fill", Ink.gold, tr("Arena: \(league.en) league reached", "Arène\u{00A0}: ligue \(league.fr) atteinte"), nil, true)
        case .chest(let n, let level):
            let name = Colossus.Level(rawValue: level)?.name ?? HeroRules.Phrase("\(level)")
            (symbol, color, text, hero, mood) = ("shippingbox.fill", n > 0 ? Ink.gold : Ink.dust, n > 0 ? tr("The Colossus, \(name.en.lowercased()): chest \(n) of 6", "Le Colosse, \(name.fr.lowercased())\u{00A0}: coffre \(n) sur 6") : tr("The Colossus, \(name.en.lowercased()): not enough damage for a chest", "Le Colosse, \(name.fr.lowercased())\u{00A0}: pas assez de dégâts pour un coffre"), nil, nil)
        case .mission(let id):
            let mission = Missions.all.first { $0.id == id }?.text.text ?? id
            (symbol, color, text, hero, mood) = ("list.number", Ink.lantern, tr("Mission done: \(mission)", "Mission accomplie\u{00A0}: \(mission)"), nil, true)
        case .fused(let kind):
            (symbol, color, text, hero, mood) = ("atom", Ink.essence, tr("Fusion: \(name(kind)) joined you", "Fusion\u{00A0}: \(name(kind)) te rejoint"), kind, true)
        case .adopted(let key, let team):
            let names = team.compactMap { account.hero($0).map { name($0.kind) } }.joined(separator: ", ")
            (symbol, color, text, hero, mood) = ("person.3.fill", Ink.tide, tr("New team for \(TeamKey(key).name): \(names)", "Nouvelle équipe pour \(TeamKey(key).name)\u{00A0}: \(names)"), team.first.flatMap { account.hero($0)?.kind }, true)
        case .quest(let id):
            let quest = account.quests.quests.first { $0.id == id }?.text.text
            let span = id.hasPrefix("week") ? tr("Weekly quest", "Quête de la semaine") : id.hasPrefix("month") ? tr("Monthly quest", "Quête du mois") : tr("Daily quest", "Quête du jour")
            (symbol, color, text, hero, mood) = ("checklist", Ink.lantern, quest.map { tr("\(span) done: \($0)", "\(span) accomplie\u{00A0}: \($0)") } ?? tr("\(span) done", "\(span) accomplie"), nil, true)
        }
    }
}

/// When, in words: "12 min ago".
enum HomeTime {
    static func ago(_ date: Date, now: Date) -> String {
        let seconds = now.timeIntervalSince(date)
        // Coarse: minutes under an hour, whole hours under a day, then days and hours ("19 h ago", never "19 h 37").
        let coarse = seconds >= 3600 ? (seconds / 3600).rounded(.down) * 3600 : seconds
        return seconds < 60 ? tr("just now", "à l'instant") : tr("\(Numbers.duration(coarse)) ago", "il y a \(Numbers.duration(coarse))")
    }

    /// Time left until the day, the week or the month turns, in the player's calendar.
    static func left(_ unit: Foundation.Calendar.Component, now: Date, calendar: Foundation.Calendar) -> String {
        let end = calendar.dateInterval(of: unit, for: now)?.end ?? now
        return Numbers.duration(end.timeIntervalSince(now))
    }
}
