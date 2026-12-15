import Foundation

/// A shard opened: who answers. Each kind has its odds, and a dry spell makes the rarer ones likelier (pity).
public enum Summoning {
    /// Rarity odds in percent.
    public static func odds(_ kind: ShardKind) -> [(Rarity, Double)] {
        switch kind {
        case .common: [(.common, 51.5), (.uncommon, 40), (.rare, 8), (.epic, 0.5)]
        case .ancient, .void: [(.rare, 91.5), (.epic, 8), (.legendary, 0.5)]
        case .sacred: [(.epic, 94), (.legendary, 6)]
        case .primal: [(.legendary, 97), (.mythic, 3)]
        }
    }

    /// After this many summons without one, each more adds this much to its odds, until it comes.
    public struct Pity: Sendable {
        public let rarity: Rarity
        public let after: Int
        public let step: Double
    }

    public static func pity(_ kind: ShardKind) -> [Pity] {
        switch kind {
        case .common: []
        case .ancient, .void: [Pity(rarity: .epic, after: 20, step: 2), Pity(rarity: .legendary, after: 200, step: 5)]
        case .sacred: [Pity(rarity: .legendary, after: 12, step: 2)]
        case .primal: [Pity(rarity: .mythic, after: 60, step: 4)]
        }
    }

    public static func counter(_ kind: ShardKind, _ rarity: Rarity) -> String { "\(kind == .void ? "ancient" : kind.rawValue).\(rarity.rawValue)" }

    /// Who may answer a shard of this kind.
    public static func pool(_ kind: ShardKind, _ rarity: Rarity) -> [HeroData] {
        Roster.all.filter { !$0.isGiven && $0.rarity == rarity && (kind != .void || $0.affinity == .void) }
    }

    /// Opens one shard. `counters` keeps the summons since the last hero of each rarity, by kind.
    public static func call(_ kind: ShardKind, counters: inout [String: Int], dice: inout Dice, doubled: Rarity? = nil) -> HeroData {
        var table = odds(kind)
        // An event may double a rarity's odds.
        if let doubled, let k = table.firstIndex(where: { $0.0 == doubled }) { table[k].1 *= 2 }
        for rule in pity(kind) {
            let dry = counters[counter(kind, rule.rarity)] ?? 0
            if dry >= rule.after, let k = table.firstIndex(where: { $0.0 == rule.rarity }) { table[k].1 += Double(dry - rule.after + 1) * rule.step }
        }
        // What the pity added comes off the commonest.
        let total = table.reduce(0) { $0 + $1.1 }
        if total > 100, let k = table.indices.first { table[k].1 = max(0, table[k].1 - (total - 100)) }
        var rarity = dice.weighted(table)
        if pool(kind, rarity).isEmpty { rarity = table.map(\.0).last { !pool(kind, $0).isEmpty } ?? .rare }
        for rule in pity(kind) {
            let key = counter(kind, rule.rarity)
            counters[key] = rarity >= rule.rarity ? 0 : (counters[key] ?? 0) + 1
        }
        return dice.pick(pool(kind, rarity))
    }
}

/// Four heroes of an event fused into one legendary that cannot be summoned otherwise.
public struct Fusion: Sendable, Hashable, Codable {
    public var result: String
    public var parts: [String]

    /// The fusion of a month: a legendary of a faction, and four epics of it to gather.
    public static func of(month: Int) -> Fusion {
        var dice = Dice(Dice.hash("fusion:\(month)"))
        let faction = dice.pick(Faction.all.filter { $0.id != "outer" })
        let legendaries = Roster.of(faction: faction.id).filter { $0.rarity == .legendary }
        let epics = Roster.of(faction: faction.id).filter { $0.rarity == .epic }
        let result = legendaries.isEmpty ? Roster.of(.legendary)[0].id : dice.pick(legendaries).id
        var parts = dice.sample(epics, min(4, epics.count)).map(\.id)
        // A faction with fewer than four epics (the stone has one) completes its fusion with epics of other factions.
        if parts.count < 4 {
            let others = Roster.of(.epic).filter { !parts.contains($0.id) }
            parts += dice.sample(others, 4 - parts.count).map(\.id)
        }
        return Fusion(result: result, parts: parts)
    }
}
