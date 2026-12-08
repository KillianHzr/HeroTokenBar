import Foundation
@testable import HeroTokenBar

/// A fixed evening, and guilds made for the tests.
enum Sample {
    static let now = Date(timeIntervalSince1970: 1_796_600_000)

    static func guild(_ founders: Int = 0, seed: UInt64 = 7) -> GuildState {
        .found(name: "Test", founders: Founders.all[founders], seed: seed, pace: Pace.reference, now: now)
    }

    static func hero(_ heroClass: HeroClass, level: Int = 30, rarity: Rarity = .rare, geared: Bool = true, seed: UInt64 = 1) -> Hero {
        var dice = Dice(seed, Dice.hash(heroClass.rawValue))
        // Below epic, someone with nothing of their own; from there, the first of that trade and rank.
        let figure = rarity < .epic ? Cast.nobody(heroClass) : Cast.of(heroClass).first { $0.rarity == rarity }!
        var hero = Hero(id: heroClass.rawValue, cast: figure.id)
        hero.level = level
        hero.joined = now
        if geared { for slot in Slot.allCases { hero[slot] = LootMaker.item(level: level, rarity: .rare, for: heroClass, slot: slot, id: "\(heroClass.rawValue)\(slot.rawValue)", dice: &dice) } }
        return hero
    }

    static func fighter(_ heroClass: HeroClass, level: Int = 30) -> Fighter {
        let hero = hero(heroClass, level: level)
        return Sheet(hero).fighter(hero)
    }

    static func foe(_ id: String, depth: Double = 30, scale: DelveRules.Scale = .plain) -> Fighter {
        DelveRules.foe(Monster.byID[id]!, depth: depth, scale: scale)
    }

    /// A fighter that only does what the test asks.
    static func dummy(health: Double = 1000, power: Double = 100, kit: [Skill] = [], perks: [Perk] = [], row: Row = .front, _ points: [Stat: Double] = [:]) -> Fighter {
        var stats = Stats()
        stats[.health] = health
        stats[.power] = power
        for (stat, value) in points { stats[stat] = value }
        let attack = Skill("hit", Phrase("Hit", "Coup"), .physical, .frontFoe, [.strike(100, hits: 1)])
        return Fighter(face: .monster("cheeseRat"), level: 1, row: row, stats: stats, health: health, kit: kit.isEmpty ? [attack] : kit, perks: perks)
    }

    /// Crosses rooms, the steward settling everything at once.
    static func walk(_ state: GuildState, rooms: Int, from start: Date = now) -> GuildState {
        var state = state, date = start
        state.steward.patience = 0
        for _ in 0..<rooms {
            date += 300
            var delver = Delver(state, now: date)
            delver.prepare()
            // Flames wait for the player: here is one who never lets them.
            if delver.state.flameTotal > 0 {
                delver.callAll()
                delver.state.calls.unseen = []
            }
            let cost = delver.state.hunt?.cost ?? delver.state.rift.run?.cost ?? delver.state.delve.cost
            let paid = delver.state.hunt?.tokens ?? delver.state.rift.run?.tokens ?? delver.state.delve.tokens
            _ = delver.feed(max(1, cost - paid), limit: 1)
            state = delver.state
        }
        return state
    }
}
