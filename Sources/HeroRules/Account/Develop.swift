import Foundation

/// What the steward does with the heroes themselves: who fights where, and who grows first. The player only says whom to
/// build first (`Account.focus`) and may pin heroes to a team (`Account.pins`).
extension Play {
    /// Every team the steward keeps, by key.
    static var teamKeys: [String] {
        ["campaign", "arena", "colossus", "tower", "keep"] + Dungeon.allCases.filter { $0.keep == nil }.map { "dungeon.\($0.rawValue)" } + Faction.all.map { "trial.\($0.id)" }
    }

    static func seats(_ key: String) -> Int { key == "campaign" || key == "arena" ? 4 : 5 }

    /// The gear dungeon of the week: each open one in turn, so that every boss is met.
    public var dungeonOfTheWeek: Dungeon? {
        let open = Dungeon.allCases.filter { $0.keep == nil && isOpen(.dungeon($0, stage: 1)) }
        return open.isEmpty ? nil : open[account.event.weekIndex % open.count]
    }

    /// Where the energy goes, by the week's goal: shares by use ("campaign", "dungeon.<name>", "keep").
    public var weekShares: [String: Double] {
        let programme = account.programme
        guard programme.week != .custom else { return programme.shares }
        let dungeon = dungeonOfTheWeek.map { "dungeon.\($0.rawValue)" }
        let (campaign, gear, keeps): (Double, Double, Double) = switch programme.week {
        case .balanced: (0.5, 0.3, 0.2)
        case .growth: (0.8, 0.1, 0.1)
        case .gear: (0.3, 0.6, 0.1)
        case .potions: (0.3, 0.1, 0.6)
        case .custom: (0, 0, 0)
        }
        var out: [String: Double] = ["campaign": campaign]
        if let dungeon { out[dungeon] = gear } else { out["campaign"] = campaign + gear }
        if isOpen(.dungeon(.tideKeep, stage: 1)) { out["keep"] = keeps } else { out["campaign", default: 0] += keeps }
        return out
    }

    /// The market, by rule: what helps growth, while gold stays above the hall's reserve and crystals above a cushion. Shards
    /// bought wait for the player, as every shard. Never arena keys: the steward spends tickets, it does not buy them.
    mutating func shop() {
        for offer in account.market.offers.sorted(by: { $0.id < $1.id }) where !offer.bought {
            guard let item = Item(id: offer.item), let currency = Item(id: offer.currency) else { continue }
            if case .key = item { continue }
            let floor = currency == .gold ? Play.hallReserve : Play.crystalCushion
            guard account.wallet[currency] - offer.price >= floor else { continue }
            _ = buy(offer.id)
        }
    }

    /// Crystals the market leaves untouched.
    static let crystalCushion = 500.0

    /// Gold the hall leaves for gear: upgrades come first.
    static let hallReserve = 150_000.0

    /// Whom the steward builds first: the player's choice, else the strongest campaign hero below six stars.
    public var focusHeroes: [Hero] {
        let chosen = account.focus.compactMap { account.hero($0) }
        if !chosen.isEmpty { return chosen }
        let team = account.team(.campaign(.first)).filter { $0.stars < Growth.maxStars }
        return team.max { (Sheet($0, gear: account.gear(of: $0)).power, $1.id) < (Sheet($1, gear: account.gear(of: $1)).power, $0.id) }.map { [$0] } ?? []
    }

    /// Every team, the strongest heroes allowed, pinned ones first; training seats go to the focus, then to the rarest.
    mutating func compose() {
        var power: [String: Double] = [:]
        for hero in account.heroes { power[hero.id] = Sheet(hero, gear: account.gear(of: hero)).power }
        let ranked = account.heroes.sorted { (power[$0.id] ?? 0, $0.id) > (power[$1.id] ?? 0, $1.id) }
        for key in Play.teamKeys {
            let faction = key.hasPrefix("trial.") ? String(key.dropFirst(6)) : nil
            let allowed = faction.map { f in ranked.filter { $0.data.faction == f } } ?? ranked
            let ids = Set(allowed.map(\.id))
            let pinned = (account.pins[key] ?? []).filter(ids.contains)
            let team = pinned + allowed.map(\.id).filter { !pinned.contains($0) }
            account.teams[key] = Array(team.prefix(Play.seats(key)))
        }
        let marching = Set(account.teams["campaign"] ?? [])
        let focus = focusHeroes.map(\.id).filter { !marching.contains($0) }
        let promising = account.heroes.filter { !marching.contains($0.id) && !focus.contains($0.id) && $0.data.rarity >= .epic && !$0.isMaxed }
            .sorted { ($0.data.rarity, power[$0.id] ?? 0, $0.id) > ($1.data.rarity, power[$1.id] ?? 0, $1.id) }.map(\.id)
        account.teams["training"] = Array((focus + promising).prefix(Play.trainingSeats))
    }

    /// The focus first, then the campaign's heroes: ascensions, skill books, masteries; then the hall.
    mutating func develop() {
        var order = focusHeroes.map(\.id)
        for id in account.teams["campaign"] ?? [] where !order.contains(id) { order.append(id) }
        for id in order {
            guard let hero = account.hero(id) else { continue }
            var rounds = 0
            while rounds < 6, ascend(id) { rounds += 1 }
            for skill in hero.data.skills.indices { rounds = 0; while rounds < 6, read(id, skill: skill) { rounds += 1 } }
            for mastery in Mastery.all { _ = learn(id, mastery: mastery.id) }
        }
        for affinity in Affinity.allCases { for stat in Hall.stats where account.wallet[.gold] > Play.hallReserve { _ = build(affinity, stat) } }
    }
}
