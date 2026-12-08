import Foundation

/// Something worth telling the player about.
enum Notice: Sendable, Equatable {
    case fork, boss(String), bossBeaten(String), defeat(floor: Int, camp: Int)
    case find(Item), relicOffer, flame(Flame), talent(String), trained(String), feat(String), bounties, riftEnd(step: Int, isBest: Bool)
    case rareMonster(String), variant(String, Variant), page(Biome, Bestiary.Goal), huntEnd(Biome, finished: Bool)
}

/// A battle as it was set up: played again, it goes exactly the same way.
struct BattleRecord: Sendable, Identifiable {
    let id: Int
    let setup: BattleSetup
    let report: RoomReport
    let floor: Int
}

/// The company walking on: takes tokens, crosses rooms, and changes the guild accordingly. A pure machine: the same
/// guild and the same tokens always give the same descent.
struct Delver {
    var state: GuildState
    let now: Date
    /// A rehearsal estimates odds: nothing is told, nothing is written down.
    let isRehearsal: Bool
    private(set) var rooms: [RoomReport] = []
    var battles: [BattleRecord] = []
    var notices: [Notice] = []
    /// What ended the last stretch, for the rehearsals.
    var arrivals = 0
    var defeats = 0

    static let battlesKept = 8

    init(_ state: GuildState, now: Date, isRehearsal: Bool = false) {
        self.state = state
        self.now = now
        self.isRehearsal = isRehearsal
    }

    // MARK: Tokens

    /// Puts tokens in the lantern. Every room paid for is crossed. `limit`: at most this many rooms, the rest of the
    /// tokens returned, so that a long absence is caught up in slices.
    mutating func feed(_ tokens: Int, limit: Int = .max) -> Int {
        guard tokens > 0, !state.company.isEmpty else { return 0 }
        var left = tokens, crossed = 0
        if !isRehearsal { state.tally["tokens"] += Double(tokens) }
        prepare()
        while left > 0, crossed < limit {
            if state.rift.run != nil {
                let need = max(1, state.rift.run!.cost - state.rift.run!.tokens)
                let used = min(need, left)
                state.rift.run!.tokens += used
                left -= used
                guard used == need else { break }
                state.rift.run!.tokens = 0
                crossRiftRoom()
            } else if state.hunt != nil {
                let need = max(1, state.hunt!.cost - state.hunt!.tokens)
                let used = min(need, left)
                state.hunt!.tokens += used
                left -= used
                guard used == need else { break }
                state.hunt!.tokens = 0
                crossHuntRoom()
            } else {
                let need = max(1, state.delve.cost - state.delve.tokens)
                let used = min(need, left)
                state.delve.tokens += used
                left -= used
                guard used == need else { break }
                state.delve.tokens = 0
                crossRoom()
            }
            crossed += 1
        }
        if !isRehearsal, left > 0 { state.tally["tokens"] -= Double(left) }
        return left
    }

    /// Everything that must be in place before a step: the day's board, the week's rift, a price for the room.
    mutating func prepare() {
        if !isRehearsal {
            let day = Delver.day(now)
            if state.board.day != day {
                state.board = BountyBoard.draw(day: day, seed: state.seed, floor: state.delve.floor, biome: state.biome)
            }
            let week = Omen.week(of: now)
            if state.rift.week != week, state.rift.run == nil {
                state.rift.week = week
                state.rift.best = 0
                state.rift.rewarded = 0
            }
            settleChoices()
        }
        if state.delve.fork == nil { state.delve.fork = drawFork(at: stretchStart(state.delve.floor) + Route.length) }
        price()
    }

