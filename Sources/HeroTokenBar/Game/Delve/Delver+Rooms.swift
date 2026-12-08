import Foundation

extension Delver {
    /// A battle about to start, and who it is against.
    struct Encountered {
        var setup: BattleSetup
        var foes: [Monster] = []
        var traits: [EliteTrait] = []
        var rivals: Int?
        /// What each foe is worth, against a plain monster.
        var worth: [Double]
        var depth: Double
    }

    mutating func resolve(_ kind: RoomKind) -> RoomReport {
        var report = RoomReport(kind: kind, biome: place.biome)
        report.hero = state.marching.filter { !$0.isDown }.first?.name
        switch kind {
        case .fight, .elite, .rivals, .guardian, .boss: fight(kind, &report)
        case .treasure: openTreasure(&report)
        case .trap: springTrap(&report)
        case .spring: bathe(&report)
        case .shrine: pray(&report)
        case .encounter: meet(&report)
        }
        return report
    }

    // MARK: Battles

    /// Draws the foes of the room ahead.
    mutating func encounter(_ kind: RoomKind) -> Encountered {
        let company = Company(state, at: now)
        let (biome, floor) = place
        let depth = Double(floor), isHunt = state.hunt != nil
        var dice = dice(5)
        func foe(_ monster: Monster, _ scale: DelveRules.Scale = .plain, _ traits: [EliteTrait] = []) -> Fighter {
            DelveRules.foe(monster, depth: depth, scale: scale, traits: traits, perks: company.foePerks, knowledge: knowledge(monster),
                           variant: Variant.draw(luck: company.luck, factor: isHunt ? Hunt.variantFactor : 1, &dice))
        }
        /// Rare kinds come when they please, a little more to those who hunt for them.
        func pick(_ pool: [Monster]) -> Monster { dice.weighted(pool.map { ($0, $0.frequency * (isHunt && $0.rarity >= .rare ? Hunt.rareFactor : 1)) }) }
        var foes: [Monster] = [], fighters: [Fighter] = [], worth: [Double] = [], traits: [EliteTrait] = []
        var rivals: Int?
        func fill(_ budget: Double) {
            var left = budget
            while left > 0.3, foes.count < 5 {
                let options = biome.data.monsters.filter { $0.archetype.weight <= left + 0.35 }
                guard !options.isEmpty else { break }
                // A crowd has at most two behind the front.
                let back = foes.filter { $0.archetype.row == .back }.count
                let pool = options.filter { $0.archetype.row == .front || back < 2 }
                let monster = pick(pool.isEmpty ? options : pool)
                foes.append(monster)
                fighters.append(foe(monster))
                worth.append(monster.archetype.weight)
                left -= monster.archetype.weight
            }
        }
        let budget = DelveRules.budget(floor: floor) * dice.range(0.82, 1.18)
        switch kind {
        case .elite:
            let leader = pick(biome.data.monsters.filter { $0.archetype != .swarm })
            traits = dice.sample(EliteTrait.allCases, floor > 60 ? 2 : 1)
            foes.append(leader)
            fighters.append(foe(leader, .elite, traits))
            worth.append(2.6)
            fill(budget * 0.4)
        case .guardian:
            let leader = pick(biome.data.monsters.filter { [.brute, .bulwark, .giant, .soldier].contains($0.archetype) })
            traits = dice.sample(EliteTrait.allCases, floor > 40 ? 2 : 1)
            foes.append(leader)
            fighters.append(foe(leader, .guardian, traits))
            worth.append(5)
            fill(budget * 0.35)
        case .boss:
            let boss = isHunt ? quarry(biome) : bossAhead
            foes.append(boss)
            fighters.append(foe(boss, .boss(floor: floor)))
            worth.append(14)
        case .rivals:
            rivals = dice.roll(RivalNames.count)
            for hero in rivalTeam(level: floor, dice: &dice) {
                fighters.append(rival(hero, perks: company.foePerks))
                worth.append(1.6)
            }
        default: fill(budget)
        }
        let setup = BattleSetup(heroes: company.fighters, foes: fighters, seed: dice.next(), flasks: flasks,
                                flaskHealing: company.flaskHealing)
        return Encountered(setup: setup, foes: foes, traits: traits, rivals: rivals, worth: worth, depth: depth)
    }

    func knowledge(_ monster: Monster) -> Int { Bestiary.knowledge(kills: state.tally.kills[monster.id] ?? 0, isBoss: monster.isBoss) }

