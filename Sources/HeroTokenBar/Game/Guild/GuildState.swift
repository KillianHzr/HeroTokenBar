import Foundation

/// Which way the company takes at a fork when the player has not said.
enum Stance: String, Codable, CaseIterable, Sendable {
    case careful, steady, bold

    var name: Phrase {
        switch self {
        case .careful: Phrase("The safest", "Le plus sûr")
        case .steady: Phrase("Balanced", "Équilibré")
        case .bold: Phrase("The richest", "Le plus riche")
        }
    }
}

/// What is left to the steward, who decides what the player has not decided in time.
struct Steward: Codable, Sendable, Equatable {
    var stance = Stance.steady
    /// Settles talents, relics and flames left waiting this many hours; zero settles at once.
    var decides = true
    var patience = 12.0
    var equips = true
    /// Finds of this rarity or less that help nobody are salvaged on the spot.
    var salvages: Rarity? = .fine
    /// Picks the company again at each camp, until the player picks it.
    var composes = true
}

struct OwnedRelic: Codable, Sendable, Equatable {
    var rank = 1
    var copies = 0
}

/// Three things to choose one from.
struct RelicOffer: Codable, Sendable, Equatable, Identifiable {
    var id: String
    var options: [String]
    var since: Date
}

/// The gold and essence gained since the last camp: theirs to spend already, but a defeat takes a share back.
struct Haul: Codable, Sendable, Equatable {
    var gold = 0.0
    var essence = 0.0
}

/// The next fork: the ways on offer and the one chosen, if any.
struct Fork: Codable, Sendable, Equatable {
    var floor: Int
    var options: [String]
    var choice: String?
}

struct DelveState: Codable, Sendable, Equatable {
    var floor = 1
    /// The room being walked to, from 0.
    var room = 0
    /// Tokens put into it, out of its cost.
    var tokens = 0
    var cost = 0
    /// Where the company comes back to: the top of the layer, then its bivouac.
    var camp = 1
    /// The deepest floor reached in this age.
    var record = 1
    /// Times the company left a camp: what makes the same floor different each time.
    var attempt = 0
    var route: String?
    var fork: Fork?
    /// Blessings until the next camp, and those on offer.
    var boons: [String] = []
    var boonOffer: [String] = []
    var flasks = 3
    var haul = Haul()
    /// Defeats in this layer: what feeds the company's revenge.
    var setbacks = 0
}

struct RiftRun: Codable, Sendable, Equatable {
    var step = 0
    var tokens = 0
    var cost = 0
    var start: Double
    var vitality: [String: Double] = [:]
}

/// The week's rift: the same for everyone, one try a day.
struct RiftState: Codable, Sendable, Equatable {
    var week = ""
    var best = 0
    /// Rewards already given this week, as the step they were for.
    var rewarded = 0
    var lastTry = ""
    var run: RiftRun?
    var bestEver = 0
}

struct Tally: Codable, Sendable, Equatable {
    var counts: [String: Double] = [:]
    /// Steps already rewarded, by feat.
    var feats: [String: Int] = [:]
    var kills: [String: Int] = [:]
    var firstMet: [String: Date] = [:]
    /// Strange specimens slain, by monster.
    var strange: [String: Int] = [:]
    /// The rarer variants slain, by `Variant.key`.
    var variants: [String: Int] = [:]
    /// The bestiary's goals reached (`Bestiary.key`).
    var pages: Set<String> = []
    var uniques: Set<String> = []
    var classes: Set<String> = []
    var sinceLegendary = 0

    subscript(_ key: String) -> Double {
        get { counts[key] ?? 0 }
        set { counts[key] = newValue }
    }

    /// Keeps the highest.
    mutating func raise(_ key: String, to value: Double) { if value > self[key] { self[key] = value } }
}

