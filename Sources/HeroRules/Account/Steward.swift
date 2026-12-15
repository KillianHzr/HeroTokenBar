import Foundation

/// The calendar as the player's Mac sees it: the rules have no clock of their own.
public struct Moment: Sendable, Hashable {
    public var day: String
    public var week: String
    public var month: String
    /// Counts from the epoch, for what rotates.
    public var weekIndex: Int
    public var monthIndex: Int

    public init(day: String, week: String, month: String, weekIndex: Int, monthIndex: Int) {
        self.day = day
        self.week = week
        self.month = month
        self.weekIndex = weekIndex
        self.monthIndex = monthIndex
    }

    /// From a date, in a calendar (the player's own by default).
    public static func of(_ date: Date, calendar: Foundation.Calendar = .current) -> Moment {
        let c = calendar.dateComponents([.year, .month, .day, .weekOfYear, .yearForWeekOfYear], from: date)
        let days = Int(date.timeIntervalSince1970 / 86_400)
        return Moment(day: String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0),
                      week: String(format: "%04d-%02d", c.yearForWeekOfYear ?? 0, c.weekOfYear ?? 0),
                      month: String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0),
                      weekIndex: (days + 3) / 7, monthIndex: (c.year ?? 0) * 12 + (c.month ?? 1) - 1)
    }
}

extension Play {
    /// Heroes in no team learn this share of the campaign's experience; those in training learn all of it.
    public static let benchShare = 0.2
    public static let trainingSeats = 2

    /// Everything time does, then what the steward does with the energy and the keys.
    public mutating func tend(_ moment: Moment, recording: Bool = false, budget: Int = 400) {
        refill()
        renew(moment)
        compose()
        var fights = 0
        // Keys first: they come back with time and would be lost at their cap.
        // The hardest level that still gives a chest, or one not tried yet.
        if account.programme.colossus {
            let open = Colossus.Level.allCases.filter { isOpen(.colossus($0)) }
            let paying = open.last { level in account.colossus[level.rawValue].map { Colossus.chest($0, level: level) >= 1 } ?? true } ?? .easy
            // A harder level that gave no chest gets one key a day: the team may have grown since.
            if let harder = open.first(where: { $0.rawValue > paying.rawValue }), account.wallet[.key(.colossus)] >= 1, fights < budget,
               account.lastLoss["colossus.\(harder.rawValue)"].map({ now.timeIntervalSince($0) >= 86_400 }) ?? true,
               case .success = fight(.colossus(harder), recording: recording) {
                fights += 1
                if Colossus.chest(account.colossus[harder.rawValue] ?? 0, level: harder) < 1 { account.lastLoss["colossus.\(harder.rawValue)"] = now }
            }
            let level = open.last { level in account.colossus[level.rawValue].map { Colossus.chest($0, level: level) >= 1 } ?? true } ?? .easy
            while account.wallet[.key(.colossus)] >= 1, fights < budget, case .success = fight(.colossus(level), recording: recording) { fights += 1 }
        }
        if account.programme.tower, account.campaign.count >= 21 {
            var tries = 0
            // A floor lost is tried again once a key's time has passed: the team may have grown.
            let floor = account.tower + 1, lost = account.lastLoss["tower.\(floor)"]
            if lost.map({ now.timeIntervalSince($0) >= KeyKind.tower.every }) ?? true {
                while account.wallet[.key(.tower)] >= 1, tries < 1, fights < budget, case .success(let f) = fight(.tower(account.tower + 1), recording: recording) {
                    fights += 1
                    if !f.outcome.won {
                        tries += 1
                        account.lastLoss["tower.\(account.tower + 1)"] = now
                    }
                }
            }
        }
        if account.programme.trials, account.campaign.count >= 28 { tendTrials(&fights, budget: budget, recording: recording) }
        if account.programme.arena, account.campaign.count >= 10 {
            while account.wallet[.key(.arena)] >= 1, fights < budget {
                if account.arena.rivals.isEmpty { account.arena.rivals = Arena.rivals(rating: account.arena.rating, strength: strength(.arena(Rival(name: "", rating: 0, team: [], tier: 1))), seed: dice.next()) }
                guard let easiest = account.arena.rivals.min(by: { $0.rating < $1.rating }), case .success = fight(.arena(easiest), recording: recording) else { break }
                fights += 1
            }
        }
        // Energy, shared as the programme says.
        while fights < budget, let venue = nextUse() {
            guard case .success(let f) = fight(venue, recording: recording) else { break }
            fights += 1
            account.tally["spent.\(use(venue))", default: 0] += Double(venue.energy)
            if !f.outcome.won { note(lost: venue) }
            if case .campaign = venue { bench(f.loot.xp) }
        }
        if account.programme.ranksFodder { rankFodder() }
        if account.programme.equips { for key in account.teams.keys.sorted() { for id in account.teams[key] ?? [] { outfit(id) } } }
        sweepVault()
        tendGear()
        // Growth after gear: the hall and the market only take the gold gear leaves.
        develop()
        shop()
        claimDue()
        // In front of each wall, other teams are tried; a proposal left a day is taken.
        for key in account.walls.keys.sorted() { scout(key) }
        adoptOverdue()
    }

