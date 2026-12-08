import XCTest
@testable import HeroTokenBar

final class GuildTests: XCTestCase {
    private let now = Sample.now

    // MARK: Gear

    func testRarityAndDepthMakeBetterItems() {
        func power(_ rarity: Rarity, _ level: Int) -> Double { Item(id: "", base: "sword", level: level, rarity: rarity).mains[0].1 }
        XCTAssertGreaterThan(power(.rare, 20), power(.common, 20))
        XCTAssertGreaterThan(power(.common, 30), power(.common, 20))
        XCTAssertEqual(Rarity.allCases.map(\.affixes), [0, 1, 2, 3, 4, 5])
    }

    func testAnItemFarAboveTheHeroHoldsBack() {
        let sword = Item(id: "", base: "sword", level: 80, rarity: .rare)
        XCTAssertEqual(sword.mains(heroLevel: 72)[0].1, sword.mains[0].1)
        XCTAssertLessThan(sword.mains(heroLevel: 30)[0].1, sword.mains[0].1 / 3)
        XCTAssertGreaterThan(sword.mains(heroLevel: 31)[0].1, sword.mains(heroLevel: 30)[0].1)
    }

    func testDropsKeepTheirPromises() {
        var dice = Dice(11), state = Sample.guild()
        for i in 0..<600 {
            let heroClass = HeroClass.allCases[i % 12]
            let item = LootMaker.item(level: 40, luck: 50, atLeast: i % 2 == 0 ? .rare : .common, for: heroClass, state: &state, dice: &dice)
            XCTAssertTrue(item.kind.fits(heroClass))
            if i % 2 == 0 { XCTAssertGreaterThanOrEqual(item.rarity, .rare) }
            XCTAssertEqual(Set(item.affixes.map(\.kind)).count, item.affixes.count, "a property twice on one item")
            XCTAssertTrue(item.affixes.allSatisfy { $0.kind.entry.slots.contains(item.slot) && (0...1).contains($0.roll) })
            XCTAssertEqual(item.affixes.count, item.uniqueID == nil ? item.rarity.affixes : item.rarity.affixes - 1)
        }
    }

    func testALegendaryComesInTheEnd() {
        var dice = Dice(5), state = Sample.guild()
        var since = 0, longest = 0
        for _ in 0..<3000 {
            let item = LootMaker.item(level: 10, luck: -80, for: .warden, state: &state, dice: &dice)
            since = item.rarity >= .legendary ? 0 : since + 1
            longest = max(longest, since)
        }
        XCTAssertLessThan(longest, LootMaker.patience)
    }

    func testLuckHelpsTheRareOnes() {
        func share(_ luck: Double) -> Double {
            let weights = LootMaker.weights(luck: luck)
            return weights.filter { $0.0 >= .epic }.reduce(0) { $0 + $1.1 } / weights.reduce(0) { $0 + $1.1 }
        }
        XCTAssertGreaterThan(share(100), share(0) * 1.8)
    }

    func testAFindGoesToWhomItHelpsElseToTheForge() {
        var delver = Delver(Sample.guild(), now: now)
        let warden = delver.state.index("pell")!
        var blade = Item(id: "new", base: "longsword", level: 10, rarity: .rare)
        delver.receive(blade)
        XCTAssertEqual(delver.state.heroes[warden][.weapon]?.id, "new")
        XCTAssertGreaterThan(delver.state.essence, 0, "the old common sword was salvaged")
        let essence = delver.state.essence
        blade.id = "worse"
        blade.level = 1
        blade.rarity = .fine
        delver.receive(blade)
        XCTAssertFalse(delver.state.stash.contains { $0.id == "worse" })
        XCTAssertGreaterThan(delver.state.essence, essence)
        blade.id = "kept"
        blade.rarity = .epic
        delver.receive(blade)
        XCTAssertTrue(delver.state.stash.contains { $0.id == "kept" } || delver.state.heroes[warden][.weapon]?.id == "kept")
    }

