import Foundation

/// The only thing that changes an account. Same account, same tokens, same moment: same result.
public struct Play {
    public var account: Account
    public let now: Date
    /// Battles fought by this play, the last ones first to be watched.
    public var battles: [Fought] = []
    /// What the player should hear about.
    public var notices: [Entry] = []
    var dice: Dice

    public struct Fought: Sendable, Hashable, Codable {
        public var venue: String
        public var setup: BattleSetup
        public var outcome: BattleOutcome
        public var loot: Loot
    }

    public init(_ account: Account, now: Date) {
        self.account = account
        self.now = now
        dice = Dice(account.seed, UInt64(max(0, account.nextEntry)), UInt64(bitPattern: Int64(now.timeIntervalSinceReferenceDate)))
    }

    // MARK: Founding

    /// The four heroes a new player may start with, one per affinity.
    public static let starters = ["f2_xho", "f1_backlinearcher", "f5_omniseer", "f4_horrorburster"]

    public static func found(name: String, starter: String, seed: UInt64, now: Date) -> Account {
        var account = Account()
        account.name = name
        account.seed = seed
        account.founded = now
        var play = Play(account, now: now)
        let first = Roster.byID[starter] != nil ? starter : (Roster.of(.rare).first?.id ?? Roster.all[0].id)
        play.give(first, stars: 3)
        // A few to start with, so that a team of four can set off.
        for id in Array(Roster.of(.uncommon).filter { !$0.isGiven }).shuffledIDs(seed: seed).prefix(3) { play.give(id) }
        let team = play.account.heroes.map(\.id)
        for venue in ["campaign", "dungeon.wyrm", "keep", "colossus", "tower", "arena"] { play.account.teams[venue] = Array(team.prefix(venue == "campaign" || venue == "arena" ? 4 : 5)) }
        play.account.wallet.add(.gold, 50_000)
        play.account.wallet.add(.shard(.ancient), 3)
        play.account.wallet.add(.shard(.common), 5)
        play.account.energy = 120
        for key in KeyKind.allCases { play.account.wallet.add(.key(key), Double(key.cap)) ; play.account.keysAt[key.rawValue] = now }
        return play.account
    }

    // MARK: Small things

    /// Lends the dice and a maker of new ids to something that draws loot.
    mutating func rolled<T>(_ body: (inout Dice, () -> String) -> T) -> T {
        var d = dice, n = account.nextID
        let out = body(&d) {
            defer { n += 1 }
            return "g\(n)"
        }
        dice = d
        account.nextID = n
        return out
    }

    mutating func newID(_ prefix: String) -> String {
        defer { account.nextID += 1 }
        return "\(prefix)\(account.nextID)"
    }

    mutating func log(_ kind: Entry.Kind, notify: Bool = false) {
        let entry = Entry(id: account.nextEntry, date: now, kind: kind)
        account.nextEntry += 1
        account.journal.append(entry)
        if account.journal.count > Account.journalKept { account.journal.removeFirst(account.journal.count - Account.journalKept) }
        if notify { notices.append(entry) }
    }

    mutating func count(_ key: String, _ amount: Double = 1) { account.tally[key, default: 0] += amount }

    @discardableResult
    mutating func give(_ kind: String, stars: Int? = nil) -> Hero? {
        guard let data = Roster.byID[kind] else { return nil }
        let hero = Hero(id: newID("h"), kind: kind, stars: stars ?? data.startingStars, joined: now)
        account.heroes.append(hero)
        if !account.index.contains(kind) { account.index.append(kind) }
        count("heroes.\(data.rarity.rawValue)")
        return hero
    }

    func boosts(_ venue: Venue, leader: Hero?) -> Boosts {
        Boosts(hall: Hall.bonuses(account.hall), index: Index.bonuses(account.index), lead: leader?.data.lead, place: venue.place)
    }

    public func fighters(_ heroes: [Hero], venue: Venue) -> [Fighter] {
        let boosts = boosts(venue, leader: heroes.first)
        return heroes.map { Sheet($0, gear: account.gear(of: $0), boosts: boosts).fighter($0) }
    }

    /// What a hero is worth now, with everything counted.
    public func sheet(_ hero: Hero, venue: Venue = .campaign(.first)) -> Sheet {
        Sheet(hero, gear: account.gear(of: hero), boosts: boosts(venue, leader: account.team(venue).first))
    }

    // MARK: Keys and energy