    /// What the player has not claimed, the steward claims once it has waited long enough (`Programme.claimsAfter`).
    mutating func claimDue() {
        var ready: [String] = account.quests.quests.filter { !$0.claimed && $0.isDone(account.tally) }.map(\.id)
        let done = account.quests.quests.filter { $0.span == .day && ($0.claimed || $0.isDone(account.tally)) }.count
        ready += [3, 5].filter { done >= $0 && !account.quests.chests.contains($0) }.map { "chest.\($0)" }
        if account.event.claimed < EventState.milestones.count, account.event.points >= EventState.milestones[account.event.claimed] { ready.append("event.\(account.event.week).\(account.event.claimed)") }
        ready += Missions.all.filter { !account.missions.contains($0.id) && $0.isDone(account) }.map(\.id)
        let wait = account.programme.claimsAfter * 3600
        account.readySince = account.readySince.filter { ready.contains($0.key) }
        for key in ready where account.readySince[key] == nil { account.readySince[key] = now }
        guard ready.contains(where: { now.timeIntervalSince(account.readySince[$0] ?? now) >= wait }) else { return }
        claimAll()
        account.readySince = [:]
    }

    // MARK: Time

    mutating func renew(_ moment: Moment) {
        account.quests.renew(day: moment.day, week: moment.week, month: moment.month, tally: account.tally, seed: account.seed)
        if account.market.day != moment.day {
            account.market.day = moment.day
            account.market.offers = MarketState.offers(day: moment.day, seed: account.seed)
        }
        if account.calendar.lastDay != moment.day {
            account.calendar.lastDay = moment.day
            account.calendar.claimed += 1
            take(Calendar28.gift(account.calendar.claimed))
        }
        if account.event.week != moment.week {
            account.event = EventState()
            account.event.week = moment.week
            account.event.weekIndex = moment.weekIndex
            account.event.theme = EventState.Theme.allCases[((moment.weekIndex % 6) + 6) % 6]
        }
        if account.arena.week != moment.week {
            if !account.arena.week.isEmpty {
                take(Arena.League.of(account.arena.rating).weekly)
                account.arena.rating = max(Arena.start, Int(Double(account.arena.rating) * 0.92))
            }
            account.arena.week = moment.week
            account.arena.rivals = []
        }
        if account.towerMonth != moment.monthIndex {
            account.towerMonth = moment.monthIndex
        }
    }

    // MARK: Choosing where

    func use(_ venue: Venue) -> String {
        switch venue {
        case .campaign: "campaign"
        case .dungeon(let d, _): d.keep != nil ? "keep" : "dungeon.\(d.rawValue)"
        default: venue.team
        }
    }

