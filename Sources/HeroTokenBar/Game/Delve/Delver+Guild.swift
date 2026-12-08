import Foundation

/// What happens at home while the company walks: finds sorted, choices settled, jobs paid.
extension Delver {
    // MARK: Finds

    /// A find goes to whoever it helps most, else to the armory, else to the forge.
    mutating func receive(_ item: Item) {
        var item = item
        if state.steward.equips, let k = bestWearer(item) {
            let old = state.heroes[k][item.slot]
            item.isNew = true
            state.heroes[k][item.slot] = item
            guard let old else { return }
            store(old)
            return
        }
        store(item)
    }

    private func bestWearer(_ item: Item) -> Int? {
        var best: (Int, Double)?
        for id in state.company {
            guard let k = state.index(id), item.kind.fits(state.heroes[k].heroClass), state.heroes[k][item.slot]?.isLocked != true else { continue }
            let gain = StewardMind.improvement(item, on: state.heroes[k])
            if gain > 0.005, gain > best?.1 ?? 0 { best = (k, gain) }
        }
        return best?.0
    }

    mutating func store(_ item: Item) {
        if let least = state.steward.salvages, item.rarity <= least, !item.isLocked, item.uniqueID == nil {
            salvage(item)
            return
        }
        state.stash.append(item)
        guard state.stash.count > state.stashSize else { return }
        // The armory is full: what is worth the least goes.
        let free = state.stash.indices.filter { !state.stash[$0].isLocked }
        guard let least = free.min(by: { keepsake(state.stash[$0]) < keepsake(state.stash[$1]) }) else { return }
        salvage(state.stash.remove(at: least))
    }

    private func keepsake(_ item: Item) -> Double {
        Double(item.rarity.rawValue) * 14 + Double(item.level) + (item.setID != nil ? 12 : 0) + (item.quality ?? 0) * 8
    }

    mutating func salvage(_ item: Item) {
        state.essence += LootMaker.salvage(item, forge: state.level(.forge))
        state.tally["salvage"] += 1
    }

    /// Puts the armory's best on these, or on the four who march.
    mutating func equipAll(_ ids: [String]? = nil) {
        for id in ids ?? state.company {
            guard let k = state.index(id) else { continue }
            for slot in Slot.allCases where state.heroes[k][slot]?.isLocked != true {
                let options = state.stash.indices.filter { state.stash[$0].slot == slot && state.stash[$0].kind.fits(state.heroes[k].heroClass) }
                guard let best = options.map({ ($0, StewardMind.improvement(state.stash[$0], on: state.heroes[k])) }).max(by: { $0.1 < $1.1 }),
                      best.1 > 0.001 else { continue }
                let item = state.stash.remove(at: best.0)
                if let old = state.heroes[k][slot] { state.stash.append(old) }
                state.heroes[k][slot] = item
            }
        }
    }

    /// Picks the four again, each judged in the best gear the guild could give them, and gives it to them. When the player
    /// dresses the heroes alone, nothing changes hands: they are judged as they are.
    mutating func compose(dressing: Bool? = nil, isThorough: Bool = false) {
        if dressing ?? state.steward.equips {
            dress(Muster(state.heroes, stash: state.stash, current: state.company, shared: state.sharedPerks(at: now), isThorough: isThorough))
        } else {
            let bound = state.heroes.map { hero in
                var hero = hero
                for slot in Slot.allCases { hero[slot]?.isLocked = true }
                return hero
            }
            let chosen = Muster(bound, stash: [], current: state.company, shared: state.sharedPerks(at: now), isThorough: isThorough).heroes.map(\.id)
            if !chosen.isEmpty, Set(chosen) != Set(state.company) { state.company = chosen }
        }
    }

    /// The best of everything the guild owns on those who march.
    mutating func dressCompany() { dress(Muster(dressing: state.company, of: state.heroes, stash: state.stash, shared: state.sharedPerks(at: now))) }

    /// Sends these four as they are dressed. What they leave goes to the armory, where those who gave something pick.
    private mutating func dress(_ muster: Muster) {
        guard !muster.heroes.isEmpty else { return }
        let taken = Set(muster.heroes.flatMap { $0.gear.values.map(\.id) })
        var givers: [String] = []
        state.stash.removeAll { taken.contains($0.id) }
        for k in state.heroes.indices {
            let chosen = muster.heroes.first { $0.id == state.heroes[k].id }
            for slot in Slot.allCases {
                let old = state.heroes[k][slot]
                if let chosen {
                    state.heroes[k][slot] = chosen[slot]
                    if let old, !taken.contains(old.id) { state.stash.append(old) }
                } else if let old, taken.contains(old.id) {
                    state.heroes[k][slot] = nil
                    if givers.last != state.heroes[k].id { givers.append(state.heroes[k].id) }
                }
            }
        }
        state.company = muster.heroes.map(\.id)
        equipAll(givers)
    }

    mutating func handOver(from leaving: [String]) {
        guard state.steward.equips else { return }
        for id in leaving {
            guard let k = state.index(id) else { continue }
            for slot in Slot.allCases {
                guard let item = state.heroes[k][slot], !item.isLocked else { continue }
                state.heroes[k][slot] = nil
                state.stash.append(item)
            }
        }
        equipAll()
        equipAll(leaving)
    }

    // MARK: Choices

