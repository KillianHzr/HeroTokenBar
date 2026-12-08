import Foundation

/// The guild's buildings. Each can be raised without end, and stays raised for good.
enum Building: String, Codable, CaseIterable, Sendable {
    case tavern, forge, infirmary, library, vault, watchtower, chapel, reliquary

    var name: Phrase {
        switch self {
        case .tavern: Phrase("Summoning Room", "Salle d'invocation")
        case .forge: Phrase("Forge", "Forge")
        case .infirmary: Phrase("Infirmary", "Infirmerie")
        case .library: Phrase("Library", "Bibliothèque")
        case .vault: Phrase("Vault", "Coffre-fort")
        case .watchtower: Phrase("Map Room", "Salle des cartes")
        case .chapel: Phrase("Chapel", "Chapelle")
        case .reliquary: Phrase("Reliquary", "Reliquaire")
        }
    }

    var icon: String { "hall/\(rawValue)" }

    /// What it is for, in one line.
    var purpose: Phrase {
        switch self {
        case .tavern: Phrase("Better heroes when you summon", "De meilleurs héros quand tu invoques")
        case .forge: Phrase("Items can be made stronger", "Des objets qu'on peut renforcer davantage")
        case .infirmary: Phrase("The team heals better between fights", "L'équipe se soigne mieux entre les combats")
        case .library: Phrase("Heroes level up faster", "Les héros montent de niveau plus vite")
        case .vault: Phrase("More gold, more room for items", "Plus d'or, plus de place pour les objets")
        case .watchtower: Phrase("More paths to choose from, rarer loot", "Plus de chemins au choix, un butin plus rare")
        case .chapel: Phrase("Stronger blessings", "Des bénédictions plus fortes")
        case .reliquary: Phrase("More relics carried at once", "Plus de reliques portées en même temps")
        }
    }

    /// What the company gets from it, always on.
    func perks(level: Int) -> [Perk] {
        guard level > 0 else { return [] }
        let n = Double(level)
        switch self {
        case .tavern, .forge: return []
        case .infirmary: return [.recovery(1.5 * n), .flaskPower(4 * n)]
        case .library: return [.stat(.insight, 4 * n)]
        case .vault: return [.stat(.gold, 4 * n)]
        case .watchtower: return [.stat(.luck, 1.5 * n), .trapSense(min(60, 5 * n))]
        case .chapel, .reliquary: return []
        }
    }

    /// What this level does, in words.
    func effects(level: Int) -> [String] {
        let more = Numbers.signedPercent
        /// Only what the level gives: nothing is announced as giving nothing.
        func gained(_ text: @autoclosure () -> String) -> [String] { level > 0 ? [text()] : [] }
        let bonuses = level > 0 ? perks(level: level).map { $0.text() } : []
        switch self {
        case .tavern:
            let chance = more(Double(min(25, level)) * 2, 0), wait = Calling.legendaryPatience(tavern: level)
            return [tr("A legendary hero at the latest every \(wait) summons", "Un héros légendaire au plus tard toutes les \(wait) invocations")] + gained(tr("\(chance) chance of epic heroes or better", "\(chance) de chances de héros épiques ou mieux"))
        case .forge:
            let essence = more(Double(level) * 5, 0)
            return [tr("Items strengthened up to +\(Hall.temperCap(level))", "Objets renforcés jusqu'à +\(Hall.temperCap(level))")]
                + gained(tr("\(essence) essence from recycling", "\(essence) d'essence en recyclant"))
        case .library:
            let share = Numbers.percent(Hall.trainingShare(level) * 100)
            return bonuses + [tr("In training: \(share) of the experience", "À l'entraînement : \(share) de l'expérience")]
                + (level >= Training.secondPlace ? [tr("\(Training.places(library: level)) training places", "\(Training.places(library: level)) places d'entraînement")] : [])
        case .vault: return [tr("Room for \(Hall.stashSize(level)) items", "Place pour \(Hall.stashSize(level)) objets")] + bonuses
        case .watchtower: return [tr("\(Hall.routeChoices(level)) paths to choose from", "\(Hall.routeChoices(level)) chemins au choix")] + bonuses
        case .chapel:
            let faith = more((Hall.boonFactor(level) - 1) * 100, 0)
            return [tr("\(Hall.boonChoices(level)) blessings to choose from", "\(Hall.boonChoices(level)) bénédictions au choix")] + gained(tr("Blessings \(faith) stronger", "Bénédictions \(faith) plus fortes"))
        case .reliquary:
            let strength = more((Hall.relicFactor(level) - 1) * 100, 0)
            return [tr("\(Hall.relicSlots(level)) relics carried", "\(Hall.relicSlots(level)) reliques portées")] + gained(tr("Relics \(strength) stronger", "Reliques \(strength) plus fortes"))
        case .infirmary: return level > 0 ? bonuses : [tr("Nothing yet", "Rien encore")]
        }
    }