    /// Keys come back with time, each kind at its own pace, up to its cap.
    public mutating func refill() {
        for kind in KeyKind.allCases {
            let every = kind.every
            let last = account.keysAt[kind.rawValue] ?? now
            let gained = Int(now.timeIntervalSince(last) / every)
            guard gained > 0 else { continue }
            let have = Int(account.wallet[.key(kind)])
            account.wallet[.key(kind)] = Double(min(kind.cap, have + gained))
            account.keysAt[kind.rawValue] = last.addingTimeInterval(Double(gained) * every)
        }
    }

    /// What a unit of energy costs, in tokens, for a player who burns `pace` a day: big burners get more battles a day, never
    /// proportionally more.
    public static func tokensPerEnergy(pace: Double) -> Double { 330_000 * pow(max(pace, 1e6) / 300e6, 0.65) }

    public mutating func burn(tokens: Double, pace: Double) {
        guard tokens > 0 else { return }
        let total = account.spare + tokens / Play.tokensPerEnergy(pace: pace)
        account.energy += total.rounded(.down)
        account.spare = total - total.rounded(.down)
        count("tokens", tokens)
    }

    // MARK: Battles

    public enum Refusal: Error, Equatable { case noTeam, noEnergy, noKey, locked, wrongFaction }

    /// Fights there with its saved team. Pays energy or a key, gives the loot, counts everything.
    @discardableResult
    public mutating func fight(_ venue: Venue, recording: Bool = true) -> Result<Fought, Refusal> {
        switch prepare(venue) {
        case .failure(let why): return .failure(why)
        // A battle at a venue's next stage is always recorded: if it is lost, its wall is read from it.
        case .success(let setup): return .success(conclude(venue, setup: setup, outcome: Battle.run(setup, recording: recording || nextStage(venue) != nil)))
        }
    }

    /// The stage a battle stands at, when it is one its venue never won: the walls stand there.
    func nextStage(_ venue: Venue) -> Int? {
        switch venue {
        case .campaign(let id): account.campaign[id.order] == nil ? id.order : nil
        case .dungeon(let d, let stage): stage > (account.dungeons[d.rawValue] ?? 0) ? stage : nil
        case .tower(let floor): floor > account.tower ? floor : nil
        case .trial(let faction, let stage): stage > (account.trials[faction] ?? 0) ? stage : nil
        case .colossus, .arena: nil
        }
    }

    /// A battle at a venue's next stage keeps its wall: lost, the wall grows (since when, how often, why); won, it falls.
    mutating func remember(_ venue: Venue, setup: BattleSetup, outcome: BattleOutcome, team: [Hero]) {
        guard let key = Wall.key(venue), let stage = nextStage(venue) else { return }
        if outcome.won {
            account.climbed[key] = now
            account.walls[key] = nil
            // A team taken for this wall goes back to the steward's hands.
            for (team, wall) in account.pinnedFor where wall == key {
                account.pins[team] = nil
                account.pinnedFor[team] = nil
            }
            return
        }
        var causes = Diagnosis.of(setup, outcome)
        if case .trial = venue, team.count < venue.seats { causes.insert(.seats(have: team.count, need: venue.seats), at: 0) }
        if var wall = account.walls[key], wall.stage == stage {
            wall.tries += 1
            wall.last = now
            wall.causes = causes
            account.walls[key] = wall
        } else {
            let power = team.isEmpty ? 0 : team.map { Sheet($0, gear: account.gear(of: $0)).power }.reduce(0, +) / Double(team.count)
            account.walls[key] = Wall(key: key, stage: stage, at: now, power: power, causes: causes)
        }
    }

    /// A battle about to be fought: its cost is paid and its foes are set.
    public mutating func prepare(_ venue: Venue) -> Result<BattleSetup, Refusal> {
        let team = account.team(venue)
        guard !team.isEmpty else { return .failure(.noTeam) }
        if case .trial(let faction, _) = venue, team.contains(where: { $0.data.faction != faction }) { return .failure(.wrongFaction) }
        guard isOpen(venue) else { return .failure(.locked) }
        if let key = venue.key {
            guard account.wallet.pay(.key(key), 1) else { return .failure(.noKey) }
        } else {
            guard account.energy >= Double(venue.energy) else { return .failure(.noEnergy) }
            account.energy -= Double(venue.energy)
        }
        return .success(setup(venue, team: team, seed: dice.next()))
    }