    func testALockedItemStaysOnTheHeroAndOutOfTheForge() {
        var delver = Delver(Sample.guild(), now: now)
        let k = delver.state.index("pell")!
        delver.state.heroes[k].gear["weapon"]!.isLocked = true
        let old = delver.state.heroes[k][.weapon]!.id
        delver.receive(Item(id: "better", base: "longsword", level: 60, rarity: .legendary))
        XCTAssertEqual(delver.state.heroes[k][.weapon]?.id, old)
    }

    func testAFullArmorySalvagesItsLeast() {
        var delver = Delver(Sample.guild(), now: now)
        delver.state.steward.equips = false
        for i in 0..<delver.state.stashSize { delver.store(Item(id: "s\(i)", base: "scythe", level: 50, rarity: .epic)) }
        delver.store(Item(id: "poor", base: "scythe", level: 1, rarity: .rare))
        XCTAssertEqual(delver.state.stash.count, delver.state.stashSize)
        XCTAssertFalse(delver.state.stash.contains { $0.id == "poor" })
    }

    func testTemperingAsksForEssenceAndStopsAtTheForge() {
        var delver = Delver(Sample.guild(), now: now)
        delver.state.stash = [Item(id: "x", base: "sword", level: 5, rarity: .rare)]
        XCTAssertFalse(delver.temper("x"))
        delver.state.essence = 1e6
        for _ in 0..<10 { delver.temper("x") }
        XCTAssertEqual(delver.state.stash[0].temper, Hall.temperCap(0))
    }

    func testSetsCountTheirPieces() {
        var hero = Sample.hero(.warden)
        let base = Sheet(hero).stats[.armor]
        for (i, slot) in GearSet.slots.enumerated() {
            hero.gear[slot.rawValue]!.setID = "sunkenBulwark"
            XCTAssertEqual(hero.sets.first?.pieces, i + 1)
        }
        XCTAssertGreaterThan(Sheet(hero).stats[.armor], base)
    }

    // MARK: Heroes

    func testLevelsComeSlowerAndSlower() {
        func kills(_ level: Int) -> Double { Hero.xpNeeded(level: level) / DelveRules.xp(depth: Double(level)) }
        XCTAssertGreaterThan(kills(50), kills(10) * 3)
        var hero = Sample.hero(.bard, level: 1)
        XCTAssertEqual(hero.gain(xp: Hero.xpNeeded(level: 1)), 1)
        XCTAssertEqual(hero.level, 2)
        XCTAssertEqual(hero.gain(xp: .infinity), 0, "a broken number must not raise anyone")
    }

    func testTalentsOpenAtTheirLevelAndCount() {
        var hero = Sample.hero(.warden, level: 4)
        XCTAssertTrue(hero.openTiers.isEmpty)
        hero.talents[0] = 1
        XCTAssertNil(hero.chosenTalent(0), "chosen too soon, it waits")
        hero.level = 5
        XCTAssertEqual(hero.chosenTalent(0)?.name.en, "Iron Constitution")
        var bare = hero
        bare.talents[0] = nil
        XCTAssertEqual(bare.openTiers, [0])
        XCTAssertGreaterThan(Sheet(hero).stats[.health], Sheet(bare).stats[.health])
    }

    func testAnAuraReachesTheFourOnce() {
        var bard = Sample.hero(.bard, level: 60), mage = Sample.hero(.pyromancer, level: 60)
        bard.talents = [nil, nil, nil, 1]
        mage.talents = [nil, nil, nil, nil]
        // Ten from the song, four from two of the same origin.
        let alone = Company([mage], shared: []), together = Company([mage, bard], shared: [])
        XCTAssertEqual(together.sheets[0].stats[.damage], alone.sheets[0].stats[.damage] + 14, accuracy: 0.001)
        XCTAssertEqual(together.sheets[1].stats[.damage], Sheet(bard).stats[.damage] + 14, accuracy: 0.001, "its own singer hears it once")
    }

