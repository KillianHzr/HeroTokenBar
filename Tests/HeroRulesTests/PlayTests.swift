import XCTest
@testable import HeroRules

final class PlayTests: XCTestCase {
    static let start = Date(timeIntervalSince1970: 1_796_600_000)

    func fresh(_ seed: UInt64 = 7) -> Account { Play.found(name: "Test", starter: Play.starters[0], seed: seed, now: PlayTests.start) }

    func testFounding() {
        let account = fresh()
        XCTAssertEqual(account.heroes.count, 4)
        XCTAssertTrue(account.heroes.contains { $0.kind == Play.starters[0] })
        XCTAssertEqual(account.team(.campaign(.first)).count, 4)
        for key in KeyKind.allCases { XCTAssertEqual(account.wallet[.key(key)], Double(key.cap)) }
        for starter in Play.starters { XCTAssertNotNil(Roster.byID[starter], starter) }
        XCTAssertEqual(Set(Play.starters.compactMap { Roster.byID[$0]?.affinity }).count, 4, "one starter per affinity")
    }

    /// Same account, same moment, same tokens: same result.
    func testPlayIsDeterministic() {
        func run() -> Account {
            var play = Play(fresh(), now: PlayTests.start.addingTimeInterval(600))
            play.burn(tokens: 50e6, pace: 300e6)
            play.tend(Moment.of(PlayTests.start.addingTimeInterval(600), calendar: Calendar(identifier: .gregorian)))
            play.summon(.ancient, times: 3)
            return play.account
        }
        XCTAssertEqual(run(), run())
    }

    /// Tokens make energy, never lost; the steward spends it on battles and stops when it is gone.
    func testTheStewardSpendsEnergy() {
        var play = Play(fresh(), now: PlayTests.start.addingTimeInterval(600))
        play.account.energy = 0
        play.burn(tokens: 100e6, pace: 300e6)
        let energy = play.account.energy
        XCTAssertGreaterThan(energy, 100)
        XCTAssertGreaterThanOrEqual(play.account.spare, 0)
        play.tend(Moment.of(play.now, calendar: Calendar(identifier: .gregorian)), budget: 1000)
        XCTAssertLessThan(play.account.energy, 12, "spent down to less than a battle")
        XCTAssertGreaterThan(play.account.tally["battles.campaign"] ?? 0, 10)
        XCTAssertFalse(play.account.campaign.isEmpty, "stages won")
    }

    /// After a dry spell, the rarer heroes come: an epic within sixty ancient shards, whatever the seed.
    func testTheGuaranteeHolds() {
        for seed in 1...40 as ClosedRange<UInt64> {
            var counters: [String: Int] = [:], dice = Dice(seed), last = 0
            for pull in 1...200 {
                if Summoning.call(.ancient, counters: &counters, dice: &dice).rarity >= .epic {
                    XCTAssertLessThanOrEqual(pull - last, 70, "seed \(seed)")
                    last = pull
                }
            }
        }
        // Void shards only call heroes of the void.
        var counters: [String: Int] = [:], dice = Dice(3)
        for _ in 0..<60 { XCTAssertEqual(Summoning.call(.void, counters: &counters, dice: &dice).affinity, .void) }
    }

    /// A hero at its cap takes as many heroes of its stars as it has stars; locked heroes are never eaten.
    func testRankingUp() {
        var play = Play(fresh(), now: PlayTests.start)
        let common = Roster.of(.common).filter { !$0.isGiven }[0].id
        let hero = play.give(common)!, food = (0..<2).map { _ in play.give(common)! }
        XCTAssertFalse(play.rankUp(hero.id, fodder: food.map(\.id)), "not at its cap yet")
        let k = play.account.heroes.firstIndex { $0.id == hero.id }!
        play.account.heroes[k].level = Growth.cap(stars: play.account.heroes[k].stars)
        play.lockHero(food[0].id)
        XCTAssertFalse(play.rankUp(hero.id, fodder: [food[0].id]), "a locked hero is not fodder")
        play.unlockHero(food[0].id)
        XCTAssertTrue(play.rankUp(hero.id, fodder: [food[0].id]))
        XCTAssertEqual(play.account.hero(hero.id)?.stars, 2)
        XCTAssertEqual(play.account.hero(hero.id)?.level, 1)
        XCTAssertNil(play.account.hero(food[0].id))
        XCTAssertNotNil(play.account.hero(food[1].id), "only what was needed was taken")
    }

