import Foundation

/// Who goes, and what they wear. The two are settled together: the strongest four are the strongest once dressed in the
/// best the guild owns, armory and those at home included. A locked piece stays on whoever wears it.
struct Muster {
    /// The four, dressed as they would leave.
    private(set) var heroes: [Hero] = []

    private let chest: [Item]
    /// What the guild gives everyone: relics, hall, stars.
    private let shared: [Perk]
    private var options: [String: [Slot: [(item: Item, gain: Double)]]] = [:]
    private var ordinary: [String: Double] = [:]
    /// How many pieces each hero considers for a slot: enough for the four to want the same one.
    private static let depth = 4
    private static let finalists = 4

    /// The best four of all. `current`: those who march today, who keep their place unless others do better. `isThorough`:
    /// every good team is tried in battle; otherwise only the most promising one, and only when it is not today's.
    init(_ all: [Hero], stash: [Item], current: [String] = [], shared: [Perk] = [], isThorough: Bool = true) {
        self.init(chest: all, stash, shared)
        let size = min(GuildState.companySize, all.count)
        guard size > 0 else { return }
        // Two of the same trade are helped by the same gear: the third best of a trade never goes.
        let trades = Dictionary(grouping: all.map { ($0, StewardMind.promise($0)) }) { $0.0.heroClass }
        let able = HeroClass.allCases.flatMap { (trades[$0] ?? []).sorted { ($0.1, $1.0.id) > ($1.1, $0.0.id) }.prefix(2) }
        consider(able.map(\.0))
        let ranked = able.map { hero, promise in (hero, promise * exp(Slot.allCases.reduce(0) { $0 + (options[hero.id]?[$1]?.first?.gain ?? 0) })) }
            .sorted { ($0.1, $1.0.id) > ($1.1, $0.0.id) }
        var pool = Array(ranked.prefix(9))
        // Never leave the only tank or healer at home for want of a look.
        for role in [Role.tank, .healer] where !pool.contains(where: { $0.0.heroClass.role == role }) {
            if let one = ranked.first(where: { $0.0.heroClass.role == role }) { pool.append(one) }
        }
        let promises = Dictionary(uniqueKeysWithValues: able.map { ($0.0.id, $0.1) })
        var teams: [(heroes: [Hero], worth: Double)] = []
        func search(_ from: Int, _ team: [Hero]) {
            if team.count == size {
                let (dressed, gains) = share(team, promises)
                teams.append((dressed, StewardMind.teamWorth(team.map { ($0, promises[$0.id]! * exp(gains[$0.id] ?? 0)) })))
                return
            }
            guard pool.count - from >= size - team.count else { return }
            for i in from..<pool.count { search(i + 1, team + [pool[i].0]) }
        }
        search(0, [])
        // The estimate picks a few teams. Then they fight, and the best fighters go.
        let ranking = teams.enumerated().sorted { ($0.element.worth, $1.offset) > ($1.element.worth, $0.offset) }.map(\.element.heroes)
        var rivals = ranking.prefix(isThorough ? Muster.finalists : 1).map { fitted($0) }
        let today = current.compactMap { id in all.first { $0.id == id } }
        if today.count == size {
            consider(today)
            let dressed = fitted(share(today, Dictionary(uniqueKeysWithValues: today.map { ($0.id, StewardMind.promise($0)) })).0)
            if isThorough {
                rivals = [today, dressed] + rivals
            } else if Set(rivals[0].map(\.id)) != Set(current) {
                rivals = [dressed] + rivals
            }
        }
        heroes = Trial(shared: shared, runs: isThorough ? 6 : 3).best(rivals)
        let order = Dictionary(uniqueKeysWithValues: HeroClass.allCases.enumerated().map { ($1, $0) })
        heroes.sort { (order[$0.heroClass]!, $0.id) < (order[$1.heroClass]!, $1.id) }
    }

    /// The best gear for these, in their order.
    init(dressing ids: [String], of all: [Hero], stash: [Item], shared: [Perk] = []) {
        self.init(chest: all, stash, shared)
        let team = ids.compactMap { id in all.first { $0.id == id } }
        consider(team)
        let weight = Dictionary(uniqueKeysWithValues: team.map { ($0.id, StewardMind.promise($0)) })
        heroes = Trial(shared: shared).best([team, fitted(share(team, weight).0), fitted(team)])
    }

