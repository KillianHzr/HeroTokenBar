import Foundation

/// Months of play in seconds, to see where the numbers lead:
/// `HeroTokenBar --balance <days> <rooms a day> <engaged|passive|classes|walls>`.
enum Balance {
static func run(_ arguments: [String]) {
let days = Int(arguments.first ?? "30") ?? 30
let roomsPerDay = Int(arguments.dropFirst().first ?? "100") ?? 100
let profile = arguments.dropFirst(2).first ?? "engaged"
if profile == "classes" {
    // How deep a company of level 60 in rare gear still wins half of its battles, by who is in it.
    func depth(_ classes: [HeroClass], boss: Bool) -> Double {
        var sum = 0.0
        for seed in 0..<6 {
            var dice = Dice(UInt64(seed), 99)
            let heroes = classes.enumerated().map { i, c -> Hero in
                var h = Hero(id: "h\(i)", cast: Cast.nobody(c).id)
                h.level = 60
                for slot in Slot.allCases { h[slot] = LootMaker.item(level: 60, rarity: .rare, for: c, slot: slot, id: "\(i)\(slot)", dice: &dice) }
                for t in 0..<4 { h.talents[t] = StewardMind.talent(h, tier: t) }
                return h
            }
            let company = Company(heroes, shared: [])
            var low = 20.0, high = 160.0
            while high - low > 1 {
                let mid = (low + high) / 2
                var won = 0
                for k in 0..<24 {
                    var d = Dice(UInt64(seed * 100 + k), UInt64(mid))
                    let biome = d.pick(Biome.allCases)
                    let foes = boss ? [DelveRules.foe(d.pick(biome.data.bosses), depth: mid, scale: .boss)]
                        : (0..<4).map { _ in DelveRules.foe(d.pick(biome.data.monsters), depth: mid) }
                    if Battle.run(BattleSetup(heroes: company.fighters, foes: foes, seed: d.next(), flasks: 1), recording: false).won { won += 1 }
                }
                if won >= 12 { low = mid } else { high = mid }
            }
            sum += low
        }
        return sum / 6
    }
    func show(_ label: String, _ c: [HeroClass]) { print(label.padding(toLength: 44, withPad: " ", startingAt: 0), String(format: "crowd %.0f  boss %.0f", depth(c, boss: false), depth(c, boss: true))) }
    for c in HeroClass.allCases where c != .warden && c != .cleric { show("warden cleric ranger + \(c.rawValue)", [.warden, c, .ranger, .cleric]) }
    for c in HeroClass.allCases where c.row == .front { show("front \(c.rawValue) + cleric ranger pyro", [c, .ranger, .pyromancer, .cleric]) }
    for c in [HeroClass.cleric, .bard, .monk, .frostweaver, .occultist, .runesmith] { show("mender \(c.rawValue) + warden ranger pyro", [.warden, c, .ranger, .pyromancer]) }
    show("no front", [.ranger, .pyromancer, .stormcaller, .cleric]); show("four fighters", [.reaver, .shadowblade, .monk, .runesmith])
    return
}
if profile == "walls" { return walls(days, roomsPerDay) }
if FileManager.default.fileExists(atPath: profile), let data = FileManager.default.contents(atPath: profile), let state = try? SaveFile.decode(data).guild {
    // How a real guild should fare: the odds of its next boss, defeat after defeat.
    for setbacks in 0..<6 {
        var tried = state
        tried.delve.setbacks = setbacks
        let forecast = Forecast.run(tried, at: Date(), tries: 60)
        print("\(Waypoint(floor: state.delve.floor).text), \(setbacks) defeats: region \(Int(forecast.camp * 100))%, boss \(Int(forecast.boss * 100))%")
    }
    return
}
for (n, founders) in Founders.all.enumerated() {
    var now = Date(timeIntervalSince1970: 1_790_000_000)
    var state = GuildState.found(name: "Lab", founders: founders, seed: UInt64(4242 + n), pace: Pace.reference, now: now)
    state.steward.patience = 0
    print("== \(founders.id)")
    let clock = Date()
    var wipesBefore = 0.0
    for day in 1...days {
        for _ in 0..<roomsPerDay {
            now += 8 * 3600 / Double(roomsPerDay)
            var delver = Delver(state, now: now)
            delver.prepare()
            _ = delver.feed(max(1, delver.state.delve.cost - delver.state.delve.tokens), limit: 1)
            state = delver.state
        }
        now += 16 * 3600
        if profile == "engaged" || state.flameTotal > 0 {
            var delver = Delver(state, now: now)
            delver.callAll()
            delver.state.calls.unseen = []
            if profile == "engaged" { delver.invest() }
            state = delver.state
        }
        if [1, 2, 3, 5, 7, 10, 14, 21, 30, 45, 60, 90, 120, 150, 180, 270, 365].contains(day) {
            let heroes = state.marching
            let gear = heroes.flatMap { h in Slot.allCases.compactMap { h[$0] } }
            let rar = Rarity.allCases.map { r in gear.filter { $0.rarity == r }.count }
            let avgLevel = gear.isEmpty ? 0 : gear.map(\.level).reduce(0, +) / gear.count
            let temper = gear.isEmpty ? 0 : gear.map(\.temper).reduce(0, +) / gear.count
            print("day \(day): floor \(state.delve.floor) camp \(state.delve.camp) best \(state.bestEver) lv \(heroes.map(\.level)) wipes +\(Int(state.tally["wipes"] - wipesBefore)) calls \(state.calls.total) heroes \(state.heroes.count) \(Cast.rarities.map { r in state.heroes.filter { $0.rarity == r }.count }) awake \(state.heroes.map(\.stars).reduce(0, +)) crests \(state.crests) [\(heroes.map { "\($0.heroClass.rawValue.prefix(4))\($0.rarity.rawValue)" }.joined(separator: " "))] gear lv\(avgLevel) +\(temper) \(rar) leg \(Int(state.tally["legendaries"])) relics \(state.relics.count) gold \(Numbers.short(state.gold)) ess \(Numbers.short(state.essence)) hall \(Building.allCases.map { state.level($0) }) bestiary \(state.tally.kills.count)/\(Monster.all.count) strange \(state.tally.strange.count)+\(state.tally.variants.count) pages \(state.tally.pages.count)")
            wipesBefore = state.tally["wipes"]
        }
    }
    print(String(format: "%.1f s", Date().timeIntervalSince(clock)))
}
}

/// How much each boss resists: the odds the first time a guild stands before it, how many times it was met before it fell,
/// and the day it fell.
private static func walls(_ days: Int, _ roomsPerDay: Int) {
    struct Wall { var odds: [Double] = [], tries: [Int] = [], day: [Int] = [] }
    var table: [Int: Wall] = [:]
    for seed in 0..<6 {
        var now = Date(timeIntervalSince1970: 1_790_000_000)
        var state = GuildState.found(name: "Lab", founders: Founders.all[seed % 3], seed: UInt64(77 + seed), pace: Pace.reference, now: now), tries: [Int: Int] = [:]
        state.steward.patience = 0
        for day in 1...days {
            for _ in 0..<roomsPerDay {
                now += 8 * 3600 / Double(roomsPerDay)
                var delver = Delver(state, now: now)
                delver.prepare()
                let floor = delver.state.delve.floor, isBoss = delver.roomAhead == .boss && delver.state.rift.run == nil
                if isBoss {
                    if tries[floor] == nil { table[floor, default: Wall()].odds.append(odds(delver.state, now)) }
                    tries[floor, default: 0] += 1
                }
                _ = delver.feed(max(1, delver.state.delve.cost - delver.state.delve.tokens), limit: 1)
                if isBoss, delver.arrivals > 0, table[floor]!.tries.count < table[floor]!.odds.count { table[floor]!.tries.append(tries[floor]!); table[floor]!.day.append(day) }
                state = delver.state
            }
            now += 16 * 3600
            var delver = Delver(state, now: now)
            delver.callAll()
            delver.state.calls.unseen = []
            delver.invest()
            state = delver.state
        }
        print("guild \(seed): floor \(state.delve.floor), best \(state.bestEver), level \(state.marching.map(\.level).max() ?? 1), \(Int(state.tally["wipes"])) defeats")
    }
    func mean(_ values: [Double]) -> Double { values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count) }
    for (floor, wall) in table.sorted(by: { $0.key < $1.key }) {
        print("boss \(floor): odds \(Int(mean(wall.odds) * 100))% (\(wall.odds.map { "\(Int($0 * 100))" }.joined(separator: " "))), tries \(String(format: "%.1f", mean(wall.tries.map(Double.init)))), day \(String(format: "%.1f", mean(wall.day.map(Double.init))))")
    }
}

private static func odds(_ state: GuildState, _ now: Date) -> Double {
    Double((0..<40).filter { i in
        var rehearsal = Delver(state, now: now, isRehearsal: true)
        rehearsal.state.delve.attempt = 1_000_000 + i
        return Battle.run(rehearsal.encounter(.boss).setup, recording: false).won
    }.count) / 40
}
}