    /// The battle a team would fight at a venue: its fighters, the foes, the dice.
    public func setup(_ venue: Venue, team: [Hero], seed: UInt64) -> BattleSetup {
        let heroes = fighters(team, venue: venue)
        return switch venue {
        case .campaign(let id): BattleSetup(heroes: heroes, waves: Campaign.waves(id), seed: seed)
        case .dungeon(let d, let stage): BattleSetup(heroes: heroes, waves: d.waves(stage), seed: seed)
        case .colossus(let level): Colossus.setup(heroes, level: level, seed: seed)
        case .tower(let floor): BattleSetup(heroes: heroes, waves: Tower.waves(floor, month: account.towerMonth), seed: seed)
        case .trial(let faction, let stage): BattleSetup(heroes: heroes, waves: Trial.waves(faction: faction, stage: stage), seed: seed)
        case .arena(let rival): BattleSetup(heroes: heroes, waves: Arena.waves(rival), seed: seed)
        }
    }

    /// What a battle fought brings: loot, progress, counts.
    public mutating func conclude(_ venue: Venue, setup: BattleSetup, outcome: BattleOutcome) -> Fought {
        let team = account.team(venue)
        var loot = Loot()
        count("fought")
        if !outcome.won, Wall.key(venue) != nil { count("lost") }
        remember(venue, setup: setup, outcome: outcome, team: team)
        switch venue {
        case .campaign(let id):
            count("battles.campaign")
            if outcome.won {
                count("wins.campaign")
                loot = rolled { Campaign.reward(id, dice: &$0, nextID: $1) }
                let stars = outcome.left.prefix(team.count).filter { $0 > 0 }.count >= team.count ? 3 : outcome.left.prefix(team.count).contains { $0 > 0.3 } ? 2 : 1
                if account.campaign[id.order] == nil {
                    loot = loot + Campaign.firstReward(id)
                    log(.stage(id.label), notify: id.stage == Campaign.stages)
                }
                account.campaign[id.order] = max(account.campaign[id.order] ?? 0, stars)
                count("campaign.best", max(0, Double(id.order + 1) - (account.tally["campaign.best"] ?? 0)))
                addPoints(.campaign, 1)
            }
        case .dungeon(let d, let stage):
            count("battles.dungeon")
            if outcome.won {
                count("wins.dungeon")
                loot = rolled { d.reward(stage, dice: &$0, nextID: $1) }
                loot.add(.fragment(d.boss), stage >= 20 ? 2 : 1)
                account.dungeons[d.rawValue] = max(account.dungeons[d.rawValue] ?? 0, stage)
                addPoints(.dungeons, Double(max(1, stage / 3)))
            }
        case .colossus(let level):
            count("hits.colossus")
            let damage = outcome.dealt.reduce(0, +)
            let chest = Colossus.chest(damage, level: level)
            loot = rolled { Colossus.reward(chest: chest, level: level, dice: &$0, nextID: $1) }
            if chest >= 4 { loot.add(.fragment(Colossus.unit), Double(chest - 3)) }
            account.colossus[level.rawValue] = max(account.colossus[level.rawValue] ?? 0, damage)
            log(.chest(chest, level: level.rawValue))
        case .tower(let floor):
            if outcome.won {
                count("wins.tower")
                loot = rolled { Tower.reward(floor, dice: &$0, nextID: $1) }
                if floor % 10 == 0 { loot.add(.fragment(Tower.boss(floor: floor, month: account.towerMonth).id), floor > account.tower ? 20 : 5) }
                account.tower = max(account.tower, floor)
            } else {
                // A floor lost keeps its key.
                account.wallet.add(.key(.tower), 1)
            }
        case .trial(let faction, let stage):
            if outcome.won {
                loot = rolled { Trial.reward(faction: faction, stage: stage, dice: &$0, nextID: $1) }
                if (account.trials[faction] ?? 0) < stage {
                    account.trials[faction] = stage
                    loot = loot + Trial.firstReward(faction: faction, stage: stage, seed: account.seed)
                }
            } else {
                account.wallet.add(.key(.trial), 1)
            }
        case .arena(let rival):
            count("battles.arena")
            if outcome.won { count("wins.arena"); addPoints(.arena, 1) }
            let points = Arena.points(won: outcome.won, rating: account.arena.rating, against: rival.rating)
            account.arena.rating = max(0, account.arena.rating + points)
            if outcome.won { account.arena.wins += 1 } else { account.arena.losses += 1 }
            account.arena.rivals.removeAll { $0.name == rival.name }
            loot = Arena.reward(won: outcome.won, dice: &dice)
            let league = Arena.League.of(account.arena.rating).rawValue
            if league > account.arena.bestLeague {
                account.arena.bestLeague = league
                log(.league(league), notify: true)
            }
        }
        log(.battle(venue: venue.team, won: outcome.won, stars: 0))
        take(loot, team: outcome.won || isKeyed(venue) ? team.map(\.id) : [])
        let fought = Fought(venue: venue.team, setup: setup, outcome: outcome, loot: loot)
        battles.append(fought)
        return fought
    }

