import Foundation

/// Why a battle was lost, read from what was recorded of it. The panel says it in a few words, with what would help.
public enum Cause: Sendable, Hashable, Codable {
    /// The team fell, at this turn.
    case outlasted(turn: Int)
    /// The time ran out with the foes keeping this share of their life.
    case timedOut(left: Double)
    /// The foes healed this share of the damage they took.
    case outhealed(share: Double)
    /// The foes acted this many times for each turn of the team.
    case outpaced(ratio: Double)
    /// This share of the team's debuffs was resisted.
    case resisted(share: Double)
    /// Fewer heroes may enter than there are seats.
    case seats(have: Int, need: Int)
    /// A guard that takes this many blows was rarely broken before the boss's turn.
    case warded(hits: Int)
}

/// The causes of a lost battle, the strongest first.
public enum Diagnosis {
    public static func of(_ setup: BattleSetup, _ outcome: BattleOutcome) -> [Cause] {
        guard !outcome.won else { return [] }
        let heroes = setup.heroes.count
        func isHero(_ i: Int) -> Bool { i >= 0 && i < heroes }
        var heroTurns = 0, foeTurns = 0, dealtToFoes = 0.0, healedFoes = 0.0, landed = 0, resisted = 0, fell = outcome.turns
        var fallen = 0, guardSize = 0, breaks = 0
        var turn = 0
        for beat in outcome.beats {
            switch beat.kind {
            case .turn:
                turn += 1
                if isHero(beat.actor) { heroTurns += 1 } else if beat.actor >= 0 { foeTurns += 1 }
            case .damage(let target, let amount, _, _) where !isHero(target): dealtToFoes += amount
            case .heal(let target, let amount) where !isHero(target): healedFoes += amount
            case .effect(let target, let kind, _) where isHero(beat.actor) && !isHero(target) && !kind.isBuff: landed += 1
            case .resisted(let target, _) where isHero(beat.actor) && !isHero(target): resisted += 1
            case .ward(let target, let left) where !isHero(target):
                guardSize = max(guardSize, left)
                if left == 0 { breaks += 1 }
            case .falls(let target) where isHero(target):
                fallen += 1
                if fallen == heroes { fell = turn }
            default: break
            }
        }
        var scored: [(Double, Cause)] = []
        let foesLeft = outcome.left.dropFirst(heroes)
        if outcome.turns >= setup.turnLimit {
            let left = foesLeft.isEmpty ? 0 : foesLeft.reduce(0, +) / Double(foesLeft.count)
            scored.append((3, .timedOut(left: left)))
        } else if fallen >= heroes {
            scored.append((3, .outlasted(turn: fell)))
        }
        if dealtToFoes > 0, healedFoes / dealtToFoes >= 0.25 { scored.append((2.5 + healedFoes / dealtToFoes, .outhealed(share: healedFoes / dealtToFoes))) }
        let foes = max(1, setup.waves.first?.count ?? 1)
        // Turns of each foe for each turn of each hero; a team that never acted was outpaced as much as the foes acted.
        let pace = heroTurns > 0 ? (Double(foeTurns) / Double(foes)) / (Double(heroTurns) / Double(heroes)) : Double(foeTurns) / Double(foes)
        if pace >= 1.3 { scored.append((1.5 + pace, .outpaced(ratio: pace))) }
        if landed + resisted >= 4, Double(resisted) / Double(landed + resisted) >= 0.5 {
            let share = Double(resisted) / Double(landed + resisted)
            scored.append((1.5 + share, .resisted(share: share)))
        }
        // A guard broken less than once every three of the foes' turns held the battle.
        if guardSize > 0, Double(breaks) < Double(max(1, foeTurns)) / 3 { scored.append((3.5, .warded(hits: guardSize))) }
        return scored.sorted { $0.0 > $1.0 }.map(\.1)
    }
}