    func testTheStewardSendsAFrontAndAHealer() {
        let heroes = HeroClass.allCases.map { Sample.hero($0, level: 20, rarity: .common, geared: false) }
        let chosen = Muster(heroes, stash: []).heroes.map(\.heroClass)
        XCTAssertEqual(chosen.count, 4)
        XCTAssertTrue(chosen.contains { $0.role == .tank })
        XCTAssertTrue(chosen.contains { $0.role == .healer })
        XCTAssertEqual(Set(chosen).count, 4)
    }

    private func outfit(_ heroClass: HeroClass, level: Int, rarity: Rarity, tag: String) -> [Item] {
        var dice = Dice(Dice.hash(tag), 5)
        return Slot.allCases.map { LootMaker.item(level: level, rarity: rarity, for: heroClass, slot: $0, id: "\(tag)\($0.rawValue)", dice: &dice) }
    }

    private func belongings(_ state: GuildState) -> [String] { (state.stash.map(\.id) + state.heroes.flatMap { $0.gear.values.map(\.id) }).sorted() }

    /// Of two wardens, the better born stays home when the other is bound to a treasure: the gear is looked at first.
    func testTheBestFourAreTheBestOnceDressed() {
        var state = Sample.guild()
        let gifted = Sample.hero(.warden, level: 30, rarity: .epic)
        var bound = Sample.hero(.warden, level: 30, rarity: .fine, seed: 3)
        bound.id = "bound"
        state.heroes = [gifted, bound] + [HeroClass.cleric, .pyromancer, .ranger].map { Sample.hero($0, level: 30) }
        state.company = state.heroes.map(\.id).filter { $0 != "bound" }
        state.stash = []
        XCTAssertGreaterThan(StewardMind.promise(gifted), StewardMind.promise(bound))
        for item in outfit(.warden, level: 38, rarity: .mythic, tag: "treasure") {
            state.heroes[1][item.slot] = item
            state.heroes[1][item.slot]?.isLocked = true
        }
        let before = belongings(state)
        var delver = Delver(state, now: now)
        delver.compose(dressing: true, isThorough: true)
        XCTAssertTrue(delver.state.company.contains("bound"))
        XCTAssertEqual(delver.state.company.count, 4)
        XCTAssertEqual(belongings(delver.state), before, "nothing is lost on the way")
    }

    /// What sleeps on a hero at home serves those who go; a locked piece does not move.
    func testThoseAtHomeLendTheirGear() {
        for isLocked in [false, true] {
            var state = Sample.guild()
            let four = [HeroClass.warden, .cleric, .pyromancer, .ranger].map { Sample.hero($0, level: 30) }
            var idle = Sample.hero(.warden, level: 1, rarity: .common, geared: false, seed: 4)
            idle.id = "idle"
            for item in outfit(.warden, level: 34, rarity: .mythic, tag: "idle") {
                idle[item.slot] = item
                idle[item.slot]?.isLocked = isLocked
            }
            state.heroes = four + [idle]
            state.company = four.map(\.id)
            state.stash = []
            let before = belongings(state)
            var delver = Delver(state, now: now)
            delver.compose(dressing: true, isThorough: true)
            XCTAssertFalse(delver.state.company.contains("idle"))
            let lent = delver.state.marching.flatMap { $0.gear.values }.filter { $0.id.hasPrefix("idle") }.count
            if isLocked { XCTAssertEqual(lent, 0) } else { XCTAssertGreaterThanOrEqual(lent, 5) }
            XCTAssertEqual(belongings(delver.state), before)
        }
    }

    /// The four chosen go further than those who marched before, on draws they were not chosen with, and asking again
    /// changes little.
    func testTheChosenFourGoFurther() {
        var before = 0.0, once = 0.0, twice = 0.0
        for seed in 1...4 {
            let state = Sample.walk(Sample.guild(seed % 3, seed: UInt64(seed)), rooms: 220)
            let level = Double(state.marching.map(\.level).max()!)
            func reach(_ state: GuildState) -> Double {
                [1.4, 1.7, 2, 2.3].reduce(0) { $0 + Trial(shared: state.sharedPerks(at: now), seed: 777).score(state.marching, depth: level * $1, runs: 10) } / 16
            }
            before += reach(state)
            var delver = Delver(state, now: now)
            delver.compose(dressing: true, isThorough: true)
            XCTAssertEqual(belongings(delver.state), belongings(state))
            once += reach(delver.state)
            delver.compose(dressing: true, isThorough: true)
            twice += reach(delver.state)
        }
        XCTAssertGreaterThan(once, before - 0.005)
        XCTAssertEqual(twice, once, accuracy: 0.05)
    }