    func isKeyed(_ venue: Venue) -> Bool { venue.key != nil }

    /// Whether the player has opened it yet.
    public func isOpen(_ venue: Venue) -> Bool {
        switch venue {
        case .campaign(let id): return id <= account.frontier
        case .dungeon(let d, let stage): return stage <= (account.dungeons[d.rawValue] ?? 0) + 1 && account.campaign.count >= (d.keep != nil ? Gates.keeps : Gates.dungeons)
        case .colossus(let level): return level.rawValue == 0 || (account.colossus[level.rawValue - 1] ?? 0) >= Colossus.Level(rawValue: level.rawValue - 1)!.chests[2]
        case .tower(let floor): return floor <= min(Tower.floors, account.tower + 1) && account.campaign.count >= Gates.tower
        case .trial(let faction, let stage): return stage <= (account.trials[faction] ?? 0) + 1 && account.campaign.count >= Gates.trials
        case .arena: return account.campaign.count >= Gates.arena
        }
    }

    /// Campaign stages won before each place opens.
    public enum Gates {
        public static let keeps = 7
        public static let arena = 10
        public static let dungeons = 14
        public static let tower = 21
        public static let trials = 28
    }

    /// Fragments that make a boss join.
    public static let fragmentsNeeded = 60

    /// A boss of the pack joins, paid in its fragments.
    @discardableResult
    public mutating func assemble(_ kind: String) -> Hero? {
        guard Roster.byID[kind]?.isBoss == true, account.wallet.pay(.fragment(kind), Double(Play.fragmentsNeeded)) else { return nil }
        let hero = give(kind)
        if let hero { log(.summoned(hero.kind, .primal), notify: true) }
        return hero
    }

    /// Puts a loot where it belongs: items in the wallet, gear in the vault, heroes in the guild, experience on the team.
    public mutating func take(_ loot: Loot, team: [String] = []) {
        for (id, amount) in loot.items { if let item = Item(id: id) { account.wallet.add(item, amount) } }
        // Gold won, apart from what is spent: the return report tells what came in.
        if let gold = loot.items[Item.gold.id], gold > 0 { count("earned.gold", gold) }
        for piece in loot.pieces {
            if let below = account.programme.sellsBelow, piece.rarity < below, piece.stars < 6 {
                account.wallet.add(.gold, GearRules.price(piece))
                count("sold")
            } else {
                account.pieces.append(piece)
                if piece.rarity >= .legendary { log(.gear(piece.rarity, stars: piece.stars), notify: true) }
            }
        }
        for kind in loot.heroes { if let hero = give(kind) { log(.summoned(hero.kind, .sacred), notify: true) } }
        guard loot.xp > 0 else { return }
        for id in team {
            guard let k = account.heroes.firstIndex(where: { $0.id == id }) else { continue }
            let levels = account.heroes[k].gain(xp: loot.xp)
            if levels > 0 { count("levels", Double(levels)) }
        }
    }

    // MARK: Heroes

    /// Opens shards: who answers.
    @discardableResult
    public mutating func summon(_ kind: ShardKind, times: Int = 1) -> [Hero] {
        var out: [Hero] = []
        for _ in 0..<times {
            guard account.wallet.pay(.shard(kind), 1) else { break }
            let doubled: Rarity? = account.event.theme == .summons ? .legendary : nil
            let data = Summoning.call(kind, counters: &account.counters, dice: &dice, doubled: doubled)
            guard let hero = give(data.id) else { continue }
            out.append(hero)
            count("summons")
            count("summons.\(kind.rawValue)")
            addPoints(.summons, [1, 2, 8, 40, 200, 600][data.rarity.rawValue])
            log(.summoned(data.id, kind), notify: data.rarity >= .epic)
        }
        return out
    }