/// Everything the guild is. A value: the engine changes a copy, the store keeps the result.
struct GuildState: Codable, Sendable, Equatable {
    /// What this save is made of. The first ones knew other heroes: they are set aside, not read.
    var version = GuildState.format
    var name = ""
    var seed: UInt64 = 0
    var founded = Date(timeIntervalSinceReferenceDate: 0)
    var heroes: [Hero] = []
    /// Up to four, in marching order.
    var company: [String] = []
    /// Those in the training yard, the first who came first.
    var training: [String] = []
    var stash: [Item] = []
    var gold = 0.0
    var essence = 0.0
    var crests = 0
    var flames: [String: Int] = [:]
    var calls = CallState()
    var relics: [String: OwnedRelic] = [:]
    var carried: [String] = []
    var relicOffers: [RelicOffer] = []
    var hall: [String: Int] = [:]
    var embers = 0
    var sky: [String: Int] = [:]
    var age = 1
    var bestEver = 1
    var delve = DelveState()
    var rift = RiftState()
    var hunt: HuntRun?
    var board = BountyBoard()
    var tally = Tally()
    var journal: [LogEntry] = []
    var nextEntry = 0
    var nextID = 0
    var steward = Steward()
    /// When each open choice began to wait.
    var waiting: [String: Date] = [:]
    /// Tokens a usual day burns, which sets how far a token goes.
    var pace = Pace.reference

    static let companySize = 4
    static let format = 3
    /// The first one whose heroes are still those of today.
    static let oldest = 2

    // MARK: Looking things up

    func hero(_ id: String) -> Hero? { heroes.first { $0.id == id } }
    func index(_ id: String) -> Int? { heroes.firstIndex { $0.id == id } }
    var marching: [Hero] { company.compactMap(hero) }
    var resting: [Hero] { heroes.filter { !company.contains($0.id) } }

    func level(_ building: Building) -> Int { hall[building.rawValue] ?? 0 }
    func rank(_ star: Constellation) -> Int { sky[star.rawValue] ?? 0 }
    func count(_ grade: Flame) -> Int { flames[grade.rawValue] ?? 0 }
    var flameTotal: Int { flames.values.reduce(0, +) }

    var stashSize: Int { Hall.stashSize(level(.vault)) }
    var relicSlots: Int { Hall.relicSlots(level(.reliquary)) }

    var biome: Biome { Biome.at(floor: delve.floor) }
    /// The floor whose boss ends the stretch.
    var bossFloor: Int { DelveRules.bossFloor(after: delve.floor) }

    mutating func makeID(_ prefix: String) -> String {
        nextID += 1
        return "\(prefix)\(nextID)"
    }

    mutating func log(_ kind: LogEntry.Kind, at date: Date) {
        journal.append(LogEntry(id: nextEntry, date: date, floor: delve.floor, age: age, kind: kind))
        nextEntry += 1
        if journal.count > GuildState.journalLength { journal.removeFirst(journal.count - GuildState.journalLength) }
    }

    static let journalLength = 150

    // MARK: What the company shares

    /// Perks that hang over the company in the descent, whoever marches. `date`: the week's omens.
    func sharedPerks(at date: Date, inRift: Bool = false) -> [Perk] {
        var out: [Perk] = []
        let strength = Hall.relicFactor(level(.reliquary))
        for id in carried.prefix(relicSlots) {
            guard let relic = Relic.byID[id], let owned = relics[id] else { continue }
            out += relic.perks(rank: owned.rank).map { $0.scaled(strength) }
        }
        for building in Building.allCases { out += building.perks(level: level(building)) }
        for star in Constellation.allCases { out += star.perks(rank: rank(star)) }
        out += Bestiary.perks(tally)
        out += Campaign.trophies(bestEver: bestEver)
        for omen in Omen.pair(week: Omen.week(of: date)) { out += omen.perks }
        if inRift {
            out += Rift.twists(week: Omen.week(of: date))
        } else {
            let faith = Hall.boonFactor(level(.chapel))
            for id in delve.boons { out += (Boon.byID[id]?.perks ?? []).map { $0.scaled(faith) } }
            if let route = delve.route.flatMap({ Route.byID[$0] }) { out += route.perks }
            out += Campaign.revenge(setbacks: delve.setbacks)
        }
        return out
    }
}

/// How far a token goes. A heavy day walks further than a light one, but not in proportion: whatever the tools and the
/// plan, a working day is worth a good stretch of the descent.
enum Pace {
    static let reference = 300_000_000.0
    /// What a room costs at the reference pace: about a hundred rooms a day.
    static let room = 3_000_000.0
    static let exponent = 0.65
    static let floor = 1_000_000.0

    static func roomCost(pace: Double, crossed: Double, wick: Int) -> Int {
        let usual = room * pow(max(floor, pace) / reference, exponent)
        // The first rooms go by quickly: a new guild should see its first chest before lunch.
        let newcomer = min(1, 0.1 + 0.9 * crossed / 160)
        return max(1000, Int(usual * newcomer * (1 - 0.02 * Double(min(15, wick)))))
    }
}