    /// A player who dresses the heroes alone keeps their choices when the steward only picks the four.
    func testNothingChangesHandsWhenThePlayerDressesThem() {
        var state = Sample.walk(Sample.guild(), rooms: 120)
        state.steward.equips = false
        var delver = Delver(state, now: now)
        delver.compose()
        for hero in state.heroes { XCTAssertEqual(delver.state.hero(hero.id)?.gear, hero.gear) }
        XCTAssertEqual(delver.state.stash, state.stash)
    }

    // MARK: The lantern

    private func lit(_ flames: [Flame: Int], seed: UInt64 = 7) -> Delver {
        var state = Sample.guild(seed: seed)
        state.flames = Dictionary(uniqueKeysWithValues: flames.map { ($0.key.rawValue, $0.value) })
        return Delver(state, now: now)
    }

    func testAFlameBringsSomeoneWhoWaitsToBeGreeted() {
        var delver = Delver(Sample.guild(), now: now)
        let first = delver.call(.plain), second = delver.call(.plain)
        XCTAssertNil(delver.call(.plain), "no flame, no one")
        XCTAssertEqual(delver.state.calls.unseen, [first!, second!])
        XCTAssertEqual(delver.state.heroes.count, 4)
        XCTAssertEqual(delver.state.company.count, 4, "the table fills first")
        XCTAssertTrue(delver.state.heroes.contains { $0.heroClass.role == .tank } && delver.state.heroes.contains { $0.heroClass.role == .healer })
        // The same guild calls the same people.
        var again = Delver(Sample.guild(), now: now)
        XCTAssertEqual(again.call(.plain), first)
    }

    func testTheLanternKeepsItsPromises() {
        for seed in 1...12 {
            var delver = lit([.plain: 400], seed: UInt64(seed)), sinceEpic = 0, sinceLegendary = 0
            for _ in 0..<400 {
                let rarity = delver.call(.plain)!.who.rarity
                sinceEpic = rarity >= .epic ? 0 : sinceEpic + 1
                sinceLegendary = rarity >= .legendary ? 0 : sinceLegendary + 1
                XCTAssertLessThan(sinceEpic, Calling.epicPatience)
                XCTAssertLessThan(sinceLegendary, Calling.legendaryPatience(tavern: 0))
            }
        }
        var golden = lit([.gold: 60])
        for _ in 0..<60 { XCTAssertGreaterThanOrEqual(golden.call(.gold)!.who.rarity, .epic) }
        for grade in Flame.allCases { XCTAssertEqual(Calling.odds(grade, tavern: 9).reduce(0) { $0 + $1.1 }, 100, accuracy: 0.001) }
    }

    /// The best are rare: after a hundred calls, a few legends at most.
    func testLegendsStayRare() {
        var legends = 0, mythics = 0
        for seed in 1...40 {
            var delver = lit([.plain: 100], seed: UInt64(seed))
            for _ in 0..<100 {
                let rarity = delver.call(.plain)!.who.rarity
                if rarity == .legendary { legends += 1 } else if rarity == .mythic { mythics += 1 }
            }
        }
        XCTAssertTrue((40...140).contains(legends), "\(legends)")
        XCTAssertTrue((2...40).contains(mythics), "\(mythics)")
    }

    func testAWishIsHeardTheSecondTimeAtTheLatest() {
        let wish = Cast.of(.legendary)[4]
        for seed in 1...20 {
            var delver = lit([.gold: 200], seed: UInt64(seed)), legends: [String] = []
            delver.state.calls.wish = wish.id
            while legends.count < 2, let called = delver.call(.gold) { if called.who.rarity == .legendary { legends.append(called.figure) } }
            XCTAssertTrue(legends.contains(wish.id), "\(legends)")
        }
    }