    /// Ascension costs potions of the hero's affinity, and never goes past its stars.
    func testAscension() {
        var play = Play(fresh(), now: PlayTests.start)
        let hero = play.account.heroes[0], affinity = hero.data.affinity
        XCTAssertFalse(play.ascend(hero.id), "no potions")
        for size in 1...3 { play.account.wallet.add(.potion(affinity, size: size), 500) }
        var steps = 0
        while play.ascend(hero.id) { steps += 1 }
        XCTAssertEqual(steps, min(6, hero.stars))
    }

    /// Upgrading costs gold, sometimes fails, adds or raises a sub-stat every four levels.
    func testUpgrades() {
        var play = Play(fresh(), now: PlayTests.start)
        var dice = Dice(5)
        let piece = Piece.make(id: "p", slot: .boots, set: .haste, faction: nil, rarity: .rare, stars: 5, dice: &dice)
        play.account.pieces.append(piece)
        play.account.wallet.add(.gold, 1e9)
        var tries = 0
        while play.account.piece("p")!.level < 16, tries < 500 { _ = play.upgrade("p"); tries += 1 }
        let done = play.account.piece("p")!
        XCTAssertEqual(done.level, 16)
        XCTAssertGreaterThan(tries, 16, "some tries fail")
        XCTAssertEqual(done.subs.count, 4)
        XCTAssertGreaterThan(done.mainValue, piece.mainValue)
    }

    /// The vault never grows without end: past the kept pieces of a kind, the weakest free ones are sold; worn and locked
    /// pieces stay, and nothing is sold when the player asked for that. (Unsold, 3,000 pieces slowed every tend.)
    func testVaultIsSwept() {
        var play = Play(fresh(), now: PlayTests.start)
        var dice = Dice(9)
        let extra = Play.keptPerSlot + 12
        for k in 0..<extra { play.account.pieces.append(Piece.make(id: "w\(k)", slot: .weapon, set: .haste, faction: nil, rarity: .rare, stars: 1 + k % 6, dice: &dice)) }
        play.account.pieces[0].isLocked = true
        var keep = play
        keep.account.programme.sellsBelow = nil
        keep.sweepVault()
        XCTAssertEqual(keep.account.pieces.filter { $0.slot == .weapon && $0.id.hasPrefix("w") }.count, extra, "told to sell nothing")
        let gold = play.account.wallet[.gold]
        play.sweepVault()
        let free = play.account.pieces.filter { $0.slot == .weapon && $0.wornBy == nil && !$0.isLocked }
        XCTAssertEqual(free.count, Play.keptPerSlot)
        XCTAssertNotNil(play.account.piece("w0"), "a locked piece stays")
        XCTAssertGreaterThan(play.account.wallet[.gold], gold)
    }

    /// The spire ends at its top: floor 121 never opens (the team climbed to 130 and stood a month before a boss past the
    /// top). Its floors rise with the campaign's road.
    func testTheSpireEndsAtItsTop() {
        var play = Play(fresh(), now: PlayTests.start)
        for k in 0..<30 { play.account.campaign[k] = 1 }
        play.account.tower = Tower.floors
        XCTAssertFalse(play.isOpen(.tower(Tower.floors + 1)))
        play.account.tower = Tower.floors - 1
        XCTAssertTrue(play.isOpen(.tower(Tower.floors)))
        for floor in 2...Tower.floors { XCTAssertGreaterThanOrEqual(Tower.tier(floor), Tower.tier(floor - 1)) }
    }

    /// The arena: wins against stronger rivals pay more than against weaker ones.
    func testArenaPoints() {
        XCTAssertGreaterThan(Arena.points(won: true, rating: 1000, against: 1200), Arena.points(won: true, rating: 1000, against: 800))
        XCTAssertLessThan(Arena.points(won: false, rating: 1000, against: 800), 0)
        XCTAssertGreaterThan(Arena.tier(rating: 2500), Arena.tier(rating: 1200))
    }

