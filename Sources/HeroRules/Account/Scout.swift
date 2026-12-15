import Foundation

/// When a stage holds, the steward tries other teams of the player's own heroes on it, with the same foes and fixed dice, and
/// keeps the best as a proposal. The player takes it in one press; left alone a day, the steward takes it itself.
extension Play {
    /// How many dice each candidate team is tried with.
    static let scoutTries = 3
    /// A proposal waits this long for the player before the steward takes it.
    static let proposalWait: TimeInterval = 86_400

    /// The venue a wall stands in front of.
    public func venue(of wall: Wall) -> Venue? {
        switch wall.key {
        case "campaign": StageID.all.indices.contains(wall.stage) ? .campaign(StageID.all[wall.stage]) : nil
        case "tower": .tower(wall.stage)
        case let key where key.hasPrefix("dungeon."): Dungeon(rawValue: String(key.dropFirst(8))).map { .dungeon($0, stage: wall.stage) }
        case let key where key.hasPrefix("trial."): .trial(String(key.dropFirst(6)), stage: wall.stage)
        default: nil
        }
    }

    /// Heroes whose kit puts this effect on foes, or does this to allies: the answer to a cause.
    static func answers(_ cause: Cause, _ data: HeroData) -> Bool {
        let actions = data.skills.flatMap(\.actions)
        func applies(_ kinds: Set<EffectKind>) -> Bool { actions.contains { if case .apply(let k, _, _, _, _) = $0 { kinds.contains(k) } else { false } } }
        switch cause {
        case .outhealed: return applies([.healReduction])
        case .outlasted: return applies([.shield, .blockDamage, .unkillable, .attackDown, .regeneration]) || actions.contains { if case .heal = $0 { true } else if case .revive = $0 { true } else { false } }
        case .timedOut: return applies([.defenseDown, .poison, .burn, .weaken])
        case .outpaced: return applies([.speedUp, .speedDown, .stun, .freeze]) || actions.contains { if case .meter = $0 { true } else { false } }
        case .resisted: return applies([.accuracyUp])
        case .warded: return data.skills.contains { $0.actions.contains { if case .hit(_, _, _, let hits) = $0 { hits >= 2 } else { false } } }
            || applies([.speedDown, .stun, .freeze]) || actions.contains { if case .meter(_, let delta, _) = $0 { delta < 0 } else { false } }
        case .seats: return false
        }
    }

    /// Tries teams on a held wall and keeps the best one that beats the current team, at most every six hours.
    public mutating func scout(_ key: String) {
        guard var wall = account.walls[key], wall.isHeld, let venue = venue(of: wall) else { return }
        if let at = wall.scouted, now.timeIntervalSince(at) < 6 * 3600 { return }
        let team = account.team(venue)
        guard !team.isEmpty else { return }
        let allowed = account.heroes.filter { hero in
            if case .trial(let faction, _) = venue { return hero.data.faction == faction }
            return true
        }
        let inTeam = Set(team.map(\.id))
        func power(_ hero: Hero) -> Double { Sheet(hero, gear: account.gear(of: hero)).power }
        let bench = allowed.filter { !inTeam.contains($0.id) }.sorted { (power($0), $0.id) > (power($1), $1.id) }
        // The strongest few, and whoever answers the cause.
        var candidates = Array(bench.prefix(5))
        for hero in bench where !candidates.contains(where: { $0.id == hero.id }) && wall.causes.contains(where: { Play.answers($0, hero.data) }) { candidates.append(hero) }
        candidates = Array(candidates.prefix(8))
        var teams: [[Hero]] = []
        if team.count < venue.seats { for hero in candidates { teams.append(team + [hero]) } }
        for hero in candidates { for k in team.indices { var t = team; t[k] = hero; teams.append(t) } }
        var dice = Dice(account.seed, UInt64(wall.stage), 0x5C0)
        let seeds = (0..<Play.scoutTries).map { _ in dice.next() }
        func wins(_ t: [Hero]) -> Int { seeds.filter { Battle.run(setup(venue, team: t, seed: $0), recording: false).won }.count }
        let now = wins(team)
        var best: (team: [Hero], wins: Int, power: Double)?
        for t in teams {
            let w = wins(t)
            guard w > now else { continue }
            let p = t.map(power).reduce(0, +)
            if best.map({ (w, p) > ($0.wins, $0.power) }) ?? true { best = (t, w, p) }
            if w == Play.scoutTries, best?.wins == Play.scoutTries { break }
        }
        wall.scouted = self.now
        if let best, best.wins * 3 >= Play.scoutTries * 2 {
            if wall.proposal != best.team.map(\.id) { wall.proposedAt = self.now }
            wall.proposal = best.team.map(\.id)
            wall.proposalWins = best.wins
            wall.proposalTries = Play.scoutTries
        } else {
            wall.proposal = nil
        }
        account.walls[key] = wall
    }

    /// The player takes the team proposed in front of a wall.
    public mutating func adopt(_ key: String) {
        guard var wall = account.walls[key], let proposal = wall.proposal, let venue = venue(of: wall) else { return }
        account.teams[venue.team] = proposal
        account.pins[venue.team] = proposal
        account.pinnedFor[venue.team] = key
        wall.proposal = nil
        wall.scouted = nil
        account.walls[key] = wall
        log(.adopted(key, proposal))
    }

    /// A proposal left alone a day is taken by the steward: nothing waits forever on the player.
    mutating func adoptOverdue() {
        for key in account.walls.keys.sorted() {
            guard let wall = account.walls[key], wall.proposal != nil, let at = wall.proposedAt, now.timeIntervalSince(at) >= Play.proposalWait else { continue }
            adopt(key)
        }
    }
}
