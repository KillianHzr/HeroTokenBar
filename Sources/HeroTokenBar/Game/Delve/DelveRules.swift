import Foundation

/// The numbers of the descent.
enum DelveRules {
    static let rooms = 5

    static func bossFloor(after floor: Int) -> Int { (max(0, floor - 1) / Biome.floors + 1) * Biome.floors }

    // MARK: Rewards

    /// Gold a plain fight gives.
    static func gold(floor: Int) -> Double { 6 * pow(1.035, Double(min(floor, 16_000))) }

    /// Experience for a plain monster.
    static func xp(depth: Double) -> Double { 10 * Curve.power(depth) }

    /// What a hero takes from it: the deepest lessons are lost on those who are not ready for them.
    static func lesson(depth: Double, level: Int) -> Double { min(1, Curve.power(Double(level) + 20 - depth)) }

    /// Those who trail behind the best of the company learn faster, until they are nearly level.
    static func catchUp(level: Int, best: Int) -> Double { min(6, 1 + 0.3 * Double(max(0, best - level))) }

    static func essence(floor: Int) -> Double { 2 * (1 + Double(floor) / 40) }

    /// The share of the haul lost when the company is carried back.
    static let defeatLoss = 0.35

    // MARK: Foes

    static let health = 120.0
    static let might = 14.0
    static let armor = 16.0

    /// Deep floors weigh a little more than heroes and gear alone keep up with: what keeps the descent endless.
    /// The first floors are kinder: two founders with borrowed swords have to live long enough to become a guild.
    static func pressure(_ depth: Double) -> Double { pow(1.005, min(depth, 14_000)) * (1 + 0.62 * min(1, max(0, depth - 1) / 20)) }

    /// The room an encounter fills: a couple of monsters at first, a crowd later.
    static func budget(floor: Int) -> Double { 1.5 + 1.9 * min(1, Double(floor - 1) / 22) }

    /// The flame a boss gives the first time it falls: one region in two or so, the best at the end of the campaign.
    static func flame(floor: Int) -> Flame? {
        guard floor % Biome.floors == 0 else { return nil }
        return [3: .plain, 5: .silver, 7: .plain, 9: .plain, 11: .plain, 13: .gold][Waypoint(floor: floor).region]
    }

    struct Scale: Sendable {
        var health = 1.0
        var power = 1.0
        static let plain = Scale()
        static let elite = Scale(health: 2.5, power: 1.22)
        static let guardian = Scale(health: 3.6, power: 1.28)
        static let boss = Scale(health: 5.6, power: 1.06)
        /// Bosses weigh more than their floor, the first ones above all: a company has to earn each region.
        static func boss(floor: Int) -> Scale {
            let region = Double(floor) / Double(Biome.floors), early = min(1, max(0, (region - 1) / 4)), late = min(1, max(0, (region - 5) / 5))
            let weight = 1.6 - 0.3 * early - 0.35 * late
            return Scale(health: boss.health * weight, power: boss.power * (1 + (weight - 1) / 2))
        }
    }

    /// `knowledge`: how well the guild knows it, from its kills.
    static func foe(_ monster: Monster, depth: Double, scale: Scale = .plain, traits: [EliteTrait] = [], perks: [Perk] = [], knowledge: Int = 0,
                    variant: Variant? = nil) -> Fighter {
        let build = monster.archetype.build
        let growth = Curve.power(depth) * pressure(depth)
        var bonus = Stats()
        var battle: [Perk] = []
        for perk in traits.flatMap(\.perks) {
            if case .stat(let stat, let value) = perk { bonus[stat] += value } else { battle.append(perk) }
        }
        for perk in perks { if case .foes(let stat, let value) = perk { bonus[stat] += value } }
        var stats = bonus
        func total(_ value: Double, _ stat: Stat) -> Double { value * growth * max(0.1, 1 + bonus[stat] / 100) }
        stats[.health] = total(health * build.health * scale.health * (variant?.health ?? 1), .health)
        stats[.power] = total(might * build.power * scale.power, .power)
        stats[.armor] = total(armor * build.armor, .armor)
        stats[.ward] = total(armor * build.ward, .ward)
        stats[.haste] += build.haste + (monster.isBoss ? 30 : 0)
        stats[.crit] += 5
        stats[.toughness] -= Double(knowledge) * Bestiary.step
        return Fighter(face: .monster(monster.id), level: depth, row: monster.archetype.row, stats: stats, health: stats[.health],
                       kit: monster.kit, perks: battle, affinities: monster.family.affinities, family: monster.family,
                       isElite: !traits.isEmpty, isBoss: monster.isBoss, variant: variant)
    }
}

/// The week's rift: one battle after another, each deeper than the last, until the company falls.
enum Rift {
    /// Behind the first boss.
    static let opensAt = Biome.floors + 1
    static let depthStep = 2.2

    static func start(bestEver: Int) -> Double { max(1, Double(bestEver) * 0.72) }

    /// Two routes' tempers, twisted into the week's rift: only what weighs on a battle, since there is nothing else there.
    static func twists(week: String) -> [Perk] {
        var dice = Dice(Dice.hash("rift:" + week))
        func battle(_ route: Route) -> [Perk] {
            route.perks.filter { perk in
                switch perk {
                case .aura, .foes: true
                default: false
                }
            }
        }
        return dice.sample(Route.all.filter { !battle($0).isEmpty }, 2).flatMap(battle)
    }

    static func biome(week: String, step: Int) -> Biome {
        var dice = Dice(Dice.hash("riftway:" + week))
        let order = dice.sample(Biome.allCases, Biome.allCases.count)
        return order[(step / 5) % order.count]
    }

    /// Every five steps, once a week each.
    enum Reward: Sendable, Equatable { case flame(Flame), relic, crests(Int) }

    static func reward(step: Int) -> Reward? {
        guard step > 0, step % 5 == 0 else { return nil }
        switch step {
        case 10: return .flame(.plain)
        case 25: return .flame(.silver)
        case 50: return .flame(.gold)
        default: return step % 10 == 5 ? .relic : .crests(step)
        }
    }
}
