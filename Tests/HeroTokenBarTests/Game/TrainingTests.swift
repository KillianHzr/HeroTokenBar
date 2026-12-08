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

    func testATraineeCatchesUpThenLeaves() {
        var delver = Delver(guild(), now: now)
        delver.train("plain")
        XCTAssertEqual(delver.state.training, ["plain"])
        var state = delver.state, report = RoomReport(kind: .fight, biome: .warrens), lessons = 0
        XCTAssertFalse(state.canTrain(state.hero("plain")!))
        while state.training == ["plain"], lessons < 3000 {
            var next = Delver(state, now: now)
            next.learn(DelveRules.xp(depth: 15), depth: 15, &report)
            state = next.state
            lessons += 1
            if state.training.isEmpty { XCTAssertTrue(next.notices.contains(.trained(Cast.of(.rare).last!.id))) }
        }
        XCTAssertTrue(state.training.isEmpty)
        XCTAssertEqual(state.hero("plain")!.level, state.trainingGoal, "level with the best, never above")
        XCTAssertLessThan(state.hero("star")!.level, state.hero("plain")!.level, "the other one learned from the stories only")
        guard case .trained(_, let level)? = state.journal.last?.kind else { return XCTFail("not told") }
        XCTAssertEqual(level, state.trainingGoal)
        XCTAssertFalse(state.canTrain(state.hero("plain")!))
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