    /// Gold for the next level.
    func cost(level: Int) -> Double {
        let base: Double = switch self {
        case .tavern: 120
        case .forge: 100
        case .infirmary: 90
        case .library: 110
        case .vault: 80
        case .watchtower: 140
        case .chapel: 160
        case .reliquary: 200
        }
        return (base * pow(1.55, Double(level))).rounded()
    }
}

/// What the buildings' levels are worth.
enum Hall {
    static func temperCap(_ forge: Int) -> Int { 3 + forge }
    /// What a trainee learns of a fight they are not in: always less than those who are.
    static func trainingShare(_ library: Int) -> Double { min(0.9, 0.5 + 0.02 * Double(library)) }
    static func stashSize(_ vault: Int) -> Int { min(300, 48 + 8 * vault) }
    static func routeChoices(_ maps: Int) -> Int { maps >= 6 ? 4 : maps >= 1 ? 3 : 2 }
    static func boonChoices(_ chapel: Int) -> Int { chapel >= 5 ? 4 : 3 }
    static func boonFactor(_ chapel: Int) -> Double { 1 + 0.04 * Double(chapel) }
    static func relicSlots(_ reliquary: Int) -> Int { 2 + (reliquary >= 1 ? 1 : 0) + (reliquary >= 4 ? 1 : 0) + (reliquary >= 8 ? 1 : 0) + (reliquary >= 14 ? 1 : 0) }
    static func relicFactor(_ reliquary: Int) -> Double { 1 + 0.02 * Double(reliquary) }
    static let flasks = 3
    static let flaskHealing = 40.0
    /// Health regained after each battle without anything else, percent.
    static let recovery = 9.0
}

/// What embers light, for good, in the guild's own sky.
enum Constellation: String, Codable, CaseIterable, Sendable {
    case bear, sword, shield, owl, coin, clover, stair, hearth, wick, comet

    var name: Phrase {
        switch self {
        case .bear: Phrase("The Bear", "L'Ours")
        case .sword: Phrase("The Sword", "L'Épée")
        case .shield: Phrase("The Shield", "Le Bouclier")
        case .owl: Phrase("The Owl", "La Chouette")
        case .coin: Phrase("The Coin", "La Pièce")
        case .clover: Phrase("The Clover", "Le Trèfle")
        case .stair: Phrase("The Stair", "L'Escalier")
        case .hearth: Phrase("The Hearth", "Le Foyer")
        case .wick: Phrase("The Wick", "La Mèche")
        case .comet: Phrase("The Comet", "La Comète")
        }
    }

    /// Where it ends, for the few that do.
    var cap: Int? {
        switch self {
        case .hearth: 10
        case .wick: 15
        case .stair: 20
        case .comet: 10
        default: nil
        }
    }

    func cost(rank: Int) -> Int {
        let base: Double = switch self {
        case .bear, .sword, .shield: 2
        case .owl, .coin, .clover: 2
        case .stair: 3
        case .hearth: 4
        case .wick, .comet: 4
        }
        return Int((base * pow(Double(rank + 1), 1.35)).rounded())
    }

    func perks(rank: Int) -> [Perk] {
        let n = Double(rank)
        guard rank > 0 else { return [] }
        switch self {
        case .bear: return [.aura(.health, 8 * n)]
        case .sword: return [.aura(.power, 8 * n)]
        case .shield: return [.aura(.armor, 12 * n), .aura(.ward, 12 * n)]
        case .owl: return [.stat(.insight, 10 * n)]
        case .coin: return [.stat(.gold, 15 * n)]
        case .clover: return [.stat(.luck, 6 * n)]
        case .comet: return [.skillHaste(.ultimate, 3 * n)]
        case .stair, .hearth, .wick: return []
        }
    }

    func effect(rank: Int) -> String {
        switch self {
        case _ where rank == 0 && self != .hearth: tr("Not lit", "Éteinte")
        case .stair: tr("You start again \(rank) region\(rank > 1 ? "s" : "") further", "Tu recommences \(rank) région\(rank > 1 ? "s" : "") plus loin")
        case .hearth: tr("You keep \(Constellation.heirlooms(rank)) items at each rebirth", "Tu gardes \(Constellation.heirlooms(rank)) objets à chaque renaissance")
        case .wick: tr("Rooms cost \(Numbers.percent(Double(rank) * 2)) fewer tokens", "Les salles coûtent \(Numbers.percent(Double(rank) * 2)) de tokens en moins")
        default: perks(rank: rank).map { $0.text() }.joined(separator: ", ")
        }
    }