    static func day(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    mutating func price() {
        let cost = Pace.roomCost(pace: state.pace, crossed: state.tally["rooms"], wick: state.rank(.wick))
        if state.delve.cost == 0 { state.delve.cost = cost }
        if state.rift.run != nil, state.rift.run!.cost == 0 { state.rift.run!.cost = cost }
        if state.hunt != nil, state.hunt!.cost == 0 { state.hunt!.cost = cost }
    }

    // MARK: Rooms, floors, camps

    func dice(_ purpose: UInt64, room: Int? = nil) -> Dice {
        // A hunt draws from the rooms crossed so far, which never come twice.
        if state.hunt != nil { return Dice(state.seed, 0x4A17, UInt64(state.tally["rooms"]), purpose) }
        return Dice(state.seed, UInt64(state.age), UInt64(state.delve.floor), UInt64(room ?? state.delve.room), UInt64(state.delve.attempt), purpose)
    }

    /// What the room ahead holds.
    var roomAhead: RoomKind { Delver.roomKind(state, floor: state.delve.floor, room: state.delve.room) }

    static func roomKind(_ state: GuildState, floor: Int, room: Int) -> RoomKind {
        if room == DelveRules.rooms - 1 {
            if floor % Biome.floors == 0 { return .boss }
            if floor % Biome.floors == 5 { return .guardian }
        }
        var dice = Dice(state.seed, UInt64(state.age), UInt64(floor), UInt64(room), UInt64(state.delve.attempt), 1)
        let route = state.delve.route.flatMap { Route.byID[$0] }
        let kind = dice.weighted(RoomKind.weights.map { ($0.0, $0.1 * (route?.rooms[$0.0] ?? 1)) })
        // Rivals and champions leave beginners alone.
        if floor < 4, kind == .elite || kind == .rivals { return .fight }
        return kind
    }

    private mutating func crossRoom() {
        let kind = roomAhead
        let report = resolve(kind)
        finish(report)
        guard report.won else {
            carryBack()
            return
        }
        state.delve.cost = 0
        state.delve.room += 1
        if state.delve.room >= DelveRules.rooms { descend() }
        settleBlessing()
        price()
        announce()
    }

    /// Everything a crossed room counts for.
    mutating func finish(_ report: RoomReport) {
        guard !isRehearsal else { return }
        rooms.append(report)
        state.tally["rooms"] += 1
        progress(.rooms, by: 1)
        if !report.foes.isEmpty || report.rivals != nil { state.tally["fights"] += 1 }
        state.log(.room(report), at: now)
        for item in report.gains.items where item.rarity >= .legendary { notices.append(.find(item)) }
        checkFeats()
    }

    private func stretchStart(_ floor: Int) -> Int { (floor - 1) / Route.length * Route.length + 1 }

    /// Down one floor, or more by a shortcut; a new stretch takes the way chosen, a tenth floor behind is a new camp.
    private mutating func descend() {
        state.delve.room = 0
        state.delve.floor += 1
        if !isRehearsal { progress(.floors, by: 1) }
        if (state.delve.floor - 1) % Biome.floors == 0 { pitchCamp() } else if (state.delve.floor - 1) % Biome.floors == Campaign.bivouac, Waypoint(floor: state.delve.floor).campaign == 1 { pitchBivouac() }
        if (state.delve.floor - 1) % Route.length == 0 { takeRoute() }
        noteDepth()
    }

    private mutating func noteDepth() {
        let floor = state.delve.floor
        state.delve.record = max(state.delve.record, floor)
        state.bestEver = max(state.bestEver, floor)
        for i in state.heroes.indices where state.company.contains(state.heroes[i].id) { state.heroes[i].deepest = max(state.heroes[i].deepest, floor) }
        state.tally.raise("depth", to: Double(floor))
    }

    private mutating func pitchCamp() {
        state.delve.camp = state.delve.floor
        state.delve.setbacks = 0
        arrivals += 1
        state.delve.haul = Haul()
        if !isRehearsal { state.log(.camp(floor: state.delve.floor), at: now) }
        rest()
    }

    /// Halfway through a layer, behind its guardian: everyone is healed, and the way back is shorter. The blessings last.
    private mutating func pitchBivouac() {
        state.delve.camp = state.delve.floor
        state.delve.haul = Haul()
        for i in state.heroes.indices { state.heroes[i].vitality = 1 }
        state.delve.flasks = Company(state, at: now).flasks
        if !isRehearsal { state.log(.camp(floor: state.delve.floor), at: now) }
    }

    /// A night at the camp: everyone back on their feet, flasks filled, a blessing to choose.
    mutating func rest() {
        for i in state.heroes.indices { state.heroes[i].vitality = 1 }
        state.delve.attempt += 1
        state.delve.boons = []
        if !isRehearsal, state.steward.composes || state.company.count < min(GuildState.companySize, state.heroes.count) { compose() }
        state.delve.flasks = Company(state, at: now).flasks
        var dice = dice(2)
        state.delve.boonOffer = dice.sample(Boon.all, Hall.boonChoices(state.level(.chapel))).map(\.id)
    }

    // MARK: Ways

    func drawFork(at floor: Int) -> Fork {
        var dice = Dice(state.seed, UInt64(state.age), UInt64(floor), UInt64(state.delve.attempt), 3)
        let options = dice.sample(Route.all.filter { $0.id != state.delve.route }, Hall.routeChoices(state.level(.watchtower)))
        return Fork(floor: floor, options: options.map(\.id))
    }

    private mutating func takeRoute() {
        let fork = state.delve.fork?.floor == state.delve.floor ? state.delve.fork! : drawFork(at: state.delve.floor)
        let choice = fork.choice ?? StewardMind.route(fork.options, stance: state.steward.stance, vigor: vigor)
        state.delve.route = choice
        if !isRehearsal { state.log(.route(choice), at: now) }
        if let route = Route.byID[choice], route.shortcut > 0 { state.delve.floor += route.shortcut }
        state.delve.fork = drawFork(at: stretchStart(state.delve.floor) + Route.length)
        if !isRehearsal { notices.append(.fork) }
    }

    /// The company's health, 0 to 1.
    var vigor: Double {
        let heroes = state.marching
        return heroes.isEmpty ? 0 : heroes.reduce(0) { $0 + $1.vitality } / Double(heroes.count)
    }

    /// The blessing is chosen before the second floor, by the steward if nobody did.
    private mutating func settleBlessing() {
        guard !state.delve.boonOffer.isEmpty, state.steward.decides || isRehearsal, state.delve.floor > state.delve.camp else { return }
        let choice = StewardMind.boon(state.delve.boonOffer, for: state)
        bless(choice)
        if !isRehearsal { state.log(.boon(choice), at: now) }
    }

    mutating func bless(_ boon: String) {
        let before = Company(state, at: now).flasks
        state.delve.boons.append(boon)
        state.delve.boonOffer = []
        state.delve.flasks += max(0, Company(state, at: now).flasks - before)
    }

    // MARK: Being carried back

    private mutating func carryBack() {
        defeats += 1
        // What was already spent cannot be lost.
        let lost = min(state.gold, (state.delve.haul.gold * DelveRules.defeatLoss).rounded())
        state.gold -= lost
        state.essence -= min(state.essence, (state.delve.haul.essence * DelveRules.defeatLoss).rounded())
        state.delve.haul = Haul()
        let fell = state.delve.floor
        // What is won on the map stays won: the company comes back angrier instead.
        state.delve.setbacks += 1
        if !isRehearsal {
            state.tally["wipes"] += 1
            state.log(.defeat(camp: state.delve.camp, lost: lost), at: now)
            notices.append(.defeat(floor: fell, camp: state.delve.camp))
            checkFeats()
        }
        state.delve.floor = state.delve.camp
        startOver()
    }

    private mutating func startOver() {
        state.delve.room = 0
        state.delve.cost = 0
        state.delve.tokens = 0
        rest()
        state.delve.fork = nil
        takeRoute()
        price()
    }

    /// Tells what comes next while there is still time to decide.
    private mutating func announce() {
        guard !isRehearsal, state.delve.floor % Biome.floors == 0, state.delve.room == 0 else { return }
        notices.append(.boss(bossAhead.id))
    }

    /// The boss that ends this stretch of ten floors.
    var bossAhead: Monster { Delver.boss(state) }

    static func boss(_ state: GuildState) -> Monster { boss(state, after: state.delve.floor) }

    /// The boss that holds the region of a floor, in this age.
    static func boss(_ state: GuildState, after floor: Int) -> Monster {
        let floor = DelveRules.bossFloor(after: floor)
        let bosses = Biome.at(floor: floor).data.bosses
        // The same until it is beaten.
        var dice = Dice(state.seed, UInt64(state.age), UInt64(floor), 4)
        return dice.pick(bosses)
    }
}