    private func rivalTeam(level: Int, dice: inout Dice) -> [Hero] {
        let front = HeroClass.allCases.filter { $0.row == .front }, back = HeroClass.allCases.filter { $0.row == .back }
        let size = level < 12 ? 2 : level < 30 ? 3 : 4
        let classes = dice.sample(front, size / 2) + dice.sample(back, size - size / 2)
        return classes.enumerated().map { i, heroClass in
            var hero = LootMaker.hero(rarity: .common, level: level, classes: [heroClass], id: "rival\(i)", now: now, dice: &dice)
            for slot in Slot.allCases {
                hero[slot] = LootMaker.item(level: max(1, level - 2), rarity: dice.weighted([(.fine, 5), (.rare, 4), (.epic, 1)]), for: heroClass,
                                            slot: slot, id: "rival\(i)\(slot.rawValue)", dice: &dice)
            }
            return hero
        }
    }

    private func rival(_ hero: Hero, perks: [Perk]) -> Fighter {
        var fighter = Sheet(hero).fighter(hero)
        // Heroes hit much harder than they can take: between guilds, blows are pulled and wounds count less.
        fighter.stats[.power] *= 0.42
        fighter.stats[.health] *= 0.8
        for perk in perks {
            guard case .foes(let stat, let value) = perk else { continue }
            if stat.isAmount { fighter.stats[stat] *= max(0.1, 1 + value / 100) } else { fighter.stats[stat] += value }
        }
        fighter.health = fighter.stats[.health]
        fighter.face = .rival(hero.cast)
        fighter.isElite = true
        return fighter
    }

    private mutating func fight(_ kind: RoomKind, _ report: inout RoomReport) {
        let met = encounter(kind)
        let outcome = settle(met, &report)
        guard !outcome.won else {
            reward(kind, met, &report)
            return
        }
    }

    /// Plays the battle and writes what it did to everyone.
    mutating func settle(_ met: Encountered, _ report: inout RoomReport) -> BattleOutcome {
        let outcome = Battle.run(met.setup, recording: false)
        report.won = outcome.won
        report.seconds = outcome.duration / 1000
        report.foes = met.foes.map(\.id)
        report.traits = met.traits
        report.rivals = met.rivals
        let company = Company(state, at: now, inRift: report.rift != nil)
        let count = met.setup.heroes.count
        for (i, hero) in company.heroes.enumerated() {
            guard let k = state.index(hero.id) else { continue }
            let share = outcome.health[i] / max(1, met.setup.heroes[i].maxHealth)
            if outcome.won {
                if share <= 0 { report.fallen.append(hero.name) }
                // Whoever fell is dragged along, barely standing.
                state.heroes[k].vitality = share <= 0 ? 0.2 : min(1, share + company.recovery / 100)
            } else {
                state.heroes[k].vitality = 0
            }
            state.heroes[k].kills += outcome.kills[i]
        }
        if let best = (0..<count).max(by: { outcome.dealt[$0] + outcome.healed[$0] < outcome.dealt[$1] + outcome.healed[$1] }) {
            report.hero = company.heroes[best].name
        }
        flasks = outcome.flasksLeft
        let slain = met.worth.indices.filter { outcome.health[count + $0] <= 0 }
        let xp = slain.reduce(0) { $0 + met.worth[$1] } * DelveRules.xp(depth: met.depth) * max(0.1, 1 + company.insight / 100)
        learn(xp, depth: met.depth, &report)
        if !isRehearsal {
            let creatures = slain.filter { met.foes.indices.contains($0) }
            for i in creatures { progress(.slay(met.foes[i].family), by: 1) }
            let odd = creatures.compactMap { i in met.setup.foes[i].variant.map { (met.foes[i].id, $0) } }
            report.variants = Dictionary(odd) { max($0, $1) }
            study(creatures.map { (met.foes[$0], met.setup.foes[$0].variant) })
            state.tally["kills"] += Double(slain.count)
            progress(.kills, by: slain.count)
            battles.append(BattleRecord(id: state.nextEntry, setup: met.setup, report: report, floor: place.floor))
            if battles.count > Delver.battlesKept { battles.removeFirst() }
        }
        return outcome
    }

