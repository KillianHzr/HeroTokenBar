import XCTest
@testable import HeroTokenBar

final class TrainingTests: XCTestCase {
    private let now = Sample.now

    /// Four who march at level 20, and two at home at level 14: a mythic hero and one of the plainest.
    private func guild() -> GuildState {
        var state = Sample.guild()
        state.steward.composes = false
        state.steward.equips = false
        let four = Cast.of(.rare).filter { figure in !state.heroes.contains { $0.cast == figure.id } }.prefix(4).map { Hero(id: $0.id, cast: $0.id) }
        var star = Hero(id: "star", cast: Cast.of(.mythic)[0].id), plain = Hero(id: "plain", cast: Cast.of(.rare).last!.id)
        state.heroes = four
        for i in state.heroes.indices { state.heroes[i].level = 20 }
        (star.level, plain.level) = (14, 14)
        state.heroes += [star, plain]
        state.company = four.map(\.id)
        state.delve.floor = 15
        state.delve.camp = 11
        state.delve.fork = nil
        return state
    }

    /// Only those who fight learn, and whoever trains, less than them whatever the library.
    func testNobodyLearnsAsMuchAsThoseWhoFight() {
        for library in [0, 5, 40] {
            var state = guild()
            // Everyone at the same level: nothing but the rule tells them apart.
            for i in state.heroes.indices { state.heroes[i].level = 20; state.heroes[i].xp = 0 }
            state.hall[Building.library.rawValue] = library
            state.training = ["plain"]
            var delver = Delver(state, now: now), report = RoomReport(kind: .fight, biome: .warrens)
            delver.learn(50, depth: 15, &report)
            let fighter = delver.state.marching[0].xp, trainee = delver.state.hero("plain")!.xp
            XCTAssertGreaterThan(trainee, 0)
            XCTAssertLessThan(trainee, fighter)
            XCTAssertEqual(trainee / fighter, Hall.trainingShare(library), accuracy: 0.001)
            XCTAssertEqual(delver.state.hero("star")!.xp, 0, "at home, nobody learns")
        }
    }

    /// Far behind, they still do not catch up with the team by staying home; in the team, they do.
    func testOnlyFightingCatchesUp() {
        func after(_ change: (inout GuildState) -> Void) -> Int {
            var state = guild(), report = RoomReport(kind: .fight, biome: .warrens)
            change(&state)
            for _ in 0..<150 {
                var next = Delver(state, now: now)
                next.learn(DelveRules.xp(depth: 15), depth: 15, &report)
                state = next.state
            }
            return (state.marching.map(\.level).max() ?? 0) - state.hero("plain")!.level
        }
        XCTAssertLessThanOrEqual(after { $0.company[0] = "plain" }, 1)
        XCTAssertGreaterThan(after { $0.training = ["plain"] }, 1)
        XCTAssertGreaterThan(after { _ in }, after { $0.training = ["plain"] })
    }

    /// Once level with the team, the place is free.
    func testATraineeLeavesWhenLevel() {
        var state = guild()
        for i in state.heroes.indices where state.company.contains(state.heroes[i].id) { state.heroes[i].level = 14 }
        state.training = ["plain"]
        var delver = Delver(state, now: now), report = RoomReport(kind: .fight, biome: .warrens)
        delver.learn(1, depth: 15, &report)
        XCTAssertTrue(delver.state.training.isEmpty)
        XCTAssertTrue(delver.notices.contains(.trained(Cast.of(.rare).last!.id)))
    }

    /// Whoever would be better than some of the four is proposed; the steward ends up sending them, after the delay.
    func testAFreePlaceWaitsThenFills() {
        var state = guild()
        XCTAssertEqual(state.promising.first?.hero.id, "star")
        XCTAssertTrue(Decision.open(state).contains(.training))
        state.steward.patience = 12
        func settled(_ state: GuildState, after hours: Double) -> GuildState {
            var delver = Delver(state, now: now.addingTimeInterval(hours * 3600))
            delver.settleChoices()
            return delver.state
        }
        state = settled(state, after: 0)
        XCTAssertTrue(state.training.isEmpty)
        XCTAssertTrue(settled(state, after: 6).training.isEmpty)
        XCTAssertEqual(settled(state, after: 13).training, ["star"])
        XCTAssertFalse(Decision.open(settled(state, after: 13)).contains(.training))
        state.steward.decides = false
        XCTAssertTrue(settled(state, after: 100).training.isEmpty, "the player keeps the choice")
    }

    func testPlacesAreKeptInOrder() {
        var delver = Delver(guild(), now: now)
        delver.train(delver.state.company[0])
        XCTAssertTrue(delver.state.training.isEmpty, "those who march do not train")
        delver.train("plain")
        delver.train("star")
        XCTAssertEqual(delver.state.training, ["star"], "one place: the new one takes it")
        delver.state.hall[Building.library.rawValue] = Training.secondPlace
        delver.train("plain")
        XCTAssertEqual(delver.state.training, ["star", "plain"])
        // Called to the company, they leave the yard.
        delver.state.company[0] = "star"
        delver.settleChoices()
        XCTAssertEqual(delver.state.training, ["plain"])
    }
}
