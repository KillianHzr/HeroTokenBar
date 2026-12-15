import XCTest
@testable import HeroRules

final class WallTests: XCTestCase {
    /// A team that hits too softly against a foe that heals runs out of time, and the healing is named.
    func testATimeOutAgainstAHealer() {
        let mend = SkillData(id: "mend", name: Phrase("Mend"), kind: .active, cooldown: 1, aim: .me, actions: [.heal(.me, share: 0.5)])
        let setup = BattleSetup(heroes: [BattleTests.fighter("a", attack: 200)], waves: [[BattleTests.fighter("boss", attack: 10, health: 400_000, skills: [BattleTests.strike, mend])]],
                                seed: 3, turnLimit: 40)
        let outcome = Battle.run(setup)
        XCTAssertFalse(outcome.won)
        let causes = Diagnosis.of(setup, outcome)
        XCTAssertTrue(causes.contains { if case .timedOut = $0 { true } else { false } }, "\(causes)")
        XCTAssertTrue(causes.contains { if case .outhealed = $0 { true } else { false } }, "\(causes)")
    }

    /// A team that falls is out-lasted, and a faster foe is said to act more often.
    func testATeamThatFalls() {
        let setup = BattleSetup(heroes: [BattleTests.fighter("a", speed: 90, attack: 300, health: 30_000)],
                                waves: [[BattleTests.fighter("f", speed: 220, attack: 1_200, health: 200_000)]], seed: 5)
        let outcome = Battle.run(setup)
        XCTAssertFalse(outcome.won)
        let causes = Diagnosis.of(setup, outcome)
        XCTAssertTrue(causes.contains { if case .outlasted = $0 { true } else { false } }, "\(causes)")
        XCTAssertTrue(causes.contains { if case .outpaced = $0 { true } else { false } }, "\(causes)")
        XCTAssertEqual(Diagnosis.of(setup, BattleOutcome(won: true, turns: 1, waves: 1, dealt: [], left: [], beats: [])), [])
    }

    /// The next stage lost three times over an hour is a held wall; won, the wall falls. A stage already won never makes one.
    func testAWallHoldsThenFalls() {
        var account = Play.found(name: "Wall", starter: Play.starters[0], seed: 4, now: PlayTests.start)
        let venue = Venue.campaign(account.frontier)
        let setup = BattleSetup(heroes: [BattleTests.fighter("a")], waves: [[BattleTests.fighter("f")]], seed: 1)
        let lost = BattleOutcome(won: false, turns: 10, waves: 0, dealt: [1], left: [0, 1], beats: [])
        var play = Play(account, now: PlayTests.start)
        for k in 0..<3 {
            play = Play(account, now: PlayTests.start.addingTimeInterval(Double(k) * 1800))
            play.remember(venue, setup: setup, outcome: lost, team: play.account.team(venue))
            account = play.account
        }
        let wall = play.account.walls["campaign"]
        XCTAssertEqual(wall?.tries, 3)
        XCTAssertEqual(wall?.stage, play.account.frontier.order)
        XCTAssertTrue(wall?.isHeld ?? false)
        play.remember(venue, setup: setup, outcome: BattleOutcome(won: true, turns: 5, waves: 1, dealt: [1], left: [1, 0], beats: []), team: [])
        XCTAssertNil(play.account.walls["campaign"])
        play.account.campaign[0] = 3
        play.remember(.campaign(.first), setup: setup, outcome: lost, team: [])
        XCTAssertNil(play.account.walls["campaign"], "a stage already won is no wall")
    }

    /// The report tells what changed since the last look, and its best line.
    func testTheReport() {
        var play = Play(Play.found(name: "Look", starter: Play.starters[0], seed: 9, now: PlayTests.start), now: PlayTests.start)
        let look = Look(play.account, at: play.now)
        play.account.energy = 60
        play.tend(Moment.of(play.now, calendar: Calendar(identifier: .gregorian)), budget: 20)
        let report = Report(since: look, account: play.account)
        XCTAssertGreaterThan(report.fought, 0)
        XCTAssertGreaterThan(report.stages, 0)
        XCTAssertGreaterThan(report.gold, 0)
        XCTAssertNotNil(report.highlight)
        XCTAssertTrue(Report(since: Look(play.account, at: play.now), account: play.account).isEmpty)
    }
}

