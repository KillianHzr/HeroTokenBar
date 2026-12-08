import XCTest
@testable import HeroTokenBar

final class DelveTests: XCTestCase {
    private let now = Sample.now

    func testTokensAreNeitherLostNorMade() {
        var delver = Delver(Sample.guild(), now: now)
        delver.prepare()
        let cost = delver.state.delve.cost
        XCTAssertEqual(delver.feed(cost - 1), 0)
        XCTAssertEqual(delver.state.delve.tokens, cost - 1)
        XCTAssertEqual(delver.state.tally["rooms"], 0)
        XCTAssertEqual(delver.feed(1), 0)
        XCTAssertEqual(delver.state.tally["rooms"], 1)
        XCTAssertEqual(delver.state.delve.tokens, 0)
        // Cut short by the limit, the rest comes back.
        let left = delver.feed(50_000_000, limit: 3)
        XCTAssertGreaterThan(left, 0)
        XCTAssertEqual(delver.state.tally["rooms"], 4)
        XCTAssertEqual(delver.state.tally["tokens"], Double(cost + 50_000_000 - left), accuracy: 1)
    }

    func testTheSameTokensWalkTheSameDescent() {
        let one = Sample.walk(Sample.guild(), rooms: 80), two = Sample.walk(Sample.guild(), rooms: 80)
        XCTAssertEqual(one, two)
        XCTAssertNotEqual(one.journal, Sample.walk(Sample.guild(seed: 8), rooms: 80).journal)
    }

    func testOneBigSumOrManySmallOnes() {
        // The steward waits, so that only the tokens matter.
        var start = Sample.guild()
        start.steward.decides = false
        var whole = Delver(start, now: now), slices = Delver(start, now: now)
        _ = whole.feed(9_000_000)
        for _ in 0..<90 { _ = slices.feed(100_000) }
        XCTAssertEqual(whole.state.delve, slices.state.delve)
        XCTAssertEqual(whole.state.journal, slices.state.journal)
    }

    func testANewGuildGetsSomewhereOnItsFirstDay() {
        for founders in Founders.all.indices {
            let state = Sample.walk(Sample.guild(founders), rooms: 100)
            XCTAssertGreaterThanOrEqual(state.bestEver, 12, Founders.all[founders].id)
            XCTAssertEqual(state.company.count, 4)
            XCTAssertGreaterThan(state.tally["items"], 5)
        }
    }

    func testTheDescentSlowsButNeverEnds() {
        var state = Sample.guild()
        var depths: [Int] = []
        for week in 1...4 {
            state = Sample.walk(state, rooms: 500, from: now.addingTimeInterval(Double(week) * 604_800))
            depths.append(state.bestEver)
        }
        XCTAssertGreaterThan(depths[3], depths[0], "still going down after a month: \(depths)")
        XCTAssertLessThan(depths[3], 400, "a month must not swallow the whole game: \(depths)")
        XCTAssertLessThan(depths[3] - depths[2], depths[0], "each week digs less than the first: \(depths)")
    }

    func testABossWaitsOnEveryTenthFloorAndAGuardianHalfway() {
        let state = Sample.guild()
        XCTAssertEqual(Delver.roomKind(state, floor: 10, room: DelveRules.rooms - 1), .boss)
        XCTAssertEqual(Delver.roomKind(state, floor: 20, room: DelveRules.rooms - 1), .boss)
        XCTAssertEqual(Delver.roomKind(state, floor: 15, room: DelveRules.rooms - 1), .guardian)
        for room in 0..<DelveRules.rooms - 1 { XCTAssertFalse([.boss, .guardian].contains(Delver.roomKind(state, floor: 10, room: room))) }
    }

    /// A company sure to lose.
    private func doomed(floor: Int, camp: Int) -> GuildState {
        var state = Sample.guild()
        state.steward.stance = .bold
        state.steward.composes = false
        state.steward.equips = false
        state.delve.floor = floor
        state.delve.camp = camp
        state.delve.record = floor
        state.delve.fork = nil
        state.delve.haul = Haul(gold: 1000, essence: 100)
        state.gold += 1000
        state.essence += 100
        state.gold = 0
        state.essence = 0
        return state
    }