    /// A hero at its cap gains a star: as many heroes of the same stars (or spirits) are given for it.
    @discardableResult
    public mutating func rankUp(_ id: String, fodder: [String], spirits: Int = 0) -> Bool {
        guard let k = account.heroes.firstIndex(where: { $0.id == id }) else { return false }
        let hero = account.heroes[k]
        guard hero.stars < Growth.maxStars, hero.isMaxed else { return false }
        let food = fodder.compactMap { f in account.heroes.first { $0.id == f && $0.id != id && !$0.isLocked && $0.stars == hero.stars } }
        guard food.count + spirits >= hero.stars, account.wallet.has(.spirit(stars: hero.stars), Double(spirits)) else { return false }
        let used = food.prefix(hero.stars - spirits)
        account.wallet.pay(.spirit(stars: hero.stars), Double(spirits))
        for f in used { release(f.id) }
        guard let j = account.heroes.firstIndex(where: { $0.id == id }) else { return false }
        account.heroes[j].stars += 1
        account.heroes[j].level = 1
        account.heroes[j].xp = 0
        count("ranks")
        count("ranks.\(account.heroes[j].stars)")
        addPoints(.ranks, Double(account.heroes[j].stars * 3))
        log(.ranked(account.heroes[j].kind, stars: account.heroes[j].stars), notify: account.heroes[j].stars >= 5)
        return true
    }

    /// Lets a hero go: its gear comes back to the vault.
    public mutating func release(_ id: String) {
        guard let hero = account.hero(id) else { return }
        for pieceID in hero.gear.values { if let p = account.pieces.firstIndex(where: { $0.id == pieceID }) { account.pieces[p].wornBy = nil } }
        account.heroes.removeAll { $0.id == id }
        for key in account.teams.keys { account.teams[key]?.removeAll { $0 == id } }
    }

    /// Potions for one step of ascension.
    public static func ascensionCost(step: Int, rarity: Rarity) -> [(size: Int, count: Int)] {
        let scale = 1 + rarity.rawValue / 2
        switch step {
        case 0: return [(1, 2 * scale)]
        case 1: return [(1, 4 * scale), (2, 1 * scale)]
        case 2: return [(2, 3 * scale)]
        case 3: return [(2, 5 * scale), (3, 1 * scale)]
        case 4: return [(3, 3 * scale)]
        default: return [(3, 6 * scale)]
        }
    }

    @discardableResult
    public mutating func ascend(_ id: String) -> Bool {
        guard let k = account.heroes.firstIndex(where: { $0.id == id }), account.heroes[k].ascension < 6 else { return false }
        let hero = account.heroes[k], cost = Play.ascensionCost(step: hero.ascension, rarity: hero.data.rarity)
        guard account.heroes[k].stars > hero.ascension, cost.allSatisfy({ account.wallet.has(.potion(hero.data.affinity, size: $0.size), Double($0.count)) }) else { return false }
        for c in cost { account.wallet.pay(.potion(hero.data.affinity, size: c.size), Double(c.count)) }
        account.heroes[k].ascension += 1
        count("ascensions")
        log(.ascended(hero.kind, step: account.heroes[k].ascension), notify: true)
        return true
    }

    /// A skill book into a skill.
    @discardableResult
    public mutating func read(_ id: String, skill: Int) -> Bool {
        guard let k = account.heroes.firstIndex(where: { $0.id == id }) else { return false }
        let hero = account.heroes[k], data = hero.data
        guard data.skills.indices.contains(skill), hero.skillLevels[skill] <= data.skills[skill].upgrades.count else { return false }
        let book = Item.book(max(.rare, data.rarity > .legendary ? .legendary : data.rarity))
        guard account.wallet.pay(book, 1) else { return false }
        account.heroes[k].skillLevels[skill] += 1
        count("books")
        return true
    }

    @discardableResult
    public mutating func learn(_ id: String, mastery: String) -> Bool {
        guard let k = account.heroes.firstIndex(where: { $0.id == id }), let m = Mastery.byID[mastery] else { return false }
        guard Mastery.canLearn(m, knowing: account.heroes[k].masteries, level: account.heroes[k].level + (account.heroes[k].stars - 1) * 10) else { return false }
        guard account.wallet.pay(.scroll(m.scroll), Double(m.cost / 50)) else { return false }
        account.heroes[k].masteries.append(mastery)
        count("masteries")
        return true
    }

    // MARK: Gear