    /// Missions give once.
    func testMissionsGiveOnce() {
        var play = Play(fresh(), now: PlayTests.start)
        play.claimAll()
        let done = play.account.missions.count, crystals = play.account.wallet[.crystals]
        play.claimAll()
        XCTAssertEqual(play.account.missions.count, done)
        XCTAssertEqual(play.account.wallet[.crystals], crystals)
        XCTAssertEqual(Set(Missions.all.map(\.id)).count, Missions.all.count, "one id each")
    }

    /// The colossus never falls; its chest follows the damage.
    func testTheColossus() {
        XCTAssertEqual(Colossus.chest(0, level: .easy), 0)
        XCTAssertEqual(Colossus.chest(Colossus.Level.easy.chests[5] + 1, level: .easy), 6)
        var play = Play(fresh(), now: PlayTests.start)
        guard case .success(let fought) = play.fight(.colossus(.easy), recording: false) else { return XCTFail() }
        XCTAssertFalse(fought.outcome.won)
        XCTAssertGreaterThan(fought.outcome.dealt.reduce(0, +), 0)
        XCTAssertEqual(play.account.wallet[.key(.colossus)], Double(KeyKind.colossus.cap - 1))
    }

    /// A colossus level that gave no chest is tried again later: the team may have grown. It used to be skipped for good.
    func testTheColossusIsTriedAgain() {
        var account = fresh()
        account.colossus[Colossus.Level.easy.rawValue] = Colossus.Level.easy.chests[5]
        account.colossus[Colossus.Level.normal.rawValue] = 1
        account.lastLoss["colossus.\(Colossus.Level.normal.rawValue)"] = PlayTests.start.addingTimeInterval(-2 * 86_400)
        var play = Play(account, now: PlayTests.start)
        XCTAssertTrue(play.isOpen(.colossus(.normal)))
        play.tend(Moment.of(play.now, calendar: Calendar(identifier: .gregorian)), budget: 50)
        XCTAssertGreaterThan(play.account.colossus[Colossus.Level.normal.rawValue] ?? 0, 1, "the harder level got a new try")
        // The same day, no second try: the other keys go where a chest is sure.
        let normal = play.account.colossus[Colossus.Level.normal.rawValue]
        play.account.wallet.add(.key(.colossus), 2)
        play.tend(Moment.of(play.now, calendar: Calendar(identifier: .gregorian)), budget: 50)
        if Colossus.chest(normal ?? 0, level: .normal) < 1 { XCTAssertEqual(play.account.colossus[Colossus.Level.normal.rawValue], normal) }
    }

    /// Every stage of every mode can be set up, and every boss exists.
    func testEveryPlaceExists() {
        for id in StageID.all { XCTAssertEqual(Campaign.waves(id).count, 3, id.label) }
        for d in Dungeon.allCases {
            XCTAssertNotNil(Roster.byID[d.boss], d.rawValue)
            for stage in [1, 13, 25] { XCTAssertFalse(d.waves(stage).isEmpty) }
        }
        XCTAssertNotNil(Roster.byID[Colossus.unit])
        for floor in [1, 10, 55, 120] { XCTAssertFalse(Tower.waves(floor, month: 24_311).isEmpty) }
        for faction in Faction.all { XCTAssertFalse(Trial.waves(faction: faction.id, stage: 21).flatMap { $0 }.isEmpty, faction.id) }
        let fusion = Fusion.of(month: 24_311)
        XCTAssertEqual(Roster.byID[fusion.result]?.rarity, .legendary)
        XCTAssertEqual(fusion.parts.count, 4)
    }
}

extension Play {
    mutating func lockHero(_ id: String) { if let k = account.heroes.firstIndex(where: { $0.id == id }) { account.heroes[k].isLocked = true } }
    mutating func unlockHero(_ id: String) { if let k = account.heroes.firstIndex(where: { $0.id == id }) { account.heroes[k].isLocked = false } }
}