    static func heirlooms(_ hearth: Int) -> Int { 2 + hearth }
}

/// A flame for the lantern: what calls a hero. The better the flame, the better who may answer.
enum Flame: String, Codable, CaseIterable, Sendable {
    case plain, silver, gold

    var name: Phrase {
        switch self {
        case .plain: Phrase("Flame", "Flamme")
        case .silver: Phrase("Silver flame", "Flamme d'argent")
        case .gold: Phrase("Golden flame", "Flamme d'or")
        }
    }
}

/// A small job pinned on the board each morning; done on the way, paid at once.
struct Bounty: Codable, Sendable, Equatable, Identifiable {
    enum Goal: Codable, Sendable, Equatable {
        case slay(Family), kills, rooms, floors, treasures, elites, gold, springs, items
    }

    var id: String
    var goal: Goal
    var target: Int
    var progress = 0
    var isPaid = false

    var isDone: Bool { progress >= target }

    var text: String {
        let n = Numbers.short(target)
        switch goal {
        case .slay(let family): return tr("Slay \(n) \(family.name.en.lowercased())", "Tuer \(n) \(family.name.fr.lowercased())")
        case .kills: return tr("Slay \(n) monsters", "Tuer \(n) monstres")
        case .rooms: return tr("Cross \(n) rooms", "Traverser \(n) salles")
        case .floors: return tr("Clear \(n) steps", "Franchir \(n) étapes")
        case .treasures: return tr("Open \(n) treasures", "Ouvrir \(n) trésors")
        case .elites: return tr("Beat \(n) elites", "Battre \(n) élites")
        case .gold: return tr("Gather \(n) gold", "Amasser \(n) pièces d'or")
        case .springs: return tr("Rest at \(n) springs", "Se reposer à \(n) sources")
        case .items: return tr("Find \(n) items", "Trouver \(n) objets")
        }
    }
}

struct BountyBoard: Codable, Sendable, Equatable {
    /// The flame of a day whose three jobs are done is sometimes a silver one.
    static let silverOdds = 0.06

    var day = ""
    var bounties: [Bounty] = []
    var isBonusPaid = false

    static func draw(day: String, seed: UInt64, floor: Int, biome: Biome) -> BountyBoard {
        var dice = Dice(seed, Dice.hash("bounty:" + day))
        let families = Array(Set(biome.data.monsters.map(\.family))).sorted { $0.rawValue < $1.rawValue }
        let gold = max(50, Int(DelveRules.gold(floor: floor) * 40))
        let pool: [(Bounty.Goal, Int)] = [
            (.slay(dice.pick(families)), 12 + dice.roll(4) * 3), (.kills, 40 + dice.roll(4) * 10), (.rooms, 20 + dice.roll(4) * 5),
            (.floors, 4 + dice.roll(4)), (.treasures, 3 + dice.roll(3)), (.elites, 2 + dice.roll(3)), (.gold, gold), (.springs, 2 + dice.roll(2)),
            (.items, 8 + dice.roll(3) * 2),
        ]
        let picked = dice.sample(pool, 3)
        return BountyBoard(day: day, bounties: picked.enumerated().map { Bounty(id: "\(day)-\($0)", goal: $1.0, target: $1.1) })
    }
}

/// Deeds counted forever, each with steps that never stop growing.
struct Feat: Sendable, Identifiable {
    let id: String
    let name: Phrase
    /// What is counted: "{n}" is the next step.
    let line: Phrase
    let first: Double
    let growth: Double
    /// Where the count itself stops, when there are only so many to find.
    let limit: Double?

    var icon: String { "feat/\(id)" }

    /// The count asked for a step, nil past the last one.
    func threshold(_ step: Int) -> Double? {
        let value = rounded(step)
        guard let limit, value > limit else { return value }
        return step > 0 && rounded(step - 1) >= limit ? nil : limit
    }

    private func rounded(_ step: Int) -> Double {
        let raw = first * pow(growth, Double(step))
        guard raw >= 100 else { return raw.rounded() }
        let unit = pow(10, floor(log10(raw)) - 1)
        return (raw / unit).rounded() * unit
    }

    static let byID: [String: Feat] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    private init(_ id: String, _ en: String, _ fr: String, _ lineEN: String, _ lineFR: String, _ first: Double, _ growth: Double, limit: Int? = nil) {
        self.id = id
        self.limit = limit.map(Double.init)
        name = Phrase(en, fr)
        line = Phrase(lineEN, lineFR)
        self.first = first
        self.growth = growth
    }