    private init(chest all: [Hero], _ stash: [Item], _ shared: [Perk]) {
        self.shared = shared
        chest = stash + all.flatMap { hero in Slot.allCases.compactMap { hero[$0] }.filter { !$0.isLocked } }
    }

    // MARK: What suits whom

    private mutating func consider(_ all: [Hero]) {
        // Each trade looks through the whole chest once; each hero then tries what their trade kept.
        var kept: [HeroClass: [Slot: [Item]]] = [:]
        for hero in all.sorted(by: { ($0.level, $1.id) > ($1.level, $0.id) }) where kept[hero.heroClass] == nil {
            kept[hero.heroClass] = shortlist(chest, for: hero).mapValues { $0.map(\.item) }
        }
        for hero in all {
            ordinary[hero.id] = StewardMind.ordinary(hero)
            var own = shortlist(Slot.allCases.flatMap { kept[hero.heroClass]?[$0] ?? [] }, for: hero)
            for slot in Slot.allCases { if let item = hero[slot], item.isLocked { own[slot] = [(item, 0)] } }
            options[hero.id] = own
        }
    }

    private func shortlist(_ items: [Item], for hero: Hero) -> [Slot: [(item: Item, gain: Double)]] {
        let stand = StewardMind.bare(hero), before = Sheet(stand).rating(hero.heroClass, level: hero.level)
        var out: [Slot: [(item: Item, gain: Double)]] = [:]
        for item in items where item.kind.fits(hero.heroClass) {
            out[item.slot, default: []].append((item, log(max(0.05, 1 + StewardMind.improvement(item, on: stand, before: before)))))
        }
        return out.mapValues { Array($0.sorted { ($0.gain, $1.item.id) > ($1.gain, $0.item.id) }.prefix(Muster.depth)) }
    }

    // MARK: Who gets what

    /// Slot by slot, each piece to the one it serves best, for the good of the four.
    private func share(_ team: [Hero], _ weight: [String: Double]) -> ([Hero], [String: Double]) {
        var team = team, gains: [String: Double] = [:]
        for slot in Slot.allCases {
            let wishes = team.map { options[$0.id]?[slot] ?? [] }
            var best: (picks: [Int?], worth: Double) = ([], -.infinity)
            func settle(_ i: Int, _ picks: [Int?], _ used: [String], _ worth: Double) {
                guard i < team.count else {
                    if worth > best.worth { best = (picks, worth) }
                    return
                }
                var isFree = false
                for (k, wish) in wishes[i].enumerated() where !used.contains(wish.item.id) {
                    settle(i + 1, picks + [k], used + [wish.item.id], worth + wish.gain * (weight[team[i].id] ?? 1))
                    isFree = true
                    // Nobody else wants it: no need to look at lesser ones.
                    if !wishes.indices.contains(where: { $0 != i && wishes[$0].contains { $0.item.id == wish.item.id } }) { break }
                }
                // Empty hands are worse than any find.
                if !isFree { settle(i + 1, picks + [nil], used, worth - 3 * (weight[team[i].id] ?? 1)) }
            }
            settle(0, [], [], 0)
            for (i, pick) in best.picks.enumerated() {
                team[i][slot] = pick.map { wishes[i][$0].item }
                gains[team[i].id, default: 0] += pick.map { wishes[i][$0].gain } ?? -3
            }
        }
        return (team, gains)
    }