/// A place where the team keeps losing the next stage: where, since when, how often, why, and a team that would pass it.
public struct Wall: Sendable, Hashable, Codable {
    /// The venue's key: "campaign", "dungeon.wyrm", "tower", "trial.sunguard".
    public var key: String
    /// The stage, floor or campaign order that holds.
    public var stage: Int
    public var since: Date
    public var last: Date
    public var tries: Int
    /// The team's power at the first loss: a wall only holds if power did not pass it.
    public var power: Double
    public var causes: [Cause]
    /// A team that won where this one lost, found by trying, and how many of its tries it won.
    public var proposal: [String]?
    public var proposalWins = 0
    public var proposalTries = 0
    public var proposedAt: Date?
    public var scouted: Date?

    public init(key: String, stage: Int, at date: Date, power: Double, causes: [Cause]) {
        self.key = key
        self.stage = stage
        since = date
        last = date
        tries = 1
        self.power = power
        self.causes = causes
    }

    /// Held: lost three times at least an hour apart. Before that it is only a defeat.
    public var isHeld: Bool { tries >= 3 && last.timeIntervalSince(since) >= 3600 }

    /// The key a venue's wall is kept under; nil for places without stages to pass (arena, colossus).
    public static func key(_ venue: Venue) -> String? {
        switch venue {
        case .campaign: "campaign"
        case .dungeon(let d, _): "dungeon.\(d.rawValue)"
        case .tower: "tower"
        case .trial(let faction, _): "trial.\(faction)"
        case .colossus, .arena: nil
        }
    }
}

/// What the account looked like when the player last closed the panel: the return report compares with it.
public struct Look: Sendable, Hashable, Codable {
    public var date: Date
    public var entry: Int
    public var gold: Double
    public var crystals: Double
    public var campaign: Int
    public var levels: Int
    public var fought: Double
    public var lost: Double
    public var earned: Double = 0

    public init(_ account: Account, at date: Date) {
        self.date = date
        entry = account.nextEntry - 1
        gold = account.wallet[.gold]
        crystals = account.wallet[.crystals]
        campaign = account.campaign.count
        levels = account.heroes.reduce(0) { $0 + $1.level }
        fought = account.tally["fought"] ?? 0
        lost = account.tally["lost"] ?? 0
        earned = account.tally["earned.gold"] ?? 0
    }
}

/// What happened since a look, already applied: there is nothing to collect.
public struct Report: Sendable, Hashable {
    public var since: Date
    public var fought: Int
    public var lost: Int
    public var stages: Int
    public var gold: Double
    public var crystals: Double
    public var levels: Int
    /// The one thing worth telling first.
    public var highlight: Entry?

    public var isEmpty: Bool { fought == 0 && levels == 0 && stages == 0 }

    public init(since look: Look, account: Account) {
        since = look.date
        fought = Int((account.tally["fought"] ?? 0) - look.fought)
        lost = Int((account.tally["lost"] ?? 0) - look.lost)
        stages = account.campaign.count - look.campaign
        // Gold won, not the balance: what the steward spends on gear and the hall is not a loss.
        gold = (account.tally["earned.gold"] ?? 0) - look.earned
        crystals = account.wallet[.crystals] - look.crystals
        levels = max(0, account.heroes.reduce(0) { $0 + $1.level } - look.levels)
        let fresh = account.journal.filter { $0.id > look.entry }
        highlight = fresh.max { (Report.weight($0.kind), $0.id) < (Report.weight($1.kind), $1.id) }.flatMap { Report.weight($0.kind) > 0 ? $0 : nil }
    }