    /// The use furthest behind its share, and the stage it should be spent on.
    mutating func nextUse() -> Venue? {
        let shares = weekShares.filter { $0.value > 0 }
        let order = shares.keys.sorted { ((account.tally["spent.\($0)"] ?? 0) / shares[$0]!, $0) < ((account.tally["spent.\($1)"] ?? 0) / shares[$1]!, $1) }
        for use in order {
            guard let venue = venue(for: use), account.energy >= Double(venue.energy) else { continue }
            return venue
        }
        return nil
    }

    func venue(for use: String) -> Venue? {
        if use == "campaign" {
            let frontier = account.frontier
            let wall = Int(account.tally["wall.campaign"] ?? -1)
            if account.programme.goal == .progress, frontier.order != wall || (account.tally["since.wall"] ?? 0) >= 12 { return .campaign(frontier) }
            return .campaign(account.furthest ?? .first)
        }
        if use == "keep" {
            // The keep of the team's affinity that needs potions most: the one with the fewest.
            let keeps = Dungeon.allCases.filter { $0.keep != nil }
            guard let keep = keeps.min(by: { potions($0.keep!) < potions($1.keep!) }) else { return nil }
            return dungeonVenue(keep)
        }
        if use.hasPrefix("dungeon."), let d = Dungeon(rawValue: String(use.dropFirst(8))) { return dungeonVenue(d) }
        return nil
    }

    func potions(_ affinity: Affinity) -> Double { (1...3).reduce(0) { $0 + account.wallet[.potion(affinity, size: $1)] * Double($1 * $1) } }

    func dungeonVenue(_ d: Dungeon) -> Venue? {
        let best = account.dungeons[d.rawValue] ?? 0, wall = Int(account.tally["wall.\(d.rawValue)"] ?? -1)
        let stage = best + 1 <= Dungeon.stages && (best + 1 != wall || (account.tally["since.wall.\(d.rawValue)"] ?? 0) >= 10) ? best + 1 : max(1, best)
        let venue = Venue.dungeon(d, stage: stage)
        return isOpen(venue) ? venue : nil
    }

    mutating func note(lost venue: Venue) {
        switch venue {
        case .campaign(let id):
            account.tally["wall.campaign"] = Double(id.order)
            account.tally["since.wall"] = 0
        case .dungeon(let d, let stage):
            account.tally["wall.\(d.rawValue)"] = Double(stage)
            account.tally["since.wall.\(d.rawValue)"] = 0
        default: break
        }
    }

    // MARK: Heroes at home

    /// The bench learns a part of what the campaign teaches; the training seats all of it.
    mutating func bench(_ xp: Double) {
        guard xp > 0 else { return }
        account.tally["since.wall", default: 0] += 1
        for d in Dungeon.allCases { account.tally["since.wall.\(d.rawValue)", default: 0] += 0.25 }
        let busy = Set(account.teams.values.flatMap { $0 })
        let training = Set(account.teams["training"] ?? [])
        for k in account.heroes.indices where !busy.contains(account.heroes[k].id) || training.contains(account.heroes[k].id) {
            let share = training.contains(account.heroes[k].id) ? 1 : Play.benchShare
            let gained = account.heroes[k].gain(xp: xp * share)
            if gained > 0 { count("levels", Double(gained)) }
        }
    }

