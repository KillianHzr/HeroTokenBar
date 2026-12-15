import XCTest
@testable import HeroRules

final class BattleTests: XCTestCase {
    static let strike = SkillData(id: "strike", name: Phrase("Strike"), kind: .basic, actions: [.hit(.aimed, .attack, multiplier: 3.5, hits: 1)])

    static func fighter(_ name: String, affinity: Affinity = .void, speed: Double = 100, attack: Double = 1000, health: Double = 20_000, skills: [SkillData] = [strike]) -> Fighter {
        Fighter(face: name, name: Phrase(name), affinity: affinity, level: 60,
                stats: Stats([.health: health, .attack: attack, .defense: 1000, .speed: speed, .critRate: 15, .critDamage: 50, .resistance: 30, .accuracy: 0]), skills: skills)
    }

    func testTheSameSetupPlaysTheSameBattle() {
        let setup = BattleSetup(heroes: (0..<4).map { BattleTests.fighter("h\($0)") }, waves: [(0..<4).map { BattleTests.fighter("f\($0)") }], seed: 42)
        XCTAssertEqual(Battle.run(setup), Battle.run(setup))
    }

    /// Speed is turns: twice as fast, about twice as many turns.
    func testSpeedGivesTurns() {
        let setup = BattleSetup(heroes: [BattleTests.fighter("fast", speed: 200)], waves: [[BattleTests.fighter("slow", speed: 100, attack: 1)]], seed: 1)
        let outcome = Battle.run(setup)
        let fast = outcome.beats.filter { $0.actor == 0 && $0.kind == .turn }.count, slow = outcome.beats.filter { $0.actor == 1 && $0.kind == .turn }.count
        XCTAssertTrue(outcome.won)
        XCTAssertEqual(Double(fast) / Double(max(1, slow)), 2, accuracy: 0.35)
    }

    /// A strong hit hurts more than an even one, a weak one less, and never lands a critical.
    func testAffinities() {
        func dealt(_ attacker: Affinity, _ target: Affinity) -> Double {
            let setup = BattleSetup(heroes: [BattleTests.fighter("a", affinity: attacker, speed: 300)], waves: [[BattleTests.fighter("t", affinity: target, attack: 1, health: 1e9)]], seed: 7, turnLimit: 60)
            return Battle.run(setup).dealt[0]
        }
        XCTAssertGreaterThan(dealt(.tide, .ember), dealt(.void, .void) * 1.1)
        XCTAssertLessThan(dealt(.ember, .tide), dealt(.void, .void) * 0.95)
        // A weak hit is never a critical one.
        let weak = Battle.run(BattleSetup(heroes: [BattleTests.fighter("a", affinity: .ember, speed: 300)], waves: [[BattleTests.fighter("t", affinity: .tide, attack: 1, health: 1e9)]], seed: 7, turnLimit: 200))
        XCTAssertTrue(weak.beats.contains { if $0.actor == 0, case .damage(_, _, false, .weak) = $0.kind { true } else { false } })
        XCTAssertFalse(weak.beats.contains { if $0.actor == 0, case .damage(_, _, true, .weak) = $0.kind { true } else { false } })
    }

    /// Poison eats a share of the bearer's health at the start of each of its turns.
    func testPoisonBurns() {
        let venom = SkillData(id: "venom", name: Phrase("Venom"), kind: .basic, actions: [.hit(.aimed, .attack, multiplier: 0.1, hits: 1), .apply(.poison, .aimed, value: 5, turns: 2, chance: 1)])
        var poisoner = BattleTests.fighter("p", speed: 300, attack: 1, skills: [venom])
        poisoner.stats[.accuracy] = 400
        let setup = BattleSetup(heroes: [poisoner], waves: [[BattleTests.fighter("t", attack: 1, health: 10_000)]], seed: 3, turnLimit: 40)
        let outcome = Battle.run(setup)
        XCTAssertTrue(outcome.beats.contains { if case .effect(1, .poison, _) = $0.kind { true } else { false } })
        XCTAssertLessThan(outcome.left[1], 0.8, "poison took its share")
    }

    /// Waves follow one another; the battle is won when the last one falls.
    func testWaves() {
        let setup = BattleSetup(heroes: (0..<4).map { BattleTests.fighter("h\($0)", attack: 3000) }, waves: (0..<3).map { w in (0..<3).map { BattleTests.fighter("w\(w)f\($0)", attack: 100, health: 5000) } }, seed: 9)
        let outcome = Battle.run(setup)
        XCTAssertTrue(outcome.won)
        XCTAssertEqual(outcome.waves, 3)
        XCTAssertEqual(outcome.beats.filter { if case .wave = $0.kind { true } else { false } }.count, 3)
    }

    /// A stunned fighter loses its turn; a boss is never stunned.
    func testStunAndBosses() {
        let bash = SkillData(id: "bash", name: Phrase("Bash"), kind: .basic, actions: [.hit(.aimed, .attack, multiplier: 0.1, hits: 1), .apply(.stun, .aimed, value: 0, turns: 1, chance: 1)])
        var stunner = BattleTests.fighter("s", speed: 300, attack: 1, skills: [bash])
        stunner.stats[.accuracy] = 500
        let plain = Battle.run(BattleSetup(heroes: [stunner], waves: [[BattleTests.fighter("t", speed: 90, attack: 1, health: 1e9)]], seed: 5, turnLimit: 40))
        XCTAssertGreaterThan(plain.beats.filter { $0.kind == .skipped }.count, 3)
        var boss = BattleTests.fighter("b", speed: 90, attack: 1, health: 1e9)
        boss.isBoss = true
        boss.resistsControl = true
        let guarded = Battle.run(BattleSetup(heroes: [stunner], waves: [[boss]], seed: 5, turnLimit: 40))
        XCTAssertEqual(guarded.beats.filter { $0.kind == .skipped }.count, 0)
    }

    /// A healer heals when someone is hurt.
    func testHealersHeal() {
        let mend = SkillData(id: "mend", name: Phrase("Mend"), kind: .active, cooldown: 2, aim: .allies, actions: [.heal(.allies, share: 0.2)])
        let healer = BattleTests.fighter("healer", speed: 120, attack: 10, skills: [BattleTests.strike, mend])
        let outcome = Battle.run(BattleSetup(heroes: [healer, BattleTests.fighter("tank", attack: 10)], waves: [[BattleTests.fighter("brute", attack: 2500)]], seed: 11, turnLimit: 80))
        XCTAssertTrue(outcome.beats.contains { if case .heal = $0.kind { true } else { false } })
    }
}
