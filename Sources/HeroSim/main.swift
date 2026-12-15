import Foundation
import HeroRules

/// `HeroSim <days> [tokens a day in millions] [seed]`: a player who opens the app now and then, the steward the rest of the time.
// Line by line even into a file, so a long run can be read while it goes and keeps what it printed if it stops.
setvbuf(stdout, nil, _IOLBF, 0)
let arguments = CommandLine.arguments.dropFirst().map { $0 }
let days = Int(arguments.first ?? "30") ?? 30
let pace = (Double(arguments.dropFirst().first ?? "300") ?? 300) * 1e6
let seed = UInt64(arguments.dropFirst(2).first ?? "7") ?? 7
var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(identifier: "UTC")!
var now = Date(timeIntervalSince1970: 1_796_000_000)
var account = Play.found(name: "Sim", starter: Play.starters[0], seed: seed, now: now)
let clock = Date()
let start = now

func report(_ day: Int, _ a: Account) {
    let frontier = a.frontier
    let rarities = Rarity.allCases.map { r in a.heroes.filter { $0.data.rarity == r }.count }
    let team = a.team(.campaign(.first))
    let teamText = team.map { "\($0.data.rarity.rawValue)\($0.stars)*\($0.level)" }.joined(separator: " ")
    let dungeons = Dungeon.allCases.map { "\(a.dungeons[$0.rawValue] ?? 0)" }.joined(separator: "/")
    let colossus = Colossus.Level.allCases.last { (a.colossus[$0.rawValue] ?? 0) > 0 }
    let chest = colossus.map { Colossus.chest(a.colossus[$0.rawValue] ?? 0, level: $0) } ?? 0
    let trials = a.trials.values.reduce(0, +)
    print("day \(day): stage \(frontier.difficulty.rawValue):\(frontier.label) team [\(teamText)] heroes \(a.heroes.count) \(rarities) index \(a.index.count) dungeons \(dungeons) tower \(a.tower) trials \(trials) colossus \(colossus?.rawValue ?? -1)/\(chest) arena \(a.arena.rating) pieces \(a.pieces.count) gold \(Int(a.wallet[.gold] / 1000))k crystals \(Int(a.wallet[.crystals])) missions \(a.missions.count) battles \(Int(a.tally["battles.campaign"] ?? 0))+\(Int(a.tally["battles.dungeon"] ?? 0))")
    // Held walls, but the trials' (one per faction, held by the heroes owned): a line each, the causes short.
    let held = a.walls.values.filter(\.isHeld)
    for wall in held.filter({ !$0.key.hasPrefix("trial.") }).sorted(by: { $0.key < $1.key }) {
        let causes = wall.causes.map { "\($0)".replacingOccurrences(of: "HeroRules.Cause.", with: "") }.joined(separator: " ")
        print("  wall \(wall.key) \(wall.stage) since day \(Int(wall.since.timeIntervalSince(start) / 86_400) + 1): \(causes)")
    }
    let trialWalls = held.filter { $0.key.hasPrefix("trial.") }
    if !trialWalls.isEmpty { print("  walls in trials: \(trialWalls.count), oldest since day \(Int((trialWalls.map(\.since).min() ?? start).timeIntervalSince(start) / 86_400) + 1)") }
}

var firsts: [Rarity: Int] = [:]
/// For each track: the last day it moved, and its longest stall in days (never "the same thing for days").
var tracks: [String: (value: Int, moved: Int, longest: Int, at: Int)] = [:]
var chapterDays: [Int] = []
@MainActor func measure(_ day: Int, _ a: Account) {
    var values: [String: Int] = ["campaign": a.campaign.count, "tower": a.tower, "trials": a.trials.values.reduce(0, +)]
    for d in Dungeon.allCases where (a.dungeons[d.rawValue] ?? 0) > 0 { values["dungeon.\(d.rawValue)"] = a.dungeons[d.rawValue] ?? 0 }
    let tops: [String: Int] = ["campaign": StageID.all.count, "tower": Tower.floors, "trials": Faction.all.count * Trial.stages]
        .merging(Dungeon.allCases.map { ("dungeon.\($0.rawValue)", Dungeon.stages) }) { a, _ in a }
    for (key, value) in values {
        var t = tracks[key] ?? (value, day, 0, day)
        // A track at its top is done, not stalled.
        if value > t.value || value >= (tops[key] ?? .max) { t.value = value; t.moved = day }
        if day - t.moved > t.longest { t.longest = day - t.moved; t.at = t.moved }
        tracks[key] = t
    }
    let chapter = a.frontier.number
    while chapterDays.count < chapter { chapterDays.append(day) }
}
for day in 1...days {
    // Eight hours of work a day, in steps of ten minutes; tokens come in while working.
    for step in 0..<144 {
        now += 600
        var play = Play(account, now: now)
        if step < 48 { play.burn(tokens: pace / 48, pace: pace) }
        play.tend(Moment.of(now, calendar: calendar))
        // The player looks twice a day and opens shards; the steward does the rest (teams, growth, the hall).
        if step == 47 || step == 100 {
            for kind in ShardKind.allCases { play.summon(kind, times: Int(play.account.wallet[.shard(kind)])) }
            play.fuse()
        }
        account = play.account
    }
    for rarity in [Rarity.epic, .legendary, .mythic] where firsts[rarity] == nil && account.heroes.contains(where: { $0.data.rarity == rarity }) {
        firsts[rarity] = day
        if rarity >= .legendary, ProcessInfo.processInfo.environment["SIM_WHY"] != nil {
            let how = account.journal.last { if case .summoned(let k, _) = $0.kind { Roster.byID[k]?.rarity == rarity } else { false } }
            print("first \(rarity) on day \(day):", how.map { "\($0.kind)" } ?? "not by summon")
        }
    }
    measure(day, account)
    if [1, 2, 3, 5, 7, 10, 14, 21, 30, 45, 60, 75, 90, 105, 120, 135, 150, 165, 180, 270, 365].contains(day) || day == days { report(day, account) }
}
print("longest stalls: " + tracks.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value.longest)d (from day \($0.value.at))" }.joined(separator: ", "))
print("chapter reached on day: " + chapterDays.enumerated().filter { ($0.offset + 1) % 6 == 0 || $0.offset == 0 }.map { "\($0.offset + 1):\($0.element)" }.joined(separator: " "))
print("first epic day \(firsts[.epic] ?? 0), legendary \(firsts[.legendary] ?? 0), mythic \(firsts[.mythic] ?? 0); summons \(Int(account.tally["summons"] ?? 0)) (ancient \(Int(account.tally["summons.ancient"] ?? 0)), sacred \(Int(account.tally["summons.sacred"] ?? 0)))")
print(String(format: "%.1f s", Date().timeIntervalSince(clock)))
