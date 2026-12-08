import Foundation

/// Something only the player can enjoy deciding. The home page lists them all, so that nothing has to be looked for.
enum Decision: Hashable, Sendable, Identifiable {
    /// Heroes who came and were not met yet.
    case greet(Int)
    case summon(Int)
    case blessing
    /// The floor where the path starts.
    case path(floor: Int)
    case relic(String)
    case talent(hero: String)
    /// A free place in the training yard, and someone worth it.
    case training
    /// Enough gold to raise it. A hint: nothing waits for it.
    case building(Building)

    var id: Self { self }

    /// What waits for an answer, as opposed to what could also be done.
    var isWaiting: Bool { if case .building = self { false } else { true } }

    static func open(_ guild: GuildState) -> [Decision] {
        var out: [Decision] = []
        if !guild.calls.unseen.isEmpty { out.append(.greet(guild.calls.unseen.count)) }
        if guild.flameTotal > 0 { out.append(.summon(guild.flameTotal)) }
        out += guild.relicOffers.map { .relic($0.id) }
        // Both belong to the descent, which waits during a hunt or a rift.
        if guild.hunt == nil, guild.rift.run == nil {
            if !guild.delve.boonOffer.isEmpty { out.append(.blessing) }
            if let fork = guild.delve.fork, fork.choice == nil { out.append(.path(floor: fork.floor)) }
        }
        out += guild.marching.filter { !$0.openTiers.isEmpty }.map { .talent(hero: $0.id) }
        if guild.training.count < guild.trainingPlaces, !guild.promising.isEmpty { out.append(.training) }
        // The cheapest one, when it can be paid for.
        if let building = Building.allCases.min(by: { $0.cost(level: guild.level($0)) < $1.cost(level: guild.level($1)) }), guild.gold >= building.cost(level: guild.level(building)) { out.append(.building(building)) }
        return out
    }
}