    func testAFamiliarFaceAwakensSixTimesThenLeavesCrests() {
        var delver = Delver(Sample.guild(), now: now)
        let pell = Cast.byID["pell"]!, heroes = delver.state.heroes.count, weak = Sheet(delver.state.hero("pell")!).stats[.health]
        for i in 1...Hero.starCap {
            let called = delver.welcome(pell, grade: .plain)
            XCTAssertFalse(called.isNew)
            XCTAssertEqual(called.stars, i)
            XCTAssertEqual(called.crests, 0)
        }
        XCTAssertGreaterThan(Sheet(delver.state.hero("pell")!).stats[.health], weak * 1.15)
        let crests = delver.state.crests, last = delver.welcome(pell, grade: .plain)
        XCTAssertEqual(last.stars, Hero.starCap)
        XCTAssertEqual(last.crests, Calling.leftover(pell.rarity))
        XCTAssertEqual(delver.state.crests, crests + last.crests)
        XCTAssertEqual(delver.state.heroes.count, heroes)
        delver.state.crests = 100_000
        XCTAssertFalse(delver.awaken("pell"), "nothing more to awaken")
    }

    func testAPactCallsByName() {
        var delver = Delver(Sample.guild(), now: now)
        let figure = Cast.of(.mythic)[2]
        delver.state.crests = Calling.pactCost(.mythic) - 1
        XCTAssertNil(delver.makePact(figure.id))
        delver.state.crests += 1
        XCTAssertEqual(delver.makePact(figure.id)?.figure, figure.id)
        XCTAssertEqual(delver.state.crests, 0)
        XCTAssertTrue(delver.state.heroes.contains { $0.cast == figure.id })
        delver.state.crests = 100_000
        XCTAssertNil(delver.makePact(figure.id), "there is only one of each")
    }

    /// However often a rare hero answers, a legend stays a legend.
    func testRankOutweighsAwakenings() {
        for heroClass in HeroClass.allCases {
            var rare = Sample.hero(heroClass, level: 50), legend = Sample.hero(heroClass, level: 50, rarity: .legendary)
            rare.stars = Hero.starCap
            legend.gear = rare.gear
            XCTAssertGreaterThan(StewardMind.promise(legend), StewardMind.promise(rare), "\(heroClass)")
        }
    }

    /// A better born hero who arrives behind is told to be worth the training, by name.
    func testWhoIsWorthTraining() {
        let team = [HeroClass.warden, .reaver, .pyromancer, .cleric].map { Sample.hero($0, level: 30) }
        let epic = Sample.hero(.shadowblade, level: 20, rarity: .epic, geared: false), plain = Sample.hero(.shadowblade, level: 20, geared: false)
        XCTAssertFalse(StewardMind.outgrown(by: epic, team).isEmpty)
        XCTAssertTrue(StewardMind.outgrown(by: plain, team).isEmpty, "an ordinary hero outgrows no one")
        var late = epic
        late.level = 60
        XCTAssertEqual(StewardMind.outgrown(by: epic, team).map(\.id), StewardMind.outgrown(by: late, team).map(\.id), "levels do not count, only what they were born with")
    }

    func testTwoOfTheSameOriginResonate() {
        let crown = Cast.all.filter { $0.origin == .crown }.prefix(2).map { Hero(id: $0.id, cast: $0.id) }
        XCTAssertEqual(Origin.resonances(Array(crown)).map(\.count), [2])
        XCTAssertTrue(Origin.resonances([crown[0]]).isEmpty)
        for origin in Origin.allCases {
            XCTAssertTrue(origin.resonance(1).isEmpty)
            XCTAssertEqual(origin.resonance(4).count, origin.resonance(2).count)
        }
        XCTAssertGreaterThan(Company(Array(crown), shared: []).sheets[0].stats[.toughness], Company([crown[0]], shared: []).sheets[0].stats[.toughness])
    }