    /// Fodder grows fodder: the lowest unlocked hero at its cap takes as many of its stars as it needs.
    mutating func rankFodder() {
        // Never fed: the teams, the focus, and epics or better ("epics are different: keep them").
        let busy = Set(account.teams.values.flatMap { $0 } + focusHeroes.map(\.id))
        var guardRounds = 0
        while guardRounds < 40 {
            guardRounds += 1
            let free = account.heroes.filter { !$0.isLocked && !busy.contains($0.id) && $0.data.rarity < .epic }
            guard let hero = free.filter({ $0.isMaxed && $0.stars < 5 }).min(by: { ($0.stars, $0.id) < ($1.stars, $1.id) }) else { break }
            let food = free.filter { $0.id != hero.id && $0.stars == hero.stars }.sorted { ($0.level, $0.id) < ($1.level, $1.id) }.map(\.id)
            let spirits = min(Int(account.wallet[.spirit(stars: hero.stars)]), hero.stars)
            guard food.count + spirits >= hero.stars, rankUp(hero.id, fodder: Array(food.prefix(hero.stars - spirits)), spirits: spirits) else { break }
        }
        // Teams' heroes at their cap rank up with spirits and free fodder too: the focus first, then the campaign's team,
        // then the others (spirits are few: they go where they move the road).
        var order = focusHeroes.map(\.id)
        for id in (account.teams["campaign"] ?? []) + busy.sorted() where !order.contains(id) { order.append(id) }
        for id in order {
            guard let hero = account.hero(id), hero.isMaxed, hero.stars < Growth.maxStars else { continue }
            let free = account.heroes.filter { !$0.isLocked && !busy.contains($0.id) && $0.data.rarity < .epic && $0.stars == hero.stars && $0.id != id }.map(\.id)
            let spirits = min(Int(account.wallet[.spirit(stars: hero.stars)]), hero.stars)
            if free.count + spirits >= hero.stars { rankUp(id, fodder: Array(free.prefix(hero.stars - spirits)), spirits: spirits) }
        }
    }

    /// Free pieces kept by kind of piece: the best for some role stay, the rest are sold.
    public static let keptPerSlot = 30

    /// The vault stays a choice, not a heap: past `keptPerSlot` free pieces of a kind, the weakest for every role are sold
    /// (never a locked one), unless the player asked the steward to sell nothing.
    mutating func sweepVault() {
        guard account.programme.sellsBelow != nil else { return }
        let roles = Role.allCases.map { Play.wants($0) }
        var sold = Set<String>()
        for slot in Slot.allCases {
            let spare = account.pieces.filter { $0.slot == slot && $0.wornBy == nil && !$0.isLocked }
            guard spare.count > Play.keptPerSlot else { continue }
            let ranked = spare.map { piece in (piece, roles.map { Play.worth(piece, $0) }.max() ?? 0) }
                .sorted { ($0.1, $0.0.id) > ($1.1, $1.0.id) }
            for (piece, _) in ranked.dropFirst(Play.keptPerSlot) {
                sold.insert(piece.id)
                account.wallet.add(.gold, GearRules.price(piece))
                count("sold")
            }
        }
        if !sold.isEmpty { account.pieces.removeAll { sold.contains($0.id) } }
    }

    /// Gear on the teams is raised while there is gold to spare.
    mutating func tendGear() {
        // The campaign's heroes first, then the dungeons': the trials' teams take what is left.
        let first = Set((account.teams["campaign"] ?? []) + (account.teams["dungeon.wyrm"] ?? []))
        let worn = account.pieces.filter { $0.wornBy.map(first.contains) ?? false && $0.level < 12 }.sorted { ($0.level, $0.id) < ($1.level, $1.id) }
        for piece in worn.prefix(12) {
            guard account.wallet[.gold] > 150_000 else { break }
            _ = upgrade(piece.id)
        }
    }

    /// How strong the team for a venue is, as a tier of foes.
    func strength(_ venue: Venue) -> Double {
        let team = account.team(venue)
        guard !team.isEmpty else { return 1 }
        let mean = team.map { Sheet($0, gear: account.gear(of: $0)).power }.reduce(0, +) / Double(team.count)
        var low = 1.0, high = 140.0
        let probe = Roster.of(.rare).first ?? Roster.all[0]
        for _ in 0..<24 {
            let mid = (low + high) / 2
            let foe = Foes.make(probe, tier: mid)
            let power = Sheet.power(foe.stats)
            if power < mean { low = mid } else { high = mid }
        }
        return low
    }