    /// How much a line of the journal is worth telling first; 0 never.
    static func weight(_ kind: Entry.Kind) -> Int {
        switch kind {
        case .fused: 9
        case .ascended: 7
        case .ranked(_, let stars): stars >= 5 ? 8 : 4
        case .gear(let rarity, let stars): rarity >= .legendary || stars >= 6 ? 6 : 0
        case .league: 6
        case .stage(let label): label.hasSuffix("-\(Campaign.stages)") ? 5 : 2
        case .leveled(_, let level): level % 10 == 0 ? 3 : 1
        case .chest(let chest, _): chest >= 5 ? 3 : 0
        case .battle, .summoned, .mission, .quest, .adopted: 0
        }
    }
}

/// Where a venue stands, as the panel says it.
public enum VenueState: Sendable, Hashable {
    /// Won a new stage in the last six hours.
    case climbing
    /// Replays what is won, by the programme.
    case replaying
    /// The next stage holds (`Wall.isHeld`).
    case held
    /// Out of keys, or given no energy.
    case waiting
    /// Not open yet.
    case locked
}

extension Play {
    /// The state of a venue by its wall key ("campaign", "dungeon.wyrm", "tower", "trial.sunguard"), seen from its next stage.
    public func state(_ key: String, venue: Venue) -> VenueState {
        if !isOpen(venue) { return .locked }
        if account.walls[key]?.isHeld == true { return .held }
        if let keyKind = venue.key, account.wallet[.key(keyKind)] < 1 { return .waiting }
        if venue.key == nil {
            let use = key.hasPrefix("dungeon.") && Dungeon(rawValue: String(key.dropFirst(8)))?.keep != nil ? "keep" : key
            if (weekShares[use] ?? 0) <= 0 { return .waiting }
        }
        if let at = account.climbed[key], now.timeIntervalSince(at) < 6 * 3600 { return .climbing }
        return .replaying
    }
}

// MARK: Read with tolerance: a field added later has its default, never a failure (the save's rule).

extension Wall {
    enum CodingKeys: String, CodingKey { case key, stage, since, last, tries, power, causes, proposal, proposalWins, proposalTries, proposedAt, scouted }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        key = try c.decode(String.self, forKey: .key)
        stage = try c.decode(Int.self, forKey: .stage)
        since = try c.decodeIfPresent(Date.self, forKey: .since) ?? Date(timeIntervalSinceReferenceDate: 0)
        last = try c.decodeIfPresent(Date.self, forKey: .last) ?? since
        tries = try c.decodeIfPresent(Int.self, forKey: .tries) ?? 1
        power = try c.decodeIfPresent(Double.self, forKey: .power) ?? 0
        causes = (try? c.decodeIfPresent([Cause].self, forKey: .causes)) ?? []
        proposal = try c.decodeIfPresent([String].self, forKey: .proposal)
        proposalWins = try c.decodeIfPresent(Int.self, forKey: .proposalWins) ?? 0
        proposalTries = try c.decodeIfPresent(Int.self, forKey: .proposalTries) ?? 0
        proposedAt = try c.decodeIfPresent(Date.self, forKey: .proposedAt)
        scouted = try c.decodeIfPresent(Date.self, forKey: .scouted)
    }
}

extension Look {
    enum CodingKeys: String, CodingKey { case date, entry, gold, crystals, campaign, levels, fought, lost, earned }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        date = try c.decodeIfPresent(Date.self, forKey: .date) ?? Date(timeIntervalSinceReferenceDate: 0)
        entry = try c.decodeIfPresent(Int.self, forKey: .entry) ?? -1
        gold = try c.decodeIfPresent(Double.self, forKey: .gold) ?? 0
        crystals = try c.decodeIfPresent(Double.self, forKey: .crystals) ?? 0
        campaign = try c.decodeIfPresent(Int.self, forKey: .campaign) ?? 0
        levels = try c.decodeIfPresent(Int.self, forKey: .levels) ?? 0
        fought = try c.decodeIfPresent(Double.self, forKey: .fought) ?? 0
        lost = try c.decodeIfPresent(Double.self, forKey: .lost) ?? 0
        earned = try c.decodeIfPresent(Double.self, forKey: .earned) ?? 0
    }
}
