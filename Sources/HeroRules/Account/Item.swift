import Foundation

/// The kinds of shards, from the commonest to the rarest.
public enum ShardKind: String, Codable, CaseIterable, Sendable {
    case common, ancient, void, sacred, primal

    public var name: Phrase {
        switch self {
        case .common: Phrase("Quartz Shard", "Éclat de quartz")
        case .ancient: Phrase("Ancient Shard", "Éclat ancien")
        case .void: Phrase("Void Shard", "Éclat du néant")
        case .sacred: Phrase("Sacred Shard", "Éclat sacré")
        case .primal: Phrase("Primal Shard", "Éclat primordial")
        }
    }
}

/// What opens a mode that does not run on energy.
public enum KeyKind: String, Codable, CaseIterable, Sendable {
    case colossus, tower, trial, arena

    public var name: Phrase {
        switch self {
        case .colossus: Phrase("Colossus key", "Clé du Colosse")
        case .tower: Phrase("Spire key", "Clé de la Flèche")
        case .trial: Phrase("Trial key", "Clé d'épreuve")
        case .arena: Phrase("Arena ticket", "Ticket d'Arène")
        }
    }

    /// One comes back every this many seconds.
    public var every: TimeInterval {
        switch self {
        case .colossus: 8 * 3600
        case .tower, .trial: 6 * 3600
        case .arena: 3600
        }
    }

    /// How many may be kept at once.
    public var cap: Int {
        switch self {
        case .colossus: 3
        case .tower: 5
        case .trial: 6
        case .arena: 10
        }
    }
}

/// Everything a player can hold that is not a hero nor a piece of gear.
public enum Item: Hashable, Sendable {
    case gold, crystals, medals
    case shard(ShardKind)
    /// Raises a skill of a hero of this rarity.
    case book(Rarity)
    case scroll(Mastery.Scroll)
    /// Ascends heroes of this affinity; size 1 to 3.
    case potion(Affinity, size: Int)
    /// Counts as a hero of these stars when ranking up.
    case spirit(stars: Int)
    case key(KeyKind)
    /// A piece of a boss of the pack: enough of them, and the boss joins (`Play.fragmentsNeeded`).
    case fragment(String)

    public var id: String {
        switch self {
        case .gold: "gold"
        case .crystals: "crystals"
        case .medals: "medals"
        case .shard(let k): "shard.\(k.rawValue)"
        case .book(let r): "book.\(r.rawValue)"
        case .scroll(let s): "scroll.\(s.rawValue)"
        case .potion(let a, let size): "potion.\(a.rawValue).\(size)"
        case .spirit(let stars): "spirit.\(stars)"
        case .key(let k): "key.\(k.rawValue)"
        case .fragment(let kind): "fragment.\(kind)"
        }
    }

    public init?(id: String) {
        let parts = id.split(separator: ".").map(String.init)
        switch parts.first {
        case "gold": self = .gold
        case "crystals": self = .crystals
        case "medals": self = .medals
        case "shard": guard let k = parts.dropFirst().first.flatMap(ShardKind.init) else { return nil }; self = .shard(k)
        case "book": guard let r = parts.dropFirst().first.flatMap(Int.init).flatMap(Rarity.init) else { return nil }; self = .book(r)
        case "scroll": guard let s = parts.dropFirst().first.flatMap(Mastery.Scroll.init) else { return nil }; self = .scroll(s)
        case "potion":
            guard parts.count == 3, let a = Affinity(rawValue: parts[1]), let size = Int(parts[2]) else { return nil }
            self = .potion(a, size: size)
        case "spirit": guard let s = parts.dropFirst().first.flatMap(Int.init) else { return nil }; self = .spirit(stars: s)
        case "key": guard let k = parts.dropFirst().first.flatMap(KeyKind.init) else { return nil }; self = .key(k)
        case "fragment": guard parts.count >= 2 else { return nil }; self = .fragment(parts.dropFirst().joined(separator: "."))
        default: return nil
        }
    }

    public var name: Phrase {
        switch self {
        case .gold: Phrase("Gold", "Or")
        case .crystals: Phrase("Crystals", "Cristaux")
        case .medals: Phrase("Medals", "Médailles")
        case .shard(let k): k.name
        case .book(let r): Phrase("\(r.name.en) skill book", "Grimoire \(r.name.fr.lowercased())")
        case .scroll(let s):
            switch s {
            case .plain: Phrase("Plain scroll", "Parchemin simple")
            case .advanced: Phrase("Advanced scroll", "Parchemin avancé")
            case .divine: Phrase("Divine scroll", "Parchemin divin")
            }
        case .potion(let a, let size): Phrase("\(["Lesser", "Greater", "Superior"][max(0, min(2, size - 1))]) \(a.name.en) potion", "Potion \(["mineure", "majeure", "suprême"][max(0, min(2, size - 1))]) \(a == .void ? "du" : a == .ember ? "de" : "de la") \(a.name.fr.lowercased())")
        case .spirit(let stars): Phrase("\(stars)-star spirit", "Esprit \(stars) étoiles")
        case .key(let k): k.name
        case .fragment(let kind): Phrase("Fragment of \((Roster.byID[kind]?.name ?? Phrase(kind)).en)", "Fragment de \((Roster.byID[kind]?.name ?? Phrase(kind)).fr)")
        }
    }
}

/// What a player holds, by item.
public struct Wallet: Sendable, Hashable, Codable {
    public var amounts: [String: Double] = [:]

    public init() {}

    public subscript(item: Item) -> Double {
        get { amounts[item.id] ?? 0 }
        set { amounts[item.id] = newValue > 0 ? newValue : nil }
    }

    public func has(_ item: Item, _ amount: Double) -> Bool { self[item] >= amount - 1e-9 }

    public mutating func add(_ item: Item, _ amount: Double) {
        guard amount != 0 else { return }
        self[item] = self[item] + amount
    }

    /// Takes it if there is enough; says whether it did.
    @discardableResult
    public mutating func pay(_ item: Item, _ amount: Double) -> Bool {
        guard has(item, amount) else { return false }
        self[item] = self[item] - amount
        return true
    }
}

/// What a battle, a chest or a quest gives.
public struct Loot: Sendable, Hashable, Codable {
    public var items: [String: Double] = [:]
    public var pieces: [Piece] = []
    /// Heroes given, by roster id.
    public var heroes: [String] = []
    /// Experience for each hero of the team.
    public var xp: Double = 0

    public init() {}

    public mutating func add(_ item: Item, _ amount: Double) {
        guard amount > 0 else { return }
        items[item.id, default: 0] += amount
    }

    public static func + (lhs: Loot, rhs: Loot) -> Loot {
        var out = lhs
        for (id, amount) in rhs.items { out.items[id, default: 0] += amount }
        out.pieces += rhs.pieces
        out.heroes += rhs.heroes
        out.xp += rhs.xp
        return out
    }

    public var isEmpty: Bool { items.isEmpty && pieces.isEmpty && heroes.isEmpty && xp == 0 }
}
