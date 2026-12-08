import Foundation

/// How the stretch to the next camp should end, from rehearsals of it.
struct Forecast: Sendable, Equatable {
    /// The chance to reach the next camp, and to beat its boss once there.
    var camp: Double
    var boss: Double
    let floor: Int

    static func run(_ state: GuildState, at date: Date, tries: Int = 24) -> Forecast {
        var arrived = 0, met = 0
        for i in 0..<tries {
            guard !Task.isCancelled else { break }
            var rehearsal = state
            // The same guild and the same boss, other rooms.
            rehearsal.delve.attempt = 1_000_000 + i
            rehearsal.delve.tokens = 0
            var delver = Delver(rehearsal, now: date, isRehearsal: true)
            var reachedBoss = false
            for _ in 0..<(Biome.floors * DelveRules.rooms + 1) where delver.arrivals == 0 && delver.defeats == 0 {
                if delver.roomAhead == .boss { reachedBoss = true }
                delver.prepare()
                _ = delver.feed(max(1, delver.state.delve.cost), limit: 1)
            }
            if reachedBoss { met += 1 }
            if delver.arrivals > 0 { arrived += 1 }
        }
        return Forecast(camp: Double(arrived) / Double(max(1, tries)), boss: met > 0 ? Double(arrived) / Double(met) : 0, floor: state.delve.floor)
    }
}