    /// Experience for those who fight, and a part of it for those in training. The others learn nothing.
    mutating func learn(_ xp: Double, depth: Double, _ report: inout RoomReport) {
        report.gains.xp += xp
        let share = Hall.trainingShare(state.level(.library)), best = state.marching.map(\.level).max() ?? 1
        for i in state.heroes.indices {
            let marches = state.company.contains(state.heroes[i].id)
            let trains = !marches && state.training.contains(state.heroes[i].id)
            guard marches || (trains && !isRehearsal) else { continue }
            let before = state.heroes[i].openTiers.count
            // Trailing behind makes whoever fights learn faster; nobody catches up by staying home.
            let taken = xp * DelveRules.lesson(depth: depth, level: state.heroes[i].level) * (marches ? DelveRules.catchUp(level: state.heroes[i].level, best: best) : share)
            if state.heroes[i].gain(xp: taken) > 0, marches { report.levels[state.heroes[i].name] = state.heroes[i].level }
            if trains, state.heroes[i].level >= best {
                // Level with the others: the place is free again.
                state.training.removeAll { $0 == state.heroes[i].id }
                state.log(.trained(state.heroes[i].cast, level: state.heroes[i].level), at: now)
                notices.append(.trained(state.heroes[i].cast))
            }
            state.tally.raise("level", to: Double(state.heroes[i].level))
            if !isRehearsal, state.heroes[i].openTiers.count > before {
                state.waiting["talent:\(state.heroes[i].id)"] = now
                if marches { notices.append(.talent(state.heroes[i].name)) }
            }
        }
    }

    private mutating func reward(_ kind: RoomKind, _ met: Encountered, _ report: inout RoomReport) {
        let company = Company(state, at: now)
        var dice = dice(6)
        let floor = place.floor
        let worth = met.worth.reduce(0, +)
        // What is unlike its kind never leaves its slayers empty-handed, nor does what nobody ever meets.
        if let variant = met.setup.foes.compactMap(\.variant).max() { find(1, luck: company.luck + 60, atLeast: variant.find, &dice, &report) }
        if let rarest = met.foes.map(\.rarity).max(), rarest >= .rare { find(1, luck: company.luck + 40, atLeast: rarest, &dice, &report) }
        earn(gold: DelveRules.gold(floor: floor) * (0.5 + worth / 2.6) * dice.range(0.8, 1.25) * (1 + company.gold / 100), &report)
        switch kind {
        case .fight:
            if dice.chance(0.2) { find(1, luck: company.luck, &dice, &report) }
        case .elite:
            find(1, luck: company.luck + 30, atLeast: .fine, &dice, &report)
            earn(essence: DelveRules.essence(floor: floor) * 2, &report)
            state.tally["elites"] += 1
            progress(.elites, by: 1)
        case .rivals:
            find(1, luck: company.luck + 20, atLeast: .rare, &dice, &report)
            state.tally["rivals"] += 1
            earn(crests: 1, &report)
        case .guardian:
            find(1, luck: company.luck + 40, atLeast: .fine, &dice, &report)
            if dice.chance(0.5) { find(1, luck: company.luck, &dice, &report) }
            earn(essence: DelveRules.essence(floor: floor) * 4, &report)
            state.tally["elites"] += 1
            progress(.elites, by: 1)
        case .boss:
            find(1, luck: company.luck + 30, atLeast: .rare, level: 2, &dice, &report)
            find(1, luck: company.luck + 20, atLeast: .fine, level: 2, &dice, &report)
            earn(essence: DelveRules.essence(floor: floor) * 10, &report)
            beatBoss(met.foes[0], company, &dice, &report)
        default: break
        }
    }

    private mutating func beatBoss(_ boss: Monster, _ company: Company, _ dice: inout Dice, _ report: inout RoomReport) {
        guard !isRehearsal else { return }
        state.tally["bosses"] += 1
        notices.append(.bossBeaten(boss.id))
        let isFirst = state.hunt == nil && state.delve.floor >= state.delve.record
        if isFirst {
            offerRelics(luck: company.luck, &dice)
            if let flame = DelveRules.flame(floor: state.delve.floor) { give(flame, &report) } else { earn(crests: 2, &report) }
        } else {
            if dice.chance(0.5) { earn(crests: 1, &report) }
            if dice.chance(0.3), let relic = LootMaker.relics(1, luck: company.luck, state: state, dice: &dice).first {
                gainRelic(relic)
                report.gains.relic = relic
            }
        }
    }

    mutating func earn(crests: Int, _ report: inout RoomReport) {
        guard !isRehearsal, crests > 0 else { return }
        state.crests += crests
        report.gains.crests += crests
    }

    mutating func offerRelics(luck: Double, _ dice: inout Dice) {
        let options = LootMaker.relics(3, luck: luck, state: state, dice: &dice)
        state.relicOffers.append(RelicOffer(id: state.makeID("r"), options: options, since: now))
        notices.append(.relicOffer)
    }