final class ScoutTests: XCTestCase {
    /// In front of a held wall, the steward finds a team of owned heroes that wins where the current one loses, and the
    /// player takes it; left alone a day, the steward takes it itself.
    func testAProposalForAWall() {
        var account = Play.found(name: "Scout", starter: Play.starters[0], seed: 11, now: PlayTests.start)
        // A strong hero on the bench, a weak team in the campaign.
        let strong = Hero(id: "strong", kind: Roster.of(.legendary).first!.id, stars: 6, level: 60, joined: PlayTests.start)
        account.heroes.append(strong)
        let venue = Venue.campaign(StageID(3, 1))
        let weak = account.heroes.filter { $0.id != "strong" }.prefix(1).map(\.id)
        account.teams["campaign"] = weak
        var wall = Wall(key: "campaign", stage: StageID(3, 1).order, at: PlayTests.start, power: 1, causes: [.outlasted(turn: 9)])
        wall.tries = 3
        wall.last = PlayTests.start.addingTimeInterval(4000)
        account.walls["campaign"] = wall
        var play = Play(account, now: PlayTests.start.addingTimeInterval(5000))
        XCTAssertEqual(play.venue(of: wall), venue)
        play.scout("campaign")
        let proposal = play.account.walls["campaign"]?.proposal
        XCTAssertNotNil(proposal, "a winning team is proposed")
        XCTAssertTrue(proposal?.contains("strong") ?? false)
        XCTAssertGreaterThanOrEqual(play.account.walls["campaign"]?.proposalWins ?? 0, 2)
        // Not taken within the day; taken after.
        play.adoptOverdue()
        XCTAssertEqual(play.account.teams["campaign"], weak)
        var later = Play(play.account, now: PlayTests.start.addingTimeInterval(5000 + Play.proposalWait))
        later.adoptOverdue()
        XCTAssertEqual(later.account.teams["campaign"], proposal)
        XCTAssertNil(later.account.walls["campaign"]?.proposal)
    }
}

final class DevelopTests: XCTestCase {
    func account() -> Account {
        var account = Play.found(name: "Grow", starter: Play.starters[0], seed: 13, now: PlayTests.start)
        for (k, data) in Roster.of(.rare).prefix(6).enumerated() { account.heroes.append(Hero(id: "r\(k)", kind: data.id, level: 20 + k, joined: PlayTests.start)) }
        account.heroes.append(Hero(id: "epic", kind: Roster.of(.epic).first!.id, level: 1, joined: PlayTests.start))
        return account
    }

    /// The steward fills every team with the strongest allowed heroes, the player's pins first; trials take only their faction.
    func testTeamsArePinnedAndAllowed() {
        var a = account()
        a.pins["campaign"] = ["epic"]
        var play = Play(a, now: PlayTests.start)
        play.compose()
        XCTAssertEqual(play.account.teams["campaign"]?.first, "epic", "a pinned hero stays")
        XCTAssertEqual(play.account.teams["campaign"]?.count, 4)
        for faction in Faction.all {
            for id in play.account.teams["trial.\(faction.id)"] ?? [] { XCTAssertEqual(play.account.hero(id)?.data.faction, faction.id) }
        }
        XCTAssertLessThanOrEqual(play.account.teams["training"]?.count ?? 0, Play.trainingSeats)
    }

    /// A team taken in front of a wall holds until the wall falls, then goes back to the steward.
    func testAnAdoptedTeamHoldsUntilTheWallFalls() {
        var a = account()
        var wall = Wall(key: "campaign", stage: StageID(2, 1).order, at: PlayTests.start, power: 1, causes: [])
        wall.proposal = ["epic", "r0"]
        a.walls["campaign"] = wall
        var play = Play(a, now: PlayTests.start)
        play.adopt("campaign")
        play.compose()
        XCTAssertEqual(Array(play.account.teams["campaign"]?.prefix(2) ?? []), ["epic", "r0"])
        XCTAssertTrue(play.account.journal.contains { if case .adopted("campaign", _) = $0.kind { true } else { false } })
        let setup = BattleSetup(heroes: [BattleTests.fighter("a")], waves: [[BattleTests.fighter("f")]], seed: 1)
        play.remember(.campaign(StageID(2, 1)), setup: setup, outcome: BattleOutcome(won: true, turns: 3, waves: 1, dealt: [1], left: [1, 0], beats: []), team: [])
        XCTAssertNil(play.account.pins["campaign"], "the wall fell: the steward chooses again")
    }

    /// Spirits are few: they rank up the campaign's team before a hero of another team, whatever their names. (They went
    /// by id, to a trial's hero, and the road stood still for weeks at five stars.)
    func testSpiritsGoToTheRoadFirst() {
        var a = account()
        let road = a.teams["campaign"] ?? []
        a.heroes.append(Hero(id: "0-other", kind: Roster.of(.epic).last!.id, stars: 5, level: 50, joined: PlayTests.start))
        a.heroes = a.heroes.map { var h = $0; if road.contains(h.id) { h.stars = 5; h.level = 50 }; return h }
        a.teams["tower"] = ["0-other"]
        a.focus = [road[0]]
        a.wallet.add(.spirit(stars: 5), 10)
        var play = Play(a, now: PlayTests.start)
        play.rankFodder()
        XCTAssertEqual(play.account.hero(road[0])?.stars, 6, "the focus first")
        XCTAssertEqual(play.account.hero(road[1])?.stars, 6, "then the road")
        XCTAssertEqual(play.account.hero("0-other")?.stars, 5)
    }

