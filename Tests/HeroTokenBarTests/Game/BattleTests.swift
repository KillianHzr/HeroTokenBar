import XCTest
@testable import HeroTokenBar

final class BattleTests: XCTestCase {
    private func run(_ heroes: [Fighter], _ foes: [Fighter], seed: UInt64 = 1, flasks: Int = 0) -> BattleOutcome {
        Battle.run(BattleSetup(heroes: heroes, foes: foes, seed: seed, flasks: flasks))
    }

    private var party: [Fighter] { [.warden, .reaver, .pyromancer, .cleric].map { Sample.fighter($0) } }

    func testTheSameSetupPlaysTheSameBattle() {
        let foes = ["cheeseRat", "cellarCat", "bottleThief"].map { Sample.foe($0) }
        let one = run(party, foes, seed: 42), two = run(party, foes, seed: 42), other = run(party, foes, seed: 43)
        XCTAssertEqual(one.duration, two.duration)
        XCTAssertEqual(one.health, two.health)
        XCTAssertEqual(one.beats.count, two.beats.count)
        XCTAssertNotEqual(one.health, other.health)
    }

    func testRecordingChangesNothing() {
        let setup = BattleSetup(heroes: party, foes: [Sample.foe("landlord", scale: .boss)], seed: 5, flasks: 2)
        let seen = Battle.run(setup), blind = Battle.run(setup, recording: false)
        XCTAssertEqual(seen.health, blind.health)
        XCTAssertEqual(seen.flasksLeft, blind.flasksLeft)
        XCTAssertTrue(blind.beats.isEmpty)
    }

    func testEveryBattleEnds() {
        // Two walls that cannot hurt each other: the clock settles it, and the heroes have not won.
        let wall = Sample.dummy(health: 1e9, power: 0.001)
        let outcome = run([wall], [wall])
        XCTAssertGreaterThanOrEqual(outcome.duration, BattleRules.limit)
        XCTAssertFalse(outcome.won)
    }

    func testBladesStopAtTheFrontRow() {
        let front = Sample.dummy(health: 1e6, power: 0.01), back = Sample.dummy(health: 1e6, power: 0.01, row: .back)
        let outcome = run([Sample.dummy(health: 1e6)], [back, front])
        XCTAssertEqual(outcome.taken[1], 0, "the back row was reached")
        XCTAssertGreaterThan(outcome.taken[2], 0)
        let alone = run([Sample.dummy(health: 1e6)], [back])
        XCTAssertGreaterThan(alone.taken[1], 0, "nobody in front: the back row is in reach")
    }

    func testATauntHoldsTheEnemy() {
        let taunt = Skill("t", Phrase("T", "T"), .physical, .allFoes, cooldown: 3, [.inflict(.taunt, seconds: 10, 0, chance: 100)])
        let hit = Skill("h", Phrase("H", "H"), .physical, .frontFoe, [.strike(1, hits: 1)])
        let tank = Sample.dummy(health: 1e6, kit: [hit, taunt], [.haste: 400]), friend = Sample.dummy(health: 1e6, power: 0.01)
        let outcome = run([friend, tank], [Sample.dummy(health: 1e6)])
        XCTAssertGreaterThan(outcome.taken[1], outcome.taken[0] * 10)
    }

    func testArmorAndWardEachStopTheirOwn() {
        let bolt = Skill("b", Phrase("B", "B"), .fire, .frontFoe, [.strike(100, hits: 1)])
        func taken(_ points: [Stat: Double], kit: [Skill] = []) -> Double {
            run([Sample.dummy(health: 1e6, kit: kit)], [Sample.dummy(health: 1e9, power: 0.01, points)]).taken[1]
        }
        XCTAssertLessThan(taken([.armor: 300]), taken([:]) * 0.4)
        XCTAssertEqual(taken([.ward: 300]), taken([:]), accuracy: 1)
        XCTAssertLessThan(taken([.ward: 300], kit: [bolt]), taken([:], kit: [bolt]) * 0.4)
    }

    func testAffinitiesCount() {
        let light = Skill("l", Phrase("L", "L"), .light, .frontFoe, [.strike(100, hits: 1)]), venom = Skill("v", Phrase("V", "V"), .venom, .frontFoe, [.strike(100, hits: 1)])
        func taken(_ skill: Skill) -> Double {
            var bones = Sample.dummy(health: 1e9, power: 0.01)
            bones.affinities = Family.undead.affinities
            return run([Sample.dummy(health: 1e6, kit: [skill])], [bones]).taken[1]
        }
        XCTAssertGreaterThan(taken(light), taken(venom) * 2)
    }