    /// The best born must be worth a place however late they come: they start close behind, take it, and catch up by fighting.
    func testALateRecruitTakesTheirPlace() {
        var state = Sample.walk(Sample.guild(), rooms: 300)
        let best = state.marching.map(\.level).max()!
        XCTAssertEqual(Delver(state, now: now).newcomerLevel, best - 4)
        var star = Sample.hero(.cleric, level: 1, rarity: .mythic, geared: false, seed: 9)
        star.id = "star"
        star.level = Delver(state, now: now).newcomerLevel
        state.heroes.append(star)
        state = Sample.walk(state, rooms: 150)
        XCTAssertGreaterThanOrEqual(state.hero("star")!.level, state.marching.map(\.level).max()! - 1)
        XCTAssertTrue(state.company.contains("star"), "\(state.marching.map { ($0.heroClass, $0.level, $0.rarity) })")
    }

    // MARK: Choices

    func testTheStewardWaitsAsLongAsAsked() {
        var state = Sample.guild()
        state.heroes[0].level = 5
        state.waiting["talent:pell"] = now
        state.steward.patience = 12
        var delver = Delver(state, now: now.addingTimeInterval(11 * 3600))
        delver.settleChoices()
        XCTAssertNil(delver.state.heroes[0].talents[0])
        delver = Delver(state, now: now.addingTimeInterval(13 * 3600))
        delver.settleChoices()
        XCTAssertNotNil(delver.state.heroes[0].talents[0])
        state.steward.decides = false
        delver = Delver(state, now: now.addingTimeInterval(1e6))
        delver.settleChoices()
        XCTAssertNil(delver.state.heroes[0].talents[0])
        XCTAssertNotNil(delver.state.flames["plain"])
    }

    /// Meeting a hero is the player's moment: without them, only an empty place is filled.
    func testFlamesWaitForThePlayer() {
        var state = Sample.guild()
        state.flames = ["plain": 5]
        state.waiting["flame"] = now
        var delver = Delver(state, now: now.addingTimeInterval(1e6))
        delver.settleChoices()
        XCTAssertEqual(delver.state.heroes.count, 4)
        XCTAssertEqual(delver.state.flameTotal, 3)
        delver.settleChoices()
        XCTAssertEqual(delver.state.flameTotal, 3)
    }

    func testRelicsRankUpWithCopies() {
        var delver = Delver(Sample.guild(), now: now)
        for _ in 0..<4 { delver.gainRelic("whetstone") }
        XCTAssertEqual(delver.state.relics["whetstone"]?.rank, 3)
        XCTAssertEqual(delver.state.carried, ["whetstone"])
        XCTAssertGreaterThan(Relic.factor(rank: 10), Relic.factor(rank: 9))
    }

    /// The home page lists all that waits for the player, and nothing that does not.
    func testWhatWaitsIsListedOnce() {
        var state = Sample.guild()
        state.gold = 0
        XCTAssertEqual(Set(Decision.open(state)), [.summon(2), .path(floor: state.delve.fork!.floor)])
        state.delve.boonOffer = ["gale"]
        XCTAssertTrue(Decision.open(state).contains(.blessing))
        state.delve.boonOffer = []
        state.delve.fork!.choice = state.delve.fork!.options[0]
        state.flames = [:]
        XCTAssertTrue(Decision.open(state).isEmpty)
        state.heroes[0].level = 5
        XCTAssertEqual(Decision.open(state), [.talent(hero: "pell")])
        state.heroes[0].talents[0] = 1
        state.gold = 1e6
        XCTAssertEqual(Decision.open(state).filter(\.isWaiting), [])
        XCTAssertEqual(Decision.open(state).count, 1, "gold to spend is a hint")
    }

    // MARK: Board, deeds, bestiary

