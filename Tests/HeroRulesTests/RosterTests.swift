import XCTest
@testable import HeroRules

final class RosterTests: XCTestCase {
    func testEveryUnitIsAHero() {
        XCTAssertGreaterThan(Roster.all.count, 680)
        XCTAssertEqual(Set(Roster.all.map(\.id)).count, Roster.all.count)
        for hero in Roster.all {
            XCTAssertNotNil(Faction.byID[hero.faction], hero.id)
            XCTAssertFalse(hero.skills.isEmpty, hero.id)
            XCTAssertEqual(hero.skills.first?.kind, .basic, hero.id)
            XCTAssertGreaterThan(hero.base[.health], 0, hero.id)
            XCTAssertFalse(hero.name.en.isEmpty, hero.id)
        }
        // Every faction has enough heroes for its trial.
        for faction in Faction.all { XCTAssertGreaterThanOrEqual(Roster.of(faction: faction.id).count, 12, faction.id) }
        for rarity in Rarity.allCases { XCTAssertFalse(Roster.of(rarity).isEmpty, "\(rarity)") }
    }

    /// The rarer, the stronger: at the same stars and level, a legendary hero clearly outweighs a rare one.
    func testRarerIsStronger() {
        func power(_ rarity: Rarity) -> Double {
            let heroes = Roster.of(rarity).filter { !$0.isBoss }
            let powers = heroes.map { data -> Double in
                var hero = Hero(id: "x", kind: data.id, stars: 6, level: 60, joined: Date(timeIntervalSince1970: 0))
                hero.level = 60
                return Sheet(hero, gear: []).power
            }
            return powers.reduce(0, +) / Double(max(1, powers.count))
        }
        let rare = power(.rare), epic = power(.epic), legendary = power(.legendary), mythic = power(.mythic)
        XCTAssertGreaterThan(epic, rare * 1.08)
        XCTAssertGreaterThan(legendary, epic * 1.08)
        XCTAssertGreaterThan(mythic, legendary * 1.06)
    }

    /// Stars and levels grow a hero to its base, never past it.
    func testGrowth() {
        XCTAssertEqual(Growth.factor(stars: 6, level: 60), 1, accuracy: 0.0001)
        XCTAssertLessThan(Growth.factor(stars: 1, level: 1), 0.2)
        var top = 0.0
        for stars in 1...6 {
            var last = 0.0
            for level in 1...Growth.cap(stars: stars) {
                let f = Growth.factor(stars: stars, level: level)
                XCTAssertGreaterThanOrEqual(f, last)
                last = f
            }
            XCTAssertGreaterThan(last, top, "a new star goes further than the last")
            top = last
        }
    }

    /// Skill books make a skill better, never worse.
    func testSkillLevels() {
        for data in Roster.all.prefix(200) {
            for skill in data.skills {
                let top = skill.at(level: skill.upgrades.count + 1)
                XCTAssertLessThanOrEqual(top.cooldown, skill.cooldown)
            }
        }
    }

    /// Gear adds to a hero, and a complete set gives its bonus.
    func testGearCounts() {
        let data = Roster.of(.epic)[0]
        let hero = Hero(id: "x", kind: data.id, stars: 6, level: 60, joined: Date(timeIntervalSince1970: 0))
        var dice = Dice(5)
        let pieces = [Slot.weapon, .helmet, .shield, .gloves].enumerated().map { Piece.make(id: "p\($0.offset)", slot: $0.element, set: .haste, faction: nil, rarity: .legendary, stars: 6, dice: &dice) }
        let bare = Sheet(hero, gear: []), dressed = Sheet(hero, gear: pieces)
        XCTAssertGreaterThan(dressed.stats[.attack], bare.stats[.attack])
        XCTAssertGreaterThan(dressed.stats[.speed], bare.stats[.speed])
        XCTAssertEqual(dressed.sets[.haste], 2)
    }
}
