import HeroRules
import SwiftUI

/// A saved team, by its key ("campaign", "dungeon.wyrm", "trial.sunguard", "training"...): where it fights, how many go,
/// where its leader's gift counts.
struct TeamKey {
    let key: String

    init(_ key: String) { self.key = key }

    /// The dungeon of a "dungeon.<name>" key.
    var dungeon: Dungeon? { key.hasPrefix("dungeon.") ? Dungeon(rawValue: String(key.dropFirst(8))) : nil }
    /// The faction of a "trial.<faction>" key: only its heroes may go.
    var faction: String? { key.hasPrefix("trial.") ? String(key.dropFirst(6)) : nil }
    var isTraining: Bool { key == "training" }

    var name: String {
        if let dungeon { return dungeon.name.text }
        if let faction { return tr("Trial: \(Faction.byID[faction]?.name.en ?? faction)", "Épreuve\u{00A0}: \(Faction.byID[faction]?.name.fr ?? faction)") }
        switch key {
        case "campaign": return tr("Campaign", "Campagne")
        case "keep": return tr("Keeps", "Sanctuaires")
        case "colossus": return tr("Colossus", "Colosse")
        case "tower": return tr("The Spire", "La Flèche")
        case "arena": return tr("Arena", "Arène")
        case "training": return tr("Training", "Entraînement")
        default: return key
        }
    }

    /// Four in the campaign and the arena, two in training, five elsewhere (`Venue.seats`, `Play.trainingSeats`).
    var seats: Int {
        switch key {
        case "campaign", "arena": 4
        case "training": Play.trainingSeats
        default: 5
        }
    }

    /// Where the leader's gift is weighed. Training has no leader: it is counted as the campaign.
    var place: Lead.Place {
        if dungeon != nil { return .dungeons }
        if faction != nil { return .trials }
        switch key {
        case "keep": return .dungeons
        case "colossus": return .colossus
        case "tower": return .tower
        case "arena": return .arena
        default: return .campaign
        }
    }

    var topic: Topic {
        if dungeon != nil { return .dungeons }
        if faction != nil { return .trials }
        switch key {
        case "keep": return .keeps
        case "colossus": return .colossus
        case "tower": return .tower
        case "arena": return .arena
        case "training": return .training
        default: return .campaign
        }
    }

    var scene: String {
        if let dungeon { return Place.of(.dungeon(dungeon, stage: 1)).scene }
        if let faction { return Place.of(faction: faction).scene }
        switch key {
        case "keep": return Place.drowned.scene
        case "colossus": return Place.frozen.scene
        case "tower": return Place.vaults.scene
        case "arena": return Place.court.scene
        case "training": return Place.cellars.scene
        default: return Place.cellars.scene
        }
    }

    var symbol: String {
        if dungeon != nil { return "door.left.hand.closed" }
        if faction != nil { return Faction.byID[faction ?? ""]?.symbol ?? "flag.2.crossed.fill" }
        return topic.symbol
    }

    /// What the team is for, in a sentence.
    var purpose: String {
        if let dungeon { return tr("Fights the boss of \(dungeon.name.en). \(dungeon.gives.en).", "Affronte le boss de \(dungeon.name.fr). \(dungeon.gives.fr).") }
        if let faction, let f = Faction.byID[faction] { return tr("Only \(f.name.en) heroes may enter its trial: epic and legendary heroes of the faction wait at the end.", "Seuls les héros \(f.name.fr) entrent dans son épreuve\u{00A0}: des héros épiques et légendaires de la faction attendent au bout.") }
        switch key {
        case "campaign": return tr("The team the steward sends through the campaign, with your energy: it learns the most, and brings back gold, gear and spirits.", "L'équipe que l'intendant envoie en campagne avec ton énergie\u{00A0}: c'est elle qui apprend le plus, et elle rapporte or, équipement et esprits.")
        case "keep": return tr("Fights in the keeps, whose potions make heroes ascend.", "Combat dans les sanctuaires, dont les potions font faire leurs ascensions aux héros.")
        case "colossus": return tr("Strikes the Colossus with its keys: the more damage, the better the chest.", "Frappe le Colosse avec ses clés\u{00A0}: plus de dégâts, meilleur coffre.")
        case "tower": return tr("Climbs the Spire, a floor per key, a boss every ten.", "Gravit la Flèche, un étage par clé, un boss tous les dix.")
        case "arena": return tr("Fights other guilds' defenses for rating and medals.", "Affronte les défenses d'autres guildes pour la cote et les médailles.")
        case "training": return Topic.training.what
        default: return ""
        }
    }

    /// Where it shows among the others.
    var order: Int {
        if let dungeon { return 10 + (Dungeon.allCases.firstIndex(of: dungeon) ?? 0) }
        if let faction { return 40 + (Faction.all.firstIndex { $0.id == faction } ?? 0) }
        return ["campaign": 0, "training": 1, "keep": 25, "colossus": 30, "tower": 31, "arena": 32][key] ?? 60
    }

    // MARK: Strength

    /// The hall, the index and a leader, as a battle there counts them.
    static func boosts(_ account: Account, leader: Hero?, place: Lead.Place) -> Boosts {
        Boosts(hall: Hall.bonuses(account.hall), index: HeroRules.Index.bonuses(account.index), lead: leader?.data.lead, place: place)
    }

    /// The team's heroes, in order, led by the first.
    func heroes(_ ids: [String], in account: Account) -> [Hero] { ids.compactMap { account.hero($0) }.prefix(seats).map { $0 } }

    /// Every hero's power with this leader, here.
    func powers(_ heroes: [Hero], in account: Account) -> [String: Double] {
        let boosts = TeamKey.boosts(account, leader: isTraining ? nil : heroes.first, place: place)
        return Dictionary(heroes.map { ($0.id, Sheet($0, gear: account.gear(of: $0), boosts: boosts).power) }, uniquingKeysWith: { a, _ in a })
    }

    func total(_ heroes: [Hero], in account: Account) -> Double { powers(heroes, in: account).values.reduce(0, +) }

    /// The team as the steward composes it (`Play.compose`): the pinned heroes first, then the strongest allowed.
    func composed(_ account: Account) -> [String] {
        let power = Dictionary(account.heroes.map { ($0.id, Sheet($0, gear: account.gear(of: $0)).power) }, uniquingKeysWith: { a, _ in a })
        let allowed = account.heroes.filter(admits).sorted { (power[$0.id] ?? 0, $0.id) > (power[$1.id] ?? 0, $1.id) }.map(\.id)
        let pinned = (account.pins[key] ?? []).filter(allowed.contains)
        return Array((pinned + allowed.filter { !pinned.contains($0) }).prefix(seats))
    }

    /// Whether this hero may sit here.
    func admits(_ hero: Hero) -> Bool { faction.map { hero.data.faction == $0 } ?? true }

    /// What the leader gives here, or why not.
    func leadLine(_ leader: Hero?) -> (text: String, applies: Bool)? {
        guard !isTraining, let leader else { return nil }
        guard let lead = leader.data.lead else {
            return (tr("\(leader.data.name.en) has no leader skill: rare heroes and better do.", "\(leader.data.name.fr) n'a pas de talent de chef\u{00A0}: les héros rares et mieux en ont un."), false)
        }
        let applies = lead.place == .everywhere || lead.place == place
        return (applies ? HeroWords.lead(lead) : tr("\(HeroWords.lead(lead)): not here.", "\(HeroWords.lead(lead))\u{00A0}: pas ici."), applies)
    }
}