    func testADefeatCostsAShareOfTheHaulAndNothingElse() {
        var state = doomed(floor: 95, camp: 91)
        let gear = state.heroes.map(\.gear)
        let before = state.gold
        for _ in 0..<40 where state.tally["wipes"] == 0 { state = Sample.walk(state, rooms: 1) }
        XCTAssertEqual(state.tally["wipes"], 1)
        XCTAssertEqual(state.delve.floor, 91)
        XCTAssertGreaterThanOrEqual(state.gold, before - 1000 * DelveRules.defeatLoss)
        XCTAssertEqual(state.delve.haul, Haul())
        XCTAssertTrue(state.heroes.allSatisfy { $0.vitality == 1 })
        XCTAssertEqual(Array(state.heroes.prefix(2).map(\.gear)), gear)
        XCTAssertEqual(state.delve.record, 95, "what was reached stays reached")
    }

    /// Gold found can be spent at once, and what was spent cannot be lost.
    func testGoldIsTheirsAsSoonAsItIsFound() {
        let start = Sample.guild(), after = Sample.walk(start, rooms: 12)
        XCTAssertGreaterThan(after.gold, start.gold)
        var state = doomed(floor: 95, camp: 91)
        state.gold = 0
        state.essence = 0
        for _ in 0..<40 where state.tally["wipes"] == 0 { state = Sample.walk(state, rooms: 1) }
        XCTAssertGreaterThanOrEqual(state.gold, 0)
        XCTAssertGreaterThanOrEqual(state.essence, 0)
    }

    /// What is won on the map stays won, however many times the company falls; it comes back stronger each time.
    func testDefeatsFeedRevengeAndNeverCostARegion() {
        var state = doomed(floor: 95, camp: 91), strengths: [Double] = []
        for defeats in 1...7 {
            for _ in 0..<120 where state.tally["wipes"] < Double(defeats) { state = Sample.walk(state, rooms: 1) }
            XCTAssertEqual(state.delve.camp, 91)
            XCTAssertEqual(state.delve.setbacks, defeats)
            var known = state
            known.heroes = Sample.guild().heroes
            known.delve.boons = []
            known.delve.route = nil
            strengths.append(Company(known, at: now).rating)
        }
        for (before, after) in zip(strengths, strengths.dropFirst()) { XCTAssertGreaterThan(after, before) }
    }

    func testTheRouteChosenIsTheRouteTaken() {
        var state = Sample.guild()
        state.steward.composes = false
        guard let fork = state.delve.fork else { return XCTFail("no fork") }
        XCTAssertEqual(fork.floor, 6)
        for option in fork.options {
            var copy = state
            copy.delve.fork!.choice = option
            for _ in 0..<60 where copy.delve.floor < 6 && copy.tally["wipes"] == 0 { copy = Sample.walk(copy, rooms: 1) }
            guard copy.tally["wipes"] == 0 else { continue }
            XCTAssertEqual(copy.delve.route, option)
        }
    }

    /// Whatever the odds and the way it likes, a company in front of a boss fights it.
    func testABossIsAlwaysFought() {
        for stance in Stance.allCases {
            var state = doomed(floor: 100, camp: 91)
            state.steward.stance = stance
            state.delve.room = DelveRules.rooms - 1
            state = Sample.walk(state, rooms: 1)
            XCTAssertEqual(state.tally["wipes"], 1, "\(stance)")
            guard case .room(let room)? = state.journal.first(where: { if case .room = $0.kind { return true }; return false })?.kind else { return XCTFail("no room") }
            XCTAssertEqual(room.kind, .boss)
        }
    }

    func testAPrayerFillsTheFlasksItPromises() {
        var delver = Delver(Sample.guild(), now: now)
        let before = delver.state.delve.flasks
        delver.bless("cellar")
        XCTAssertEqual(delver.state.delve.flasks, before + 2)
        XCTAssertTrue(delver.state.delve.boonOffer.isEmpty)
    }

    // MARK: Rift and hunt