    /// Tries things on for real: pieces weigh on each other, and a set is worth more than its parts.
    private func fitted(_ start: [Hero]) -> [Hero] {
        func worth(_ hero: Hero) -> Double { StewardMind.strength(hero, against: ordinary[hero.id] ?? StewardMind.ordinary(hero)) }
        var team = start, strength = start.map(worth)
        func holder(_ item: Item) -> Int? { team.firstIndex { $0[item.slot]?.id == item.id } }
        /// Keeps the change if the four are better for it.
        func attempt(_ changes: [(Int, Hero)]) -> Bool {
            let new = changes.map { worth($0.1) }
            guard new.reduce(0, +) > changes.reduce(0, { $0 + strength[$1.0] }) * 1.0005 else { return false }
            for (change, value) in zip(changes, new) { (team[change.0], strength[change.0]) = (change.1, value) }
            return true
        }
        for _ in 0..<2 {
            var moved = false
            for i in team.indices {
                for slot in Slot.allCases where team[i][slot]?.isLocked != true || options[team[i].id]?[slot]?.count != 1 {
                    for wish in options[team[i].id]?[slot] ?? [] where team[i][slot]?.id != wish.item.id {
                        var taker = team[i]
                        taker[slot] = wish.item
                        guard let j = holder(wish.item) else {
                            moved = attempt([(i, taker)]) || moved
                            continue
                        }
                        // Worn by another of the four: a swap, if what they get back fits.
                        guard let back = team[i][slot], back.kind.fits(team[j].heroClass) else { continue }
                        var giver = team[j]
                        giver[slot] = back
                        moved = attempt([(i, taker), (j, giver)]) || moved
                    }
                }
                for set in GearSet.all {
                    var wearer = team[i], pieces = 0
                    for slot in GearSet.slots {
                        if wearer[slot]?.setID == set.id { pieces += 1; continue }
                        guard wearer[slot]?.isLocked != true,
                              let piece = chest.filter({ $0.setID == set.id && $0.slot == slot && $0.kind.fits(wearer.heroClass) && holder($0) == nil }).max(by: { ($0.level, $0.id) < ($1.level, $1.id) })
                        else { continue }
                        wearer[slot] = piece
                        pieces += 1
                    }
                    if pieces >= 2, wearer != team[i] { moved = attempt([(i, wearer)]) || moved }
                }
            }
            if !moved { break }
        }
        return team
    }
}

/// The only judge that counts: teams sent down the same stretch, deep enough for none to walk through it.
struct Trial {
    let shared: [Perk]
    /// Stretches each team walks.
    var runs = 6
    /// Which draws the fights use.
    var seed: UInt64 = 11

    /// The first of the teams that nobody beats by more than luck would.
    func best(_ teams: [[Hero]]) -> [Hero] {
        let teams = teams.filter { !$0.isEmpty }
        guard teams.count > 1 else { return teams.first ?? [] }
        // As deep as the first of them gets halfway.
        let level = Double(teams[0].map(\.level).max() ?? 1)
        var low = max(1, level * 0.4), high = level * 2.2 + 10
        for _ in 0..<5 {
            let middle = (low + high) / 2
            if score(teams[0], depth: middle, runs: max(1, runs / 3)) > 0.5 { low = middle } else { high = middle }
        }
        var best = teams[0], top = score(teams[0], depth: low, runs: runs)
        for team in teams.dropFirst() {
            let score = score(team, depth: low, runs: runs)
            if score > top + 0.005 { (best, top) = (team, score) }
        }
        return best
    }

    /// How much of the way a team makes, 0 to 1: each run is a pack, a pack and its elite, then a boss, wounds carried along
    /// as they are in the Delve. Every layer has its turn.
    func score(_ team: [Hero], depth: Double, runs: Int) -> Double {
        let company = Company(team, shared: shared)
        let rested = zip(company.heroes, company.sheets).map { hero, sheet in
            var fighter = sheet.fighter(hero)
            fighter.health = fighter.maxHealth
            return fighter
        }
        var total = 0.0
        for run in 0..<runs {
            let place = Biome.allCases[run * 5 % Biome.allCases.count].data
            var fighters = rested
            for step in 0..<3 {
                let foes = step == 2
                    ? [DelveRules.foe(place.bosses[run % place.bosses.count], depth: depth, scale: .boss, perks: company.foePerks)]
                    : (0..<4).map { DelveRules.foe(place.monsters[(run + step + $0 * 3) % place.monsters.count], depth: depth, scale: step == 1 && $0 == 0 ? .elite : .plain, perks: company.foePerks) }
                let outcome = Battle.run(BattleSetup(heroes: fighters, foes: foes, seed: Dice.mix(seed &+ UInt64(run * 3 + step))), recording: false)
                guard outcome.won else {
                    total += 1 - outcome.health.suffix(foes.count).reduce(0, +) / max(1, foes.reduce(0) { $0 + $1.maxHealth })
                    break
                }
                total += 1
                for i in fighters.indices {
                    let share = outcome.health[i] / max(1, fighters[i].maxHealth)
                    fighters[i].health = fighters[i].maxHealth * (share <= 0 ? 0.2 : min(1, share + company.recovery / 100))
                }
            }
        }
        return total / Double(runs * 3)
    }
}