    func testBurnsPileUpButNotForever() {
        let burn = Skill("b", Phrase("B", "B"), .fire, .frontFoe, [.strike(0.0001, hits: 1), .inflict(.burn, seconds: 60, 10, chance: 100)])
        let outcome = run([Sample.dummy(health: 1e6, kit: [burn])], [Sample.dummy(health: 1e9, power: 0.01)])
        let seconds = Double(outcome.duration) / 1000
        XCTAssertGreaterThan(outcome.taken[1], 10 * 2 * seconds)
        XCTAssertLessThan(outcome.taken[1], 10 * (BattleRules.stacks + 1) * seconds)
    }

    func testStunsWearOff() {
        let stun = Skill("s", Phrase("S", "S"), .storm, .frontFoe, [.strike(0.0001, hits: 1), .inflict(.stun, seconds: 3, 0, chance: 100)])
        let outcome = run([Sample.dummy(health: 1e6, kit: [stun])], [Sample.dummy(health: 1e9)])
        XCTAssertGreaterThan(outcome.taken[0], 100 * 20, "a chain of stuns must not hold anyone for a whole battle")
    }

    func testASecondWindSavesOnce() {
        let outcome = run([Sample.dummy(health: 50, power: 0.01, perks: [.secondWind(50)])], [Sample.dummy(health: 1e9)])
        XCTAssertFalse(outcome.won)
        let hits = outcome.beats.filter { if case .hit(0, _, _, _, _) = $0.kind { return true }; return false }.count
        XCTAssertEqual(hits, 2)
    }

    func testFlasksAreDrunkInNeedAndCounted() {
        let outcome = run([Sample.dummy(health: 1000, power: 0.01)], [Sample.dummy(health: 1e9)], flasks: 2)
        XCTAssertEqual(outcome.flasksLeft, 0)
        XCTAssertEqual(outcome.beats.filter { if case .flask = $0.kind { return true }; return false }.count, 2)
    }

    func testTheClericRaisesTheFallen() {
        var down = Sample.fighter(.reaver)
        down.health = 0
        let outcome = run([down, Sample.fighter(.cleric), Sample.fighter(.warden)], [Sample.dummy(health: 1e12, power: 0.01)])
        XCTAssertGreaterThan(outcome.health[0], 0)
    }

    func testReactionsNeverEchoForever() {
        // Both strike back at every blow: without a stop, one hit would never end.
        let thorny = Sample.dummy(health: 5000, perks: [.on(.hurt, chance: 100, .strike(.storm, 50)), .on(.crit, chance: 100, .strikeAll(.fire, 50))], [.crit: 100, .thorns: 50])
        XCTAssertGreaterThan(run([thorny], [thorny]).duration, 0)
    }

    func testASpreadSkillReachesEveryone() {
        let hero = Sample.dummy(health: 1e6, perks: [.skillSpreads(.basic, 50)]), foe = Sample.dummy(health: 1e9, power: 0.01), back = Sample.dummy(health: 1e9, power: 0.01, row: .back)
        let outcome = run([hero], [foe, back])
        XCTAssertGreaterThan(outcome.taken[2], 0)
    }

    /// Against the same crowds, no trade may carry the company alone nor be dead weight.
    func testNoClassIsFarFromTheOthers() {
        func wins(_ heroClass: HeroClass) -> Int {
            let heroes = [HeroClass.warden, heroClass, .ranger, .cleric].map { Sample.fighter($0, level: 50) }
            return (0..<60).filter { seed in
                var dice = Dice(UInt64(seed), 3)
                let biome = dice.pick(Biome.allCases)
                let foes = (0..<4).map { _ in DelveRules.foe(dice.pick(biome.data.monsters), depth: 67) }
                return Battle.run(BattleSetup(heroes: heroes, foes: foes, seed: UInt64(seed)), recording: false).won
            }.count
        }
        let results = HeroClass.allCases.map { ($0, wins($0)) }
        let best = results.map(\.1).max()!, worst = results.map(\.1).min()!
        XCTAssertGreaterThan(worst, 8, "\(results)")
        XCTAssertLessThan(best - worst, 40, "\(results)")
    }
}