    /// Settles what has waited longer than the player allows.
    mutating func settleChoices() {
        let limit = state.steward.patience * 3600
        func isDue(_ since: Date?) -> Bool { since.map { now.timeIntervalSince($0) >= limit } ?? false }
        tendTraining(after: limit)
        guard state.steward.decides else { return }
        for i in state.heroes.indices {
            let key = "talent:\(state.heroes[i].id)"
            if isDue(state.waiting[key]) {
                for tier in state.heroes[i].openTiers { state.heroes[i].talents[tier] = StewardMind.talent(state.heroes[i], tier: tier) }
                state.waiting[key] = nil
            }
            while state.heroes[i].masteryLeft > 0 { state.heroes[i].masteries[StewardMind.mastery(state.heroes[i]).rawValue, default: 0] += 1 }
        }
        for offer in state.relicOffers where isDue(offer.since) { takeRelic(StewardMind.relic(offer.options, for: state), from: offer.id) }
        // Meeting a hero is the player's: only an empty place in the company is filled without them.
        if isDue(state.waiting["flame"]) { while state.heroes.count < GuildState.companySize, let grade = Flame.allCases.first(where: { state.count($0) > 0 }) { call(grade) } }
    }

    mutating func takeRelic(_ relic: String, from offer: String) {
        guard let k = state.relicOffers.firstIndex(where: { $0.id == offer }), state.relicOffers[k].options.contains(relic) else { return }
        state.relicOffers.remove(at: k)
        gainRelic(relic)
    }

    mutating func gainRelic(_ id: String) {
        state.tally["relics"] += 1
        if var owned = state.relics[id] {
            owned.copies += 1
            while owned.copies >= Relic.copies(from: owned.rank) {
                owned.copies -= Relic.copies(from: owned.rank)
                owned.rank += 1
            }
            state.relics[id] = owned
        } else {
            state.relics[id] = OwnedRelic()
            if state.carried.count < state.relicSlots { state.carried.append(id) }
        }
        if state.steward.composes { state.carried = StewardMind.loadout(state) }
    }

    // MARK: Jobs and deeds

    mutating func progress(_ goal: Bounty.Goal, by amount: Int) {
        guard !isRehearsal, amount > 0 else { return }
        var paid = false
        for i in state.board.bounties.indices where state.board.bounties[i].goal == goal && !state.board.bounties[i].isPaid {
            state.board.bounties[i].progress = min(state.board.bounties[i].target, state.board.bounties[i].progress + amount)
            guard state.board.bounties[i].isDone else { continue }
            state.board.bounties[i].isPaid = true
            paid = true
            let gold = Delver.bountyGold(state)
            state.gold += gold
            state.essence += (DelveRules.essence(floor: state.delve.floor) * 5).rounded()
            state.tally["bounties"] += 1
            state.log(.bounty(state.board.bounties[i].id, gold: gold), at: now)
        }
        if paid, !state.board.isBonusPaid, state.board.bounties.allSatisfy(\.isPaid) {
            state.board.isBonusPaid = true
            var dice = Dice(state.seed, Dice.hash("bonus:" + state.board.day))
            giveFlame(dice.chance(BountyBoard.silverOdds) ? .silver : .plain)
            notices.append(.bounties)
        }
    }

    static func bountyGold(_ state: GuildState) -> Double { (DelveRules.gold(floor: state.delve.record) * 18).rounded() }

    mutating func checkFeats() {
        guard !isRehearsal else { return }
        for feat in Feat.all {
            while let threshold = feat.threshold(state.tally.feats[feat.id] ?? 0), state.tally[feat.id] >= threshold {
                let step = (state.tally.feats[feat.id] ?? 0) + 1
                state.tally.feats[feat.id] = step
                state.crests += Delver.featCrests(step)
                state.gold += (DelveRules.gold(floor: state.bestEver) * 10).rounded()
                state.log(.feat(feat.id, step: step), at: now)
                notices.append(.feat(feat.id))
            }
        }
    }

    static func featCrests(_ step: Int) -> Int { 1 + step / 2 }

    // MARK: A new age

    /// Behind the fifth boss.
    static let ageOpensAt = 5 * Biome.floors + 1

    static func embers(record: Int) -> Int { record < ageOpensAt ? 0 : Int(pow(Double(record) / 10, 1.6)) }

    /// The lantern is lit again: the company starts from the top, younger, with what it learned burning in the sky.
    /// `heirlooms`: the items kept, wherever they are.
    mutating func beginAge(keeping heirlooms: Set<String>) {
        let record = state.delve.record
        let embers = Delver.embers(record: record)
        guard embers > 0 else { return }
        let allowed = Constellation.heirlooms(state.rank(.hearth))
        let kept = Set(heirlooms.sorted().prefix(allowed))
        state.embers += embers
        state.age += 1
        state.tally["ages"] += 1
        for i in state.heroes.indices {
            state.heroes[i].level = 1
            state.heroes[i].xp = 0
            state.heroes[i].masteries = [:]
            state.heroes[i].vitality = 1
            for slot in Slot.allCases { if let item = state.heroes[i][slot], !kept.contains(item.id) { state.heroes[i][slot] = nil } }
        }
        state.stash.removeAll { !kept.contains($0.id) }
        state.gold = 0
        state.essence = 0
        // Never deeper than half of what was already reached: an age has to be walked.
        let start = min(state.rank(.stair) * Biome.floors, record / 2 / Biome.floors * Biome.floors) + 1
        let attempt = state.delve.attempt
        state.delve = DelveState()
        state.delve.attempt = attempt
        state.delve.floor = start
        state.delve.camp = start
        state.delve.record = start
        for i in state.heroes.indices { state.heroes[i].level = max(1, start) }
        state.log(.age(state.age, embers: embers), at: now)
        if state.steward.composes { compose() }
        rest()
        state.delve.fork = drawFork(at: start + Route.length)
        checkFeats()
        price()
    }
}