    /// A wave never stacks rare foes: one of epic or better at most, so that no stage is a wall by the luck of its draw.
    func testAWaveHasOneStrongFoeAtMost() {
        var stage: StageID? = .first
        while let id = stage {
            for wave in Campaign.waves(id) {
                let strong = wave.filter { (Roster.byID[$0.face]?.rarity ?? .common) >= .epic }.count
                XCTAssertLessThanOrEqual(strong, 1, id.label)
            }
            stage = id.next
        }
    }

    /// Epics and the focus are never food.
    func testEpicsAreNeverFed() {
        var a = account()
        a.heroes = a.heroes.map { var h = $0; h.level = Growth.cap(stars: h.stars); return h }
        var play = Play(a, now: PlayTests.start)
        play.rankFodder()
        XCTAssertNotNil(play.account.hero("epic"))
        for hero in play.focusHeroes { XCTAssertNotNil(play.account.hero(hero.id)) }
    }
}

final class MechanicTests: XCTestCase {
    func boss(ward: Int?) -> Fighter {
        var f = BattleTests.fighter("boss", attack: 300, health: 2_000_000)
        f.isBoss = true
        if let ward { f.powers = [.ward(hits: ward)] }
        return f
    }

    /// A guard cuts single blows and says so; many quick blows break it and hurt far more.
    func testAGuardWantsManyBlows() {
        let one = BattleTests.strike
        let flurry = SkillData(id: "flurry", name: Phrase("Flurry"), kind: .basic, actions: [.hit(.aimed, .attack, multiplier: 3.5 / 12, hits: 12)])
        func dealt(_ skill: SkillData, ward: Int?) -> (Double, [Cause]) {
            let setup = BattleSetup(heroes: [BattleTests.fighter("a", skills: [skill])], waves: [[boss(ward: ward)]], seed: 2, turnLimit: 30)
            let outcome = Battle.run(setup)
            return (outcome.dealt.reduce(0, +), Diagnosis.of(setup, outcome))
        }
        let (plain, _) = dealt(one, ward: nil), (guarded, causes) = dealt(one, ward: 6), (broken, _) = dealt(flurry, ward: 6)
        XCTAssertLessThan(guarded, plain * 0.4, "single blows are cut")
        XCTAssertTrue(causes.contains { if case .warded(6) = $0 { true } else { false } }, "\(causes)")
        XCTAssertGreaterThan(broken, guarded * 2.5, "many blows break the guard")
    }

    /// The knight of the dungeons wears a guard; the keepers mend each turn.
    func testBossesHaveMechanics() {
        let knight = Dungeon.knight.waves(10).last!.first { $0.isBoss }!
        XCTAssertTrue(knight.powers.contains { if case .ward = $0 { true } else { false } })
        let keeper = Dungeon.tideKeep.waves(10).last!.first { $0.isBoss }!
        XCTAssertTrue(keeper.powers.contains { if case .renewal = $0 { true } else { false } })
        XCTAssertTrue(Play.answers(.warded(hits: 6), Roster.all.first { d in d.skills.contains { $0.actions.contains { if case .hit(_, _, _, let h) = $0 { h >= 2 } else { false } } } }!))
    }
}

extension MechanicTests {
    /// Chapters 3 and 9 end on a boss that mends, 6 and 12 on a guarded one; other bosses have none.
    func testChapterBosses() {
        func boss(_ id: StageID) -> Fighter { Campaign.waves(id).last!.first! }
        XCTAssertTrue(boss(StageID(3, 7)).powers.contains { if case .renewal = $0 { true } else { false } })
        XCTAssertTrue(boss(StageID(6, 7)).powers.contains { if case .ward = $0 { true } else { false } })
        XCTAssertTrue(boss(StageID(4, 7)).powers.isEmpty)
        XCTAssertNil(Campaign.mechanic(StageID(3, 6)))
    }
}

