import Foundation

/// A hunting trip: a layer already seen, its creatures only, as strong as where the company stands, and one of its
/// bosses at the end. The descent waits meanwhile.
struct HuntRun: Codable, Sendable, Equatable {
    var biome: Biome
    var depth: Int
    var room = 0
    var tokens = 0
    var cost = 0
    var flasks = Hall.flasks
    var vitality: [String: Double] = [:]
}

enum Hunt {
    static let length = 15

    static func room(_ index: Int) -> RoomKind { index == length - 1 ? .boss : index % 5 == 4 ? .elite : .fight }

    /// What is unlike its kind, and the kinds nobody meets, show themselves more to those who look for them.
    static let variantFactor = 2.0
    static let rareFactor = 3.0
}

extension Delver {
    mutating func startHunt(_ biome: Biome) {
        guard state.hunt == nil, state.rift.run == nil, Bestiary.progress(.met, of: biome, in: state.tally) > 0 else { return }
        var run = HuntRun(biome: biome, depth: max(1, state.delve.camp))
        for hero in state.marching { run.vitality[hero.id] = hero.vitality }
        for id in state.company { if let k = state.index(id) { state.heroes[k].vitality = 1 } }
        run.flasks = Company(state, at: now).flasks
        state.hunt = run
        state.tally["hunts"] += 1
        price()
    }

    mutating func crossHuntRoom() {
        guard let hunt = state.hunt else { return }
        let kind = Hunt.room(hunt.room)
        let report = resolve(kind)
        finish(report)
        state.hunt?.room += 1
        state.hunt?.cost = 0
        if !report.won || hunt.room + 1 >= Hunt.length { endHunt(finished: report.won) } else { price() }
    }

    /// Home from the hunt, everyone as they were when they left the stairs.
    mutating func endHunt(finished: Bool) {
        guard let hunt = state.hunt else { return }
        state.hunt = nil
        for (id, vitality) in hunt.vitality { if let k = state.index(id) { state.heroes[k].vitality = vitality } }
        state.delve.haul = Haul()
        state.log(.huntEnd(hunt.biome.rawValue, finished: finished), at: now)
        notices.append(.huntEnd(hunt.biome, finished: finished))
        price()
    }

    /// Where the company is: on its stairs, or hunting elsewhere.
    var place: (biome: Biome, floor: Int) { state.hunt.map { ($0.biome, $0.depth) } ?? (state.biome, state.delve.floor) }

    /// The flasks at hand, the hunt's being counted apart.
    var flasks: Int {
        get { state.hunt?.flasks ?? state.delve.flasks }
        set { if state.hunt != nil { state.hunt!.flasks = newValue } else { state.delve.flasks = newValue } }
    }

    /// A hunt ends on the boss the guild knows least.
    func quarry(_ biome: Biome) -> Monster {
        biome.data.bosses.min { (state.tally.kills[$0.id] ?? 0, $0.id) < (state.tally.kills[$1.id] ?? 0, $1.id) }!
    }
}