    func testTheRiftEndsWithEveryoneAsTheyWere() {
        var state = Sample.walk(Sample.guild(), rooms: 120)
        for i in state.heroes.indices { state.heroes[i].vitality = 0.5 }
        var run = RiftRun(start: Rift.start(bestEver: state.bestEver))
        for hero in state.marching { run.vitality[hero.id] = hero.vitality }
        state.rift.run = run
        let delve = state.delve
        for _ in 0..<200 where state.rift.run != nil { state = Sample.walk(state, rooms: 1) }
        XCTAssertNil(state.rift.run)
        XCTAssertEqual(state.delve.floor, delve.floor)
        XCTAssertEqual(state.delve.room, delve.room)
        XCTAssertEqual(state.delve.flasks, delve.flasks)
        XCTAssertGreaterThan(state.rift.best, 0)
        XCTAssertTrue(state.marching.allSatisfy { $0.vitality == 0.5 })
        XCTAssertEqual(state.rift.rewarded, state.rift.best / 5 * 5)
    }

    func testAHuntMeetsOnlyTheCreaturesOfThePlace() {
        var state = Sample.walk(Sample.guild(), rooms: 130)
        XCTAssertGreaterThan(state.bestEver, 11)
        var delver = Delver(state, now: now)
        delver.startHunt(.abyss)
        XCTAssertNil(delver.state.hunt, "nobody hunts where nobody has been")
        delver.startHunt(.cellars)
        state = delver.state
        let delve = state.delve, before = state.nextEntry
        for _ in 0..<Hunt.length where state.hunt != nil { state = Sample.walk(state, rooms: 1) }
        XCTAssertNil(state.hunt)
        XCTAssertEqual(state.delve.floor, delve.floor)
        XCTAssertEqual(state.delve.room, delve.room)
        let home = Set(Bestiary.creatures(of: .cellars).map(\.id))
        var rooms = 0
        for entry in state.journal where entry.id >= before {
            guard case .room(let room) = entry.kind else { continue }
            rooms += 1
            XCTAssertEqual(room.biome, .cellars)
            XCTAssertTrue(Set(room.foes).isSubset(of: home), "\(room.foes)")
        }
        XCTAssertGreaterThan(rooms, 0)
    }

    // MARK: Pace

    func testAHeavyDayGoesFurtherButNotInProportion() {
        func rooms(_ pace: Double) -> Double { pace / Double(Pace.roomCost(pace: pace, crossed: 1000, wick: 0)) }
        XCTAssertEqual(rooms(Pace.reference), 100, accuracy: 1)
        XCTAssertGreaterThan(rooms(2_000_000_000), rooms(200_000_000))
        XCTAssertLessThan(rooms(2_000_000_000), rooms(200_000_000) * 3)
        XCTAssertGreaterThan(rooms(5_000_000), 15, "a light day still goes somewhere")
    }

    func testTheFirstRoomsGoByQuickly() {
        XCTAssertLessThan(Pace.roomCost(pace: Pace.reference, crossed: 0, wick: 0) * 5, Pace.roomCost(pace: Pace.reference, crossed: 500, wick: 0))
    }

    func testAForecastIsAChanceAndKnowsStrengthFromWeakness() {
        let state = Sample.walk(Sample.guild(), rooms: 40)
        let fair = Forecast.run(state, at: now, tries: 8)
        XCTAssertTrue((0...1).contains(fair.camp))
        var giants = state
        for i in giants.heroes.indices { giants.heroes[i].level += 60 }
        XCTAssertEqual(Forecast.run(giants, at: now, tries: 8).camp, 1)
        XCTAssertEqual(Forecast.run(doomed(floor: 95, camp: 91), at: now, tries: 8).camp, 0)
    }

    /// What the panel announces is what happens: over many guilds, as many reach the next camp as the odds said.
    func testTheForecastTellsTheTruth() {
        for rooms in [0, 120] {
            var said = 0.0, done = 0.0
            for seed in 1...16 {
                var delver = Delver(Sample.guild(seed % 3, seed: UInt64(seed)), now: now)
                delver.callAll()
                var state = Sample.walk(delver.state, rooms: rooms)
                state.steward.stance = .bold
                said += Forecast.run(state, at: now, tries: 12).camp / 16
                let camp = state.bossFloor + 1, wipes = state.tally["wipes"]
                for _ in 0..<60 where state.delve.floor < camp && state.tally["wipes"] == wipes { state = Sample.walk(state, rooms: 1) }
                if state.delve.floor >= camp { done += 1.0 / 16 }
            }
            print("forecast after \(rooms) rooms: said \(said), done \(done)")
            XCTAssertEqual(said, done, accuracy: 0.25, "after \(rooms) rooms")
        }
    }
}
