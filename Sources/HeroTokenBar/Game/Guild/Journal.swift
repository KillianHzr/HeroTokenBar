import Foundation

/// What a room gave.
struct Gains: Codable, Sendable, Equatable {
    var gold = 0.0
    var essence = 0.0
    var xp = 0.0
    var items: [Item] = []
    var relic: String?
    var flames: [String] = []
    var crests = 0
    var boon: String?
    var flask = false
    /// Percent of health given or taken to everyone.
    var heal = 0.0
    var hurt = 0.0

    var isEmpty: Bool {
        gold == 0 && essence == 0 && items.isEmpty && relic == nil && flames.isEmpty && crests == 0 && boon == nil && !flask && heal == 0 && hurt == 0
    }

    var best: Rarity? { items.map(\.rarity).max() }
}

/// One room crossed.
struct RoomReport: Codable, Sendable, Equatable {
    var kind: RoomKind
    var biome: Biome
    var won = true
    /// Monsters met, by id; a rival guild by its number.
    var foes: [String] = []
    var rivals: Int?
    var traits: [EliteTrait] = []
    /// Those among them unlike their kind.
    var variants: [String: Variant] = [:]
    var seconds = 0
    /// Who did the most, or who was in front.
    var hero: String?
    var encounter: String?
    var wentWell = true
    var hazard: Element?
    var gains = Gains()
    /// Heroes who gained a level, with it.
    var levels: [String: Int] = [:]
    /// Heroes knocked out on the way.
    var fallen: [String] = []
    /// The rift's step, when it was there.
    var rift: Int?
}

/// One line of the guild's journal.
struct LogEntry: Codable, Sendable, Equatable, Identifiable {
    enum Kind: Codable, Sendable, Equatable {
        case room(RoomReport)
        case camp(floor: Int)
        case route(String)
        case boon(String)
        /// Carried back to camp: the gold lost.
        case defeat(camp: Int, lost: Double)
        case riftEnd(step: Int, isBest: Bool)
        case huntEnd(String, finished: Bool)
        case bounty(String, gold: Double)
        case feat(String, step: Int)
        /// Someone answered the lantern, by their id in the cast.
        case recruit(String)
        /// Someone caught up with the company in the training yard, by their id in the cast.
        case trained(String, level: Int)
        /// A goal of a bestiary page reached.
        case page(String, goal: Int)
        case age(Int, embers: Int)
        case founded
    }

    var id: Int
    var date: Date
    var floor: Int
    var age: Int
    var kind: Kind
}