    // MARK: Gains

    mutating func earn(gold: Double = 0, essence: Double = 0, _ report: inout RoomReport) {
        let coins = gold > 0 ? max(1, gold.rounded()) : 0, dust = essence > 0 ? max(1, essence.rounded()) : 0
        report.gains.gold += coins
        report.gains.essence += dust
        state.gold += coins
        state.essence += dust
        state.delve.haul.gold += coins
        state.delve.haul.essence += dust
        guard !isRehearsal else { return }
        state.tally["gold"] += coins
        progress(.gold, by: Int(min(coins, 1e15)))
    }

    mutating func find(_ count: Int, luck: Double, atLeast least: Rarity = .common, level: Int = 0, _ dice: inout Dice, _ report: inout RoomReport) {
        for _ in 0..<count {
            let wearer = dice.chance(0.72) && !state.company.isEmpty ? dice.pick(state.marching).heroClass : nil
            let item = LootMaker.item(level: place.floor + level, luck: luck, atLeast: least, for: wearer, state: &state, dice: &dice)
            // A rehearsal finds things too, and puts them on: without them every forecast would be darker than the truth.
            guard !isRehearsal else {
                receive(item)
                continue
            }
            report.gains.items.append(item)
            state.tally["items"] += 1
            progress(.items, by: 1)
            if item.rarity >= .legendary { state.tally["legendaries"] += 1 }
            if let unique = item.uniqueID, state.tally.uniques.insert(unique).inserted { state.tally["uniques"] = Double(state.tally.uniques.count) }
            receive(item)
        }
    }

    mutating func give(_ grade: Flame, _ report: inout RoomReport) {
        guard !isRehearsal else { return }
        report.gains.flames.append(grade.rawValue)
        giveFlame(grade)
    }

    mutating func giveFlame(_ grade: Flame) {
        state.flames[grade.rawValue, default: 0] += 1
        if state.waiting["flame"] == nil { state.waiting["flame"] = now }
        notices.append(.flame(grade))
    }

    // MARK: The other rooms

    private mutating func openTreasure(_ report: inout RoomReport) {
        let company = Company(state, at: now)
        var dice = dice(6)
        earn(gold: DelveRules.gold(floor: state.delve.floor) * 2.5 * dice.range(0.7, 1.5) * (1 + company.gold / 100), &report)
        find(dice.chance(0.25) ? 2 : 1, luck: company.luck + 15, &dice, &report)
        guard !isRehearsal else { return }
        state.tally["treasures"] += 1
        progress(.treasures, by: 1)
    }

    private mutating func springTrap(_ report: inout RoomReport) {
        let company = Company(state, at: now)
        var dice = dice(6)
        report.hazard = state.biome.data.hazard
        let wound = dice.range(10, 22) * company.trapShare
        report.gains.hurt = wound
        for id in state.company {
            guard let k = state.index(id), !state.heroes[k].isDown else { continue }
            state.heroes[k].vitality = max(0.05, state.heroes[k].vitality - wound / 100)
        }
        // A trap guards something.
        if dice.chance(0.35) { earn(gold: DelveRules.gold(floor: state.delve.floor) * 1.5 * (1 + company.gold / 100), &report) }
        guard !isRehearsal else { return }
        state.tally["traps"] += 1
    }

    private mutating func bathe(_ report: inout RoomReport) {
        heal(40, &report)
        guard !isRehearsal else { return }
        state.tally["springs"] += 1
        progress(.springs, by: 1)
    }

    mutating func heal(_ share: Double, _ report: inout RoomReport) {
        report.gains.heal += share
        for id in state.company { if let k = state.index(id) { state.heroes[k].vitality = min(1, max(0, state.heroes[k].vitality) + share / 100) } }
    }

    private mutating func pray(_ report: inout RoomReport) {
        var dice = dice(6)
        let options = Boon.all.filter { !state.delve.boons.contains($0.id) && !state.delve.boonOffer.contains($0.id) }
        guard let boon = options.isEmpty ? nil : dice.pick(options) else { return }
        let offer = state.delve.boonOffer
        bless(boon.id)
        state.delve.boonOffer = offer
        report.gains.boon = boon.id
    }