    func testABountyIsPaidOnceAndAllThreeBringAFlame() {
        var state = Sample.guild()
        state.board.bounties = [Bounty(id: "a", goal: .kills, target: 3), Bounty(id: "b", goal: .rooms, target: 1), Bounty(id: "c", goal: .items, target: 1)]
        let flames = state.flameTotal
        var delver = Delver(state, now: now)
        delver.progress(.kills, by: 2)
        XCTAssertEqual(delver.state.gold, state.gold)
        delver.progress(.kills, by: 5)
        let paid = delver.state.gold
        XCTAssertGreaterThan(paid, state.gold)
        delver.progress(.kills, by: 5)
        XCTAssertEqual(delver.state.gold, paid)
        delver.progress(.rooms, by: 1)
        delver.progress(.items, by: 1)
        XCTAssertEqual(delver.state.flameTotal, flames + 1)
    }

    func testEveryBountyGoalCanMove() {
        // Over a long walk, each goal the board may ask for is counted somewhere.
        var seen: Set<String> = []
        var state = Sample.guild()
        for goal in [Bounty.Goal.kills, .rooms, .floors, .treasures, .elites, .gold, .springs, .items, .slay(.vermin)] {
            state.board = BountyBoard(day: Delver.day(now.addingTimeInterval(300)), bounties: [Bounty(id: "x", goal: goal, target: 1)])
            let after = Sample.walk(state, rooms: 60)
            if case .bounty = after.journal.first(where: { if case .bounty = $0.kind { return true }; return false })?.kind { seen.insert("\(goal)") } else { XCTFail("\(goal) never moves") }
        }
        XCTAssertEqual(seen.count, 9)
    }

    func testDeedsAreRewardedStepByStep() {
        var delver = Delver(Sample.guild(), now: now)
        delver.state.tally["kills"] = 300
        delver.checkFeats()
        XCTAssertEqual(delver.state.tally.feats["kills"], 2)
        let crests = delver.state.crests
        delver.checkFeats()
        XCTAssertEqual(delver.state.crests, crests)
        XCTAssertNil(Feat.byID["classes"]!.threshold(40), "twelve classes, then nothing more to ask")
        XCTAssertEqual(Feat.byID["bestiary"]!.threshold(5), 100)
    }

    func testTheBestiaryLearnsAndRewards() {
        XCTAssertEqual([0, 9, 10, 50, 250].map { Bestiary.knowledge(kills: $0, isBoss: false) }, [0, 0, 1, 2, 3])
        XCTAssertEqual([0, 1, 3, 8].map { Bestiary.knowledge(kills: $0, isBoss: true) }, [0, 1, 2, 3])
        var delver = Delver(Sample.guild(), now: now)
        let page = Bestiary.creatures(of: .cellars), last = page.last!
        func study(_ creatures: [Monster], _ variant: Variant? = nil) { delver.study(creatures.map { ($0, variant) }) }
        study(page.dropLast())
        XCTAssertTrue(delver.state.tally.pages.isEmpty)
        let flames = delver.state.count(.plain)
        study([last], .strange)
        XCTAssertEqual(delver.state.tally.pages, [Bestiary.key(.cellars, .met)])
        XCTAssertEqual(delver.state.count(.plain), flames + 1)
        XCTAssertEqual(delver.state.tally.strange, [last.id: 1])
        XCTAssertTrue(delver.notices.contains(.variant(last.id, .strange)))
        XCTAssertTrue(delver.state.sharedPerks(at: now).contains(.aura(.damage, Bestiary.lore)))
        for _ in 0..<9 { study(page) }
        XCTAssertTrue(delver.state.tally.pages.contains(Bestiary.key(.cellars, .studied)))
        study(page, .strange)
        XCTAssertTrue(delver.state.tally.pages.contains(Bestiary.key(.cellars, .strange)))
        XCTAssertEqual(delver.state.relicOffers.count, 1)
        let crests = delver.state.crests
        study([last], .gilded)
        XCTAssertEqual(delver.state.crests, crests + Variant.gilded.crests.first)
        study([last], .gilded)
        XCTAssertEqual(delver.state.crests, crests + Variant.gilded.crests.first + Variant.gilded.crests.again)
        XCTAssertEqual(delver.state.tally.slain(.gilded, last.id), 2)
    }

