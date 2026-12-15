import Foundation

/// Where a battle is fought.
public enum Venue: Sendable, Hashable, Codable {
    case campaign(StageID)
    case dungeon(Dungeon, stage: Int)
    case colossus(Colossus.Level)
    case tower(Int)
    case trial(String, stage: Int)
    case arena(Rival)

    /// The team saved for it.
    public var team: String {
        switch self {
        case .campaign: "campaign"
        case .dungeon(let d, _): d.keep != nil ? "keep" : "dungeon.\(d.rawValue)"
        case .colossus: "colossus"
        case .tower: "tower"
        case .trial(let f, _): "trial.\(f)"
        case .arena: "arena"
        }
    }

    public var place: Lead.Place {
        switch self {
        case .campaign: .campaign
        case .dungeon: .dungeons
        case .colossus: .colossus
        case .tower: .tower
        case .trial: .trials
        case .arena: .arena
        }
    }

    /// How many heroes may go: four in the campaign and the arena, five elsewhere.
    public var seats: Int {
        switch self {
        case .campaign, .arena: 4
        default: 5
        }
    }

    public var energy: Int {
        switch self {
        case .campaign(let id): Campaign.energy(id)
        case .dungeon(let d, let stage): d.energy(stage)
        default: 0
        }
    }

    public var key: KeyKind? {
        switch self {
        case .colossus: .colossus
        case .tower: .tower
        case .trial: .trial
        case .arena: .arena
        default: nil
        }
    }
}

/// One line of what happened, kept for the journal and the notifications.
public struct Entry: Sendable, Hashable, Codable, Identifiable {
    public enum Kind: Sendable, Hashable, Codable {
        case battle(venue: String, won: Bool, stars: Int)
        case summoned(String, ShardKind)
        case ranked(String, stars: Int)
        case ascended(String, step: Int)
        case leveled(String, level: Int)
        case gear(Rarity, stars: Int)
        case stage(String)
        case league(Int)
        case chest(Int, level: Int)
        case mission(String)
        case fused(String)
        case quest(String)
        /// A team taken in front of a wall (its venue key and heroes), by the player or after a day by the steward.
        case adopted(String, [String])
    }

    public var id: Int
    public var date: Date
    public var kind: Kind

    public init(id: Int, date: Date, kind: Kind) {
        self.id = id
        self.date = date
        self.kind = kind
    }
}

/// Everything a player has, saved together.
public struct Account: Sendable, Hashable, Codable {
    public static let format = 4

    public var format = Account.format
    public var name = ""
    public var founded = Date(timeIntervalSinceReferenceDate: 0)
    public var seed: UInt64 = 0
    public var heroes: [Hero] = []
    public var pieces: [Piece] = []
    public var wallet = Wallet()
    public var nextID = 1
    /// Energy to spend, from tokens.
    public var energy = 0.0
    /// Tokens kept over until they make a whole unit of energy.
    public var spare = 0.0
    /// When each key kind was last refilled.
    public var keysAt: [String: Date] = [:]

    /// Best stars won on each stage, by `StageID.order`.
    public var campaign: [Int: Int] = [:]
    /// The best stage won in each dungeon.
    public var dungeons: [String: Int] = [:]
    public var tower = 0
    public var towerMonth = 0
    public var trials: [String: Int] = [:]
    public var arena = ArenaState()
    /// The best damage on each level of the colossus.
    public var colossus: [Int: Double] = [:]

    /// Teams by venue, leader first.
    public var teams: [String: [String]] = [:]
    public var programme = Programme()
    public var quests = QuestBook()
    public var missions: [String] = []
    public var calendar = Calendar28()
    public var event = EventState()
    public var market = MarketState()
    /// Every hero ever owned, by roster id.
    public var index: [String] = []
    /// Hall levels, by "affinity.stat".
    public var hall: [String: Int] = [:]
    /// Summons since the last hero of each rarity, by shard kind.
    public var counters: [String: Int] = [:]
    /// Everything counted, for missions, quests and the statistics.
    public var tally: [String: Double] = [:]
    public var journal: [Entry] = []
    public var nextEntry = 0
    /// When each reward became claimable: the steward claims it after the programme's delay.
    public var readySince: [String: Date] = [:]
    /// When a floor or a stage was last lost, so that the steward waits before trying again.
    public var lastLoss: [String: Date] = [:]
    /// Where the team keeps losing the next stage, by venue key (`Wall.key`).
    public var walls: [String: Wall] = [:]
    /// Whom the steward builds first: up to three heroes, the player's main choice.
    public var focus: [String] = []
    /// Heroes kept in a team whatever their power, by team key: the player's, or a team taken in front of a wall.
    public var pins: [String: [String]] = [:]
    /// Pins that hold only until a wall falls: team key to wall key.
    public var pinnedFor: [String: String] = [:]
    /// When each venue last won a stage it had never won, by venue key (`Wall.key`).
    public var climbed: [String: Date] = [:]

    public init() {}

    public static let journalKept = 300

    public func hero(_ id: String) -> Hero? { heroes.first { $0.id == id } }
    public func piece(_ id: String) -> Piece? { pieces.first { $0.id == id } }
    public func gear(of hero: Hero) -> [Piece] { hero.gear.values.compactMap { piece($0) } }

    /// The furthest stage won, if any.
    public var furthest: StageID? {
        guard let best = campaign.keys.max() else { return nil }
        return StageID.all.first { $0.order == best }
    }

    /// The stage after the furthest, or the first.
    public var frontier: StageID { furthest?.next ?? (furthest == nil ? .first : furthest!) }

    public func team(_ venue: Venue) -> [Hero] { (teams[venue.team] ?? []).compactMap { hero($0) }.prefix(venue.seats).map { $0 } }
}

extension StageID {
    public static let all: [StageID] = Difficulty.allCases.flatMap { d in (1...Campaign.chapters).flatMap { c in (1...Campaign.stages).map { StageID(c, $0, d) } } }
}

public struct ArenaState: Sendable, Hashable, Codable {
    public var rating = Arena.start
    public var rivals: [Rival] = []
    public var wins = 0
    public var losses = 0
    /// The week the league counts for, "2026-50".
    public var week = ""
    public var bestLeague = 0
    public init() {}
}