    static let all: [Feat] = [
        Feat("depth", "Bottomless", "Sans fond", "Clear {n} steps of the campaign", "Franchir {n} étapes de la campagne", 10, 1.5),
        Feat("kills", "Exterminator", "Exterminateur", "Slay {n} monsters", "Tuer {n} monstres", 100, 2.5),
        Feat("bosses", "Kingslayer", "Tueur de rois", "Beat {n} bosses", "Battre {n} boss", 3, 2),
        Feat("elites", "Headhunter", "Chasseur de têtes", "Beat {n} elites", "Battre {n} élites", 10, 2.2),
        Feat("rivals", "Best in Town", "Les meilleurs en ville", "Beat {n} rival teams", "Battre {n} équipes rivales", 2, 2),
        Feat("rooms", "Wanderer", "Grand marcheur", "Cross {n} rooms", "Traverser {n} salles", 100, 2.2),
        Feat("gold", "Deep Pockets", "Poches profondes", "Gather {n} gold", "Amasser {n} pièces d'or", 1000, 6),
        Feat("treasures", "Locksmith", "Serrurier", "Open {n} treasures", "Ouvrir {n} trésors", 10, 2.2),
        Feat("items", "Pack Mule", "Bête de somme", "Find {n} items", "Trouver {n} objets", 25, 2.4),
        Feat("legendaries", "Museum Piece", "Pièce de musée", "Find {n} legendary or mythic items", "Trouver {n} objets légendaires ou mythiques", 1, 2),
        Feat("uniques", "Curator", "Conservateur", "Own {n} different unique items", "Avoir eu {n} objets uniques différents", 3, 1.6, limit: Unique.all.count),
        Feat("relics", "Reliquary", "Ossuaire", "Find {n} relics", "Trouver {n} reliques", 3, 1.8),
        Feat("heroes", "Full House", "Maison pleine", "Gather {n} heroes", "Réunir {n} héros", 6, 1.5, limit: Cast.all.count),
        Feat("awakenings", "Old Friends", "Vieilles connaissances", "Awaken heroes {n} times", "Éveiller des héros {n} fois", 3, 1.8),
        Feat("prismatics", "Stained Glass", "Vitrail", "Have {n} prismatic heroes", "Avoir {n} héros prismatiques", 1, 2, limit: Cast.all.count),
        Feat("classes", "One of Each", "Un de chaque", "Have {n} different classes", "Avoir eu {n} classes différentes", 4, 1.45, limit: HeroClass.allCases.count),
        Feat("level", "Veterans", "Vétérans", "Raise a hero to level {n}", "Amener un héros au niveau {n}", 10, 1.5),
        Feat("temper", "Hammer Time", "Coups de marteau", "Strengthen items {n} times", "Renforcer des objets {n} fois", 5, 2.2),
        Feat("salvage", "Scrapper", "Ferrailleur", "Recycle {n} items", "Recycler {n} objets", 25, 2.4),
        Feat("bounties", "Reliable", "Gens de parole", "Finish {n} missions", "Finir {n} missions", 3, 2),
        Feat("springs", "Bathers", "Baigneurs", "Rest at {n} springs", "Se reposer à {n} sources", 10, 2.2),
        Feat("traps", "Found It", "Je l'ai trouvé", "Set off {n} traps", "Déclencher {n} pièges", 10, 2.2),
        Feat("wipes", "Learning Experience", "L'expérience du terrain", "Be carried home {n} times", "Être ramené au camp {n} fois", 1, 2.5),
        Feat("rift", "Into the Rift", "Dans la faille", "Reach step {n} of the Rift", "Atteindre le palier {n} de la Faille", 5, 1.5),
        Feat("ages", "Keeper of the Flame", "Gardien de la flamme", "Be reborn {n} times", "Renaître {n} fois", 1, 1.7),
        Feat("bestiary", "Naturalist", "Naturaliste", "Meet {n} kinds of monsters", "Rencontrer {n} sortes de monstres", 10, 1.6, limit: Monster.all.count),
        Feat("strange", "Odd Ones Out", "Drôles d'oiseaux", "Find {n} creatures unlike their kind", "Dénicher {n} créatures différentes des leurs", 1, 1.9, limit: Monster.all.count * Variant.allCases.count),
        Feat("tokens", "Burning Bright", "Plein feu", "Burn {n} tokens", "Brûler {n} tokens", 10_000_000, 5),
    ]
}