    private mutating func meet(_ report: inout RoomReport) {
        var dice = dice(6)
        let scene = dice.pick(Encounter.all)
        report.encounter = scene.id
        let expert = state.marching.first { scene.experts.contains($0.heroClass) && !$0.isDown }
        report.hero = (expert ?? state.marching.first { !$0.isDown })?.name
        report.wentWell = expert != nil ? dice.chance(0.92) : dice.chance(scene.odds)
        let company = Company(state, at: now)
        let floor = state.delve.floor
        switch report.wentWell ? scene.goodOutcome : scene.badOutcome {
        case .gold(let n): earn(gold: DelveRules.gold(floor: floor) * n * (1 + company.gold / 100), &report)
        case .essence(let n): earn(essence: DelveRules.essence(floor: floor) * n, &report)
        case .xp(let n): learn(DelveRules.xp(depth: Double(floor)) * n * max(0.1, 1 + company.insight / 100), depth: Double(floor), &report)
        case .item: find(1, luck: company.luck + 15, &dice, &report)
        case .fineItem: find(1, luck: company.luck + 40, atLeast: .fine, &dice, &report)
        case .crests(let count):
            state.crests += count
            report.gains.crests += count
        case .boon: pray(&report)
        case .flask:
            state.delve.flasks += 1
            report.gains.flask = true
        case .heal(let share): heal(share, &report)
        case .hurt(let share):
            report.gains.hurt = share
            for id in state.company {
                guard let k = state.index(id), !state.heroes[k].isDown else { continue }
                state.heroes[k].vitality = max(0.05, state.heroes[k].vitality - share / 100)
            }
        case .nothing: break
        }
        if !isRehearsal { state.tally["encounters"] += 1 }
    }

    // MARK: The rift

    mutating func crossRiftRoom() {
        guard var run = state.rift.run else { return }
        let week = state.rift.week
        let company = Company(state, at: now, inRift: true)
        let step = run.step + 1
        let depth = run.start + Double(step - 1) * Rift.depthStep
        let biome = Rift.biome(week: week, step: run.step)
        var dice = Dice(Dice.hash("riftroom:" + week), UInt64(step))
        var report = RoomReport(kind: step % 5 == 0 ? .guardian : .fight, biome: biome)
        report.rift = step
        var foes: [Monster] = [], fighters: [Fighter] = [], worth: [Double] = []
        let traits = step % 5 == 0 ? dice.sample(EliteTrait.allCases, 2) : []
        var left = 3.2
        while left > 0.3, foes.count < 5 {
            let monster = dice.weighted(biome.data.monsters.map { ($0, $0.frequency) })
            let leads = foes.isEmpty && step % 5 == 0
            foes.append(monster)
            fighters.append(DelveRules.foe(monster, depth: depth, scale: leads ? .elite : .plain, traits: leads ? traits : [], perks: company.foePerks,
                                           knowledge: knowledge(monster), variant: Variant.draw(luck: 0, factor: 1, &dice)))
            worth.append(monster.archetype.weight * (leads ? 2.5 : 1))
            left -= monster.archetype.weight * (leads ? 1.8 : 1)
        }
        let flasks = state.delve.flasks
        let setup = BattleSetup(heroes: company.fighters, foes: fighters, seed: dice.next(), flasks: 0)
        let outcome = settle(Encountered(setup: setup, foes: foes, traits: traits, worth: worth, depth: depth), &report)
        state.delve.flasks = flasks
        if outcome.won {
            run.step = step
            run.cost = 0
            state.rift.run = run
            finish(report)
            price()
        } else {
            finish(report)
            endRift(run)
        }
    }

    /// Out of the rift: the week's best noted, its rewards given, everyone as they were before.
    mutating func endRift(_ run: RiftRun) {
        let isBest = run.step > state.rift.best
        state.rift.run = nil
        for (id, vitality) in run.vitality { if let k = state.index(id) { state.heroes[k].vitality = vitality } }
        if isBest { state.rift.best = run.step }
        state.rift.bestEver = max(state.rift.bestEver, run.step)
        state.tally.raise("rift", to: Double(run.step))
        var dice = Dice(state.seed, Dice.hash("riftgift:" + state.rift.week), UInt64(run.step))
        while state.rift.rewarded + 5 <= run.step {
            state.rift.rewarded += 5
            switch Rift.reward(step: state.rift.rewarded) {
            case .flame(let grade)?: giveFlame(grade)
            case .crests(let count)?: state.crests += count
            case .relic?: offerRelics(luck: 20, &dice)
            case nil: break
            }
        }
        state.essence += (DelveRules.essence(floor: state.bestEver) * Double(run.step)).rounded()
        state.log(.riftEnd(step: run.step, isBest: isBest), at: now)
        notices.append(.riftEnd(step: run.step, isBest: isBest))
        checkFeats()
        price()
    }
}