    mutating func tendTrials(_ fights: inout Int, budget: Int, recording: Bool) {
        for faction in Faction.all where account.wallet[.key(.trial)] >= 1 && fights < budget {
            let own = account.heroes.filter { $0.data.faction == faction.id }
            guard own.count >= 3 else { continue }
            let key = "trial.\(faction.id)"
            let stage = (account.trials[faction.id] ?? 0) + 1
            guard stage <= Trial.stages else { continue }
            if let lost = account.lastLoss["\(key).\(stage)"], now.timeIntervalSince(lost) < KeyKind.trial.every { continue }
            if case .success(let f) = fight(.trial(faction.id, stage: stage), recording: recording) {
                fights += 1
                if !f.outcome.won { account.lastLoss["\(key).\(stage)"] = now }
            }
        }
    }

    // MARK: Rewards

    /// Quests, the day's chests, the tournament's milestones.
    public mutating func claimAll() {
        for k in account.quests.quests.indices where !account.quests.quests[k].claimed && account.quests.quests[k].isDone(account.tally) {
            account.quests.quests[k].claimed = true
            take(account.quests.quests[k].reward)
            if account.quests.quests[k].span == .day { count("quests.day") }
            log(.quest(account.quests.quests[k].id))
        }
        let done = account.quests.quests.filter { $0.span == .day && $0.claimed }.count
        for n in [3, 5] where done >= n && !account.quests.chests.contains(n) {
            account.quests.chests.append(n)
            take(QuestBook.chest(n))
        }
        let fusion = Fusion.of(month: account.towerMonth)
        while account.event.claimed < EventState.milestones.count, account.event.points >= EventState.milestones[account.event.claimed] {
            take(EventState.prize(account.event.claimed, fusion: fusion, week: account.event.weekIndex % 4))
            account.event.claimed += 1
        }
        for mission in Missions.all where !account.missions.contains(mission.id) && mission.isDone(account) {
            account.missions.append(mission.id)
            take(mission.reward)
            log(.mission(mission.id), notify: mission.isMilestone)
        }
    }

    /// The month's fusion, once its four heroes are owned.
    @discardableResult
    public mutating func fuse() -> Hero? {
        let fusion = Fusion.of(month: account.towerMonth)
        var parts: [String] = []
        for kind in fusion.parts {
            guard let hero = account.heroes.first(where: { $0.kind == kind && !parts.contains($0.id) }) else { return nil }
            parts.append(hero.id)
        }
        for id in parts { release(id) }
        let hero = give(fusion.result, stars: 5)
        if let hero { log(.fused(hero.kind), notify: true) }
        return hero
    }

    /// Buys an offer of the day's market.
    @discardableResult
    public mutating func buy(_ offerID: String) -> Bool {
        guard let k = account.market.offers.firstIndex(where: { $0.id == offerID && !$0.bought }) else { return false }
        let offer = account.market.offers[k]
        guard let currency = Item(id: offer.currency), let item = Item(id: offer.item), account.wallet.pay(currency, offer.price) else { return false }
        account.wallet.add(item, offer.amount)
        account.market.offers[k].bought = true
        count("market")
        return true
    }

    /// A level of the hall.
    @discardableResult
    public mutating func build(_ affinity: Affinity, _ stat: Stat) -> Bool {
        let key = "\(affinity.rawValue).\(stat.rawValue)", level = account.hall[key] ?? 0
        guard level < Hall.maxLevel, Hall.stats.contains(stat) else { return false }
        let cost = Hall.cost(level: level)
        guard account.wallet.has(.medals, cost.medals), account.wallet.has(.gold, cost.gold) else { return false }
        account.wallet.pay(.medals, cost.medals)
        account.wallet.pay(.gold, cost.gold)
        account.hall[key] = level + 1
        return true
    }
}

extension Sheet {
    /// The same number as `power`, for any stats.
    public static func power(_ stats: Stats) -> Double {
        let offense = stats[.attack] * (1 + min(100, stats[.critRate]) / 100 * stats[.critDamage] / 100)
        let defense = stats[.health] * (1 + stats[.defense] / 1_000)
        return ((offense * 6 + defense * 0.35) * (stats[.speed] / 100) + (stats[.accuracy] + stats[.resistance]) * 4).rounded()
    }
}
