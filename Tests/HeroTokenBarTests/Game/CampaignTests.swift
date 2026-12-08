import XCTest
@testable import HeroTokenBar

final class CampaignTests: XCTestCase {
    private let now = Sample.now

    func testEveryFloorHasItsPlaceOnTheMap() {
        XCTAssertEqual(Waypoint(floor: 1).text, "1-1")
        XCTAssertEqual(Waypoint(floor: 10).text, "1-10")
        XCTAssertEqual(Waypoint(floor: 23).text, "3-3")
        XCTAssertEqual(Waypoint(floor: 130).text, "13-10")
        XCTAssertEqual(Waypoint(floor: 131).text, "II 1-1")
        XCTAssertEqual(Waypoint(floor: 4 * 130 - 1).text, "IV 13-9")
        // The same road for everyone, in every campaign.
        for floor in stride(from: 1, through: 400, by: 10) {
            XCTAssertEqual(Biome.at(floor: floor), Biome.allCases[(floor - 1) / 10 % 13])
            XCTAssertEqual(Biome.at(floor: floor), Biome.at(floor: floor + 9))
        }
        XCTAssertEqual([1, 4, 9, 14, 40, 90].map(Waypoint.roman), ["I", "IV", "IX", "XIV", "XL", "XC"])
    }

    /// Behind the guardian, everyone is healed and the way back is shorter; the blessings last. Not past the first campaign.
    func testABivouacWaitsBehindTheGuardian() {
        for (floor, camp) in [(5, 6), (135, 131)] {
            var state = Sample.guild()
            for i in state.heroes.indices { state.heroes[i].level = floor + 60; state.heroes[i].vitality = 0.8 }
            state.delve.floor = floor
            state.delve.camp = floor - 4
            state.delve.room = DelveRules.rooms - 1
            state.delve.boons = ["gale"]
            state.delve.boonOffer = []
            state.delve.setbacks = 2
            state = Sample.walk(state, rooms: 1)
            XCTAssertEqual(state.tally["wipes"], 0)
            XCTAssertEqual(state.delve.camp, camp)
            XCTAssertEqual(state.delve.boons, ["gale"])
            XCTAssertEqual(state.delve.setbacks, 2, "only the boss ends the revenge")
            if camp == 6 { XCTAssertTrue(state.marching.allSatisfy { $0.vitality == 1 }) }
        }
    }

    func testAConqueredRegionGivesItsBonusForGood() {
        XCTAssertTrue(Campaign.trophies(bestEver: 10).isEmpty)
        XCTAssertEqual(Campaign.trophies(bestEver: 11), [Biome.cellars.trophy])
        XCTAssertEqual(Campaign.trophies(bestEver: 131).count, 13)
        XCTAssertEqual(Campaign.conquests(of: .cellars, bestEver: 141), 2)
        XCTAssertEqual(Campaign.conquests(of: .warrens, bestEver: 141), 1)
        XCTAssertEqual(Campaign.trophies(bestEver: 141).first, Biome.cellars.trophy.scaled(2))
        for biome in Biome.allCases { XCTAssertTrue(biome.trophy.isBoon); XCTAssertFalse(Campaign.bonus(biome).isEmpty) }
        // It is counted in the fights.
        var state = Sample.guild()
        let before = Company(state, at: now).fighters.map(\.maxHealth)
        state.bestEver = 11
        for (old, new) in zip(before, Company(state, at: now).fighters.map(\.maxHealth)) { XCTAssertGreaterThan(new, old * 1.02) }
    }

    /// The end of the campaign holds the best flame, and the list of the next ones finds them.
    @MainActor func testFlamesWaitAlongTheRoad() {
        XCTAssertEqual((1...13).compactMap { DelveRules.flame(floor: $0 * 10) }, [.plain, .silver, .plain, .plain, .plain, .gold])
        XCTAssertEqual(DelveRules.flame(floor: 130), .gold)
        XCTAssertEqual(DelveRules.flame(floor: 260), .gold)
        XCTAssertNil(DelveRules.flame(floor: 25))
        for floor in 1...300 { XCTAssertNotNil(NextFlames.floor(after: floor)) }
    }

    /// Each flame has its ways, told with the guild's own progress, the closest first, and none that the game does not give.
    func testEveryFlameSaysWhereItComesFrom() {
        var state = Sample.guild()
        state.delve.floor = 27
        state.delve.record = 27
        state.bestEver = 27
        state.rift.best = 12
        func places(_ grade: Flame) -> [FlameSource.Place] { FlameSource.of(grade, state).map(\.place) }
        XCTAssertEqual(Set(places(.plain)).count, 4)
        XCTAssertEqual(Set(places(.silver)).count, 4)
        XCTAssertFalse(places(.gold).contains(.missions))
        XCTAssertEqual([Flame.plain, .silver, .gold].map { FlameSource.region($0, after: 27) }, [30, 50, 130])
        XCTAssertEqual(FlameSource.region(.silver, after: 51), 180, "the next campaign gives them again")
        XCTAssertEqual(FlameSource.of(.silver, state).first { $0.place == .rift }?.count, "12 / 25")
        state.rift.rewarded = 25
        XCTAssertNil(FlameSource.of(.silver, state).first { $0.place == .rift }?.share, "taken for this week")
        for grade in Flame.allCases {
            let shares = FlameSource.of(grade, state).map { $0.share ?? -1 }
            XCTAssertEqual(shares, shares.sorted(by: >))
            XCTAssertTrue(shares.allSatisfy { $0 <= 1 })
        }
    }

    /// The first bosses are neither a formality nor a wall: over many young guilds, some win at once and some have to come back.
    func testTheFirstBossesResist() {
        var first = 0.0, guilds = 0.0, conquered = 0
        for seed in 1...12 {
            var delver = Delver(Sample.guild(seed % 3, seed: UInt64(seed)), now: now)
            delver.callAll()
            delver.invest()
            var state = delver.state
            for _ in 0..<60 where !(state.delve.floor % 10 == 0 && state.delve.room == DelveRules.rooms - 1) && state.tally["wipes"] == 0 { state = Sample.walk(state, rooms: 1) }
            guard state.tally["wipes"] == 0 else { continue }
            guilds += 1
            for i in 0..<20 {
                var rehearsal = Delver(state, now: now, isRehearsal: true)
                rehearsal.state.delve.attempt = 1_000_000 + i
                if Battle.run(rehearsal.encounter(.boss).setup, recording: false).won { first += 1.0 / 20 }
            }
            for _ in 0..<260 where state.delve.floor <= 10 { state = Sample.walk(state, rooms: 1) }
            if state.delve.floor > 10 { conquered += 1 }
        }
        print("first boss: \(first / guilds) over \(guilds) guilds, \(conquered) conquered")
        XCTAssertGreaterThan(first / guilds, 0.3)
        XCTAssertLessThan(first / guilds, 0.92)
        XCTAssertEqual(Double(conquered), guilds, "revenge ends up winning")
    }

    /// Players read regions and steps, nowhere floors.
    func testNoScreenSpeaksOfFloors() throws {
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources/HeroTokenBar")
        var found: [String] = []
        for case let url as URL in try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)) where url.pathExtension == "swift" && url.lastPathComponent != "Changelog.swift" {
            for (i, line) in try String(contentsOf: url, encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: false).enumerated() where line.range(of: "\"[^\"]*[ÉéEe]tage[^\"]*\"", options: .regularExpression) != nil {
                found.append("\(url.lastPathComponent):\(i + 1)")
            }
        }
        XCTAssertEqual(found, [])
    }
}