    public mutating func equip(_ pieceID: String, on heroID: String) {
        guard let p = account.pieces.firstIndex(where: { $0.id == pieceID }), let h = account.heroes.firstIndex(where: { $0.id == heroID }) else { return }
        let piece = account.pieces[p]
        if let faction = piece.faction, faction != account.heroes[h].data.faction { return }
        if let old = account.heroes[h].gear[piece.slot.rawValue], let o = account.pieces.firstIndex(where: { $0.id == old }) { account.pieces[o].wornBy = nil }
        if let previous = piece.wornBy, let w = account.heroes.firstIndex(where: { $0.id == previous }) { account.heroes[w].gear[piece.slot.rawValue] = nil }
        account.heroes[h].gear[piece.slot.rawValue] = pieceID
        account.pieces[p].wornBy = heroID
    }

    public mutating func unequip(_ pieceID: String) {
        guard let p = account.pieces.firstIndex(where: { $0.id == pieceID }), let worn = account.pieces[p].wornBy, let h = account.heroes.firstIndex(where: { $0.id == worn }) else { return }
        account.heroes[h].gear[account.pieces[p].slot.rawValue] = nil
        account.pieces[p].wornBy = nil
    }

    /// One try at the next level of a piece, for gold.
    @discardableResult
    public mutating func upgrade(_ pieceID: String) -> Bool? {
        guard let p = account.pieces.firstIndex(where: { $0.id == pieceID }), account.pieces[p].level < GearRules.maxLevel else { return nil }
        let piece = account.pieces[p], cost = GearRules.upgradeCost(from: piece.level, stars: piece.stars, rarity: piece.rarity)
        guard account.wallet.pay(.gold, cost) else { return nil }
        count("upgrades")
        let done = account.pieces[p].upgrade(dice: &dice)
        if done {
            addPoints(.gear, account.pieces[p].level % 4 == 0 ? 8 : 1)
            if account.pieces[p].level == GearRules.maxLevel { count("upgrades.16") }
        }
        return done
    }

    public mutating func sell(_ pieceID: String) {
        guard let piece = account.piece(pieceID), !piece.isLocked else { return }
        unequip(pieceID)
        account.pieces.removeAll { $0.id == pieceID }
        account.wallet.add(.gold, GearRules.price(piece))
        count("sold")
    }

    /// The best of the vault on a hero, slot by slot, for what its role needs.
    public mutating func outfit(_ heroID: String) {
        guard let hero = account.hero(heroID) else { return }
        let wants = Play.wants(hero.data.role)
        for slot in Slot.allCases {
            let free = account.pieces.filter { $0.slot == slot && ($0.wornBy == nil || $0.wornBy == heroID) && ($0.faction == nil || $0.faction == hero.data.faction) }
            guard let best = free.max(by: { Play.worth($0, wants) < Play.worth($1, wants) }) else { continue }
            if hero.gear[slot.rawValue] != best.id { equip(best.id, on: heroID) }
        }
    }

    static func wants(_ role: Role) -> [Stat: Double] {
        switch role {
        case .attack: [.attack: 1, .critRate: 1.2, .critDamage: 1, .speed: 1.5, .health: 0.3, .defense: 0.2]
        case .defense: [.defense: 1, .health: 0.6, .speed: 1.4, .accuracy: 0.8, .resistance: 0.6]
        case .health: [.health: 1, .defense: 0.6, .speed: 1.4, .resistance: 0.6]
        case .support: [.speed: 1.8, .accuracy: 1, .resistance: 0.8, .health: 0.6, .defense: 0.5]
        }
    }

    /// How good a piece is for these wishes, roughly in percent of a hero's stats.
    static func worth(_ piece: Piece, _ wants: [Stat: Double]) -> Double {
        func value(_ kind: Bonus.Kind, _ amount: Double) -> Double {
            let stat = kind.stat, weight = wants[stat] ?? 0.1
            let percent: Double = switch kind {
            case .share: amount
            case .flat(.health): amount / 200
            case .flat(.attack), .flat(.defense): amount / 12
            case .flat(.speed): amount * 1.1
            case .flat(.accuracy), .flat(.resistance): amount / 2.5
            case .flat: amount
            }
            return percent * weight
        }
        var total = value(piece.main, piece.mainValue) + piece.subs.reduce(0) { $0 + value($1.kind, $1.value) }
        if let set = piece.set { total += set.power != nil ? 6 : 3 }
        return total
    }

    // MARK: The week's tournament

    mutating func addPoints(_ theme: EventState.Theme, _ amount: Double) {
        guard account.event.theme == theme else { return }
        account.event.points += amount
    }
}

extension Array where Element == HeroData {
    func shuffledIDs(seed: UInt64) -> [String] {
        var dice = Dice(seed, 0x5EED)
        return dice.sample(self, count).map(\.id)
    }
}