final class ToleranceTests: XCTestCase {
    /// A wall or a look written before a field existed still reads, with the field's default.
    func testOldWallsAndLooksRead() throws {
        let wall = #"{"key":"campaign","stage":12,"since":800000000,"last":800003600,"tries":3,"power":1200,"causes":[]}"#
        let decoded = try JSONDecoder().decode(Wall.self, from: Data(wall.utf8))
        XCTAssertEqual(decoded.tries, 3)
        XCTAssertNil(decoded.proposal)
        XCTAssertEqual(decoded.proposalWins, 0)
        let look = #"{"date":800000000,"entry":12,"gold":10,"crystals":1,"campaign":3,"levels":40,"fought":9,"lost":1}"#
        XCTAssertEqual(try JSONDecoder().decode(Look.self, from: Data(look.utf8)).earned, 0)
    }
}

final class WeekTests: XCTestCase {
    /// The week's goal steers the energy; the gear dungeon turns week after week so that every boss is met.
    func testTheWeekSteersTheEnergy() {
        var account = Play.found(name: "Week", starter: Play.starters[0], seed: 5, now: PlayTests.start)
        for order in 0..<30 { account.campaign[order] = 3 }
        var play = Play(account, now: PlayTests.start)
        XCTAssertEqual(play.account.programme.week, .balanced)
        let first = play.dungeonOfTheWeek
        XCTAssertNotNil(first)
        XCTAssertEqual(play.weekShares["campaign"], 0.5)
        play.account.programme.week = .gear
        XCTAssertEqual(play.weekShares["dungeon.\(first!.rawValue)"], 0.6)
        var seen = Set<Dungeon>()
        for week in 0..<10 { play.account.event.weekIndex = week; if let d = play.dungeonOfTheWeek { seen.insert(d) } }
        XCTAssertEqual(seen.count, Dungeon.allCases.filter { $0.keep == nil }.count, "every gear dungeon in turn")
        play.account.programme.week = .custom
        XCTAssertEqual(play.weekShares, play.account.programme.shares)
    }
}

extension DevelopTests {
    /// The steward buys what helps while it stays above its reserves, and never arena keys.
    func testTheStewardShops() {
        var a = account()
        a.market.offers = [
            MarketState.Offer(id: "d.0", item: Item.spirit(stars: 3).id, amount: 2, price: 30_000, currency: Item.gold.id, bought: false),
            MarketState.Offer(id: "d.1", item: Item.key(.arena).id, amount: 5, price: 50, currency: Item.crystals.id, bought: false),
            MarketState.Offer(id: "d.2", item: Item.shard(.ancient).id, amount: 1, price: 300, currency: Item.crystals.id, bought: false),
        ]
        a.wallet.add(.gold, 190_000 - a.wallet[.gold])
        a.wallet.add(.crystals, 700 - a.wallet[.crystals])
        var play = Play(a, now: PlayTests.start)
        play.shop()
        XCTAssertTrue(play.account.market.offers[0].bought, "spirits, gold stays above the reserve")
        XCTAssertFalse(play.account.market.offers[1].bought, "never arena keys")
        XCTAssertFalse(play.account.market.offers[2].bought, "crystals would fall under the cushion")
        XCTAssertGreaterThanOrEqual(play.account.wallet[.gold], Play.hallReserve)
    }
}

final class RoadTests: XCTestCase {
    /// One road: every chapter named and painted, foes of real factions, never the same scene twice in a row, and the foes
    /// never weaker than the stage before (a new act is never easier).
    func testTheRoad() {
        XCTAssertEqual(Campaign.places.count, Campaign.chapters * Difficulty.allCases.count)
        XCTAssertEqual(Set(Campaign.places.map(\.name.en)).count, Campaign.places.count, "every chapter its own name")
        let factions = Set(Faction.all.map(\.id))
        for (k, place) in Campaign.places.enumerated() {
            XCTAssertTrue(place.factions.allSatisfy(factions.contains), place.name.en)
            if k > 0 { XCTAssertNotEqual(place.scene, Campaign.places[k - 1].scene, "\(place.name.en) after \(Campaign.places[k - 1].name.en)") }
        }
        var last = 0.0
        for id in StageID.all {
            XCTAssertGreaterThanOrEqual(Campaign.tier(id), last - 1e-9, id.label)
            last = Campaign.tier(id)
        }
        XCTAssertEqual(StageID.chapter(25), StageID(1, 1, .brutal))
        XCTAssertEqual(StageID(1, 1, .brutal).label, "25-1")
    }
}

/// Every month's fusion asks for four distinct epics, even for a faction with fewer than four (a week's prize read past the end).
final class FusionPartsTests: XCTestCase {
    func testEveryMonthHasFourParts() {
        for month in 0..<240 {
            let fusion = Fusion.of(month: month)
            XCTAssertEqual(fusion.parts.count, 4, "month \(month)")
            XCTAssertEqual(Set(fusion.parts).count, 4, "month \(month)")
            for week in 0..<6 { _ = EventState.prize(4, fusion: fusion, week: week) }
        }
    }
}