    /// Some are met every day, others once in a long while; hunting brings them closer.
    func testSomeCreaturesAreRare() {
        let state = Sample.walk(Sample.guild(), rooms: 900)
        func met(_ rarity: Rarity) -> Int { Monster.all.filter { !$0.isBoss && $0.rarity == rarity }.reduce(0) { $0 + (state.tally.kills[$1.id] ?? 0) } }
        XCTAssertGreaterThan(met(.common), met(.fine))
        XCTAssertGreaterThan(met(.fine), met(.rare) * 4)
        XCTAssertGreaterThan(met(.rare), met(.epic))
        var dice = Dice(5), counts: [Variant: Int] = [:]
        for _ in 0..<200_000 { if let variant = Variant.draw(luck: 0, factor: 1, &dice) { counts[variant, default: 0] += 1 } }
        for variant in Variant.allCases { XCTAssertEqual(Double(counts[variant] ?? 0), 200_000 / variant.oneIn, accuracy: 200_000 / variant.oneIn * 0.5, "\(variant)") }
    }

    func testAKnownMonsterFallsFaster() {
        let rat = Monster.byID["cheeseRat"]!
        XCTAssertLessThan(DelveRules.foe(rat, depth: 10, knowledge: 3).stats[.toughness], DelveRules.foe(rat, depth: 10).stats[.toughness])
    }

    // MARK: Ages

    func testANewAgeKeepsWhatItSays() {
        var state = Sample.walk(Sample.guild(), rooms: 200)
        state.delve.record = 80
        state.relics = ["whetstone": OwnedRelic(rank: 2)]
        state.hall = ["forge": 4]
        let heirloom = state.heroes.first { $0[.weapon] != nil }![.weapon]!
        var delver = Delver(state, now: now)
        delver.beginAge(keeping: [heirloom.id])
        let after = delver.state
        XCTAssertEqual(after.age, 2)
        XCTAssertEqual(after.embers, Delver.embers(record: 80))
        XCTAssertEqual(after.delve.floor, 1)
        XCTAssertEqual(after.heroes.map(\.id), state.heroes.map(\.id))
        XCTAssertTrue(after.heroes.allSatisfy { $0.level == 1 })
        XCTAssertEqual(after.relics, state.relics)
        XCTAssertEqual(after.hall, state.hall)
        XCTAssertEqual(after.tally.kills, state.tally.kills)
        let left = after.heroes.flatMap { $0.gear.values } + after.stash
        XCTAssertEqual(left.map(\.id), [heirloom.id])
        XCTAssertLessThan(after.gold, state.gold / 2, "only what the deed itself pays")
        // And the new age can be walked.
        XCTAssertGreaterThan(Sample.walk(after, rooms: 60).delve.floor, 3)
    }

    func testNoAgeBeforeItsTime() {
        var state = Sample.guild()
        state.delve.record = Delver.ageOpensAt - 1
        var delver = Delver(state, now: now)
        delver.beginAge(keeping: [])
        XCTAssertEqual(delver.state, state)
        XCTAssertGreaterThan(Delver.embers(record: 200), Delver.embers(record: 100) * 2)
    }

    func testEveryAgeGoesFurther() {
        func depth(_ sky: [String: Int]) -> Int {
            var state = Sample.guild()
            state.sky = sky
            return Sample.walk(state, rooms: 600).bestEver
        }
        XCTAssertGreaterThan(depth(["sword": 6, "bear": 6, "owl": 6]), depth([:]))
    }

    func testTheRiftOnlyTwistsBattles() {
        for week in 1...52 {
            let twists = Rift.twists(week: "2026-W\(week)")
            XCTAssertFalse(twists.isEmpty)
            for perk in twists {
                switch perk {
                case .aura, .foes: break
                default: XCTFail("\(perk) means nothing where there are only battles")
                }
            }
        }
    }

    func testTheWeeksOmensAreSharedAndChange() {
        let week = Omen.pair(week: "2026-W50")
        XCTAssertEqual(week, Omen.pair(week: "2026-W50"))
        XCTAssertEqual(week.count, 2)
        XCTAssertGreaterThan(Set((1...20).map { Omen.pair(week: "2026-W\($0)").map(\.id) }).count, 10)
    }
}
