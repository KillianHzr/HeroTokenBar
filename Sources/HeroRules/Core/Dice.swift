import Foundation

/// The game's only source of chance: a seeded sequence (SplitMix64), so that the same tokens always walk the same
/// dungeon and any battle can be played again.
public struct Dice: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(_ seed: UInt64) { state = seed }

    /// Independent dice for one thing of a run: its seed, then what the thing is (floor, room, purpose).
    public init(_ seed: UInt64, _ parts: UInt64...) {
        var mixed = seed
        for part in parts { mixed = Dice.mix(mixed ^ Dice.mix(part &+ 0x9E37_79B9_7F4A_7C15)) }
        state = mixed
    }

    public static func mix(_ value: UInt64) -> UInt64 {
        var z = value
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// The same number for the same text, on every launch (`Hasher` is salted).
    public static func hash(_ text: String) -> UInt64 {
        var hash: UInt64 = 1_469_598_103_934_665_603
        for byte in text.utf8 { hash = (hash ^ UInt64(byte)) &* 1_099_511_628_211 }
        return mix(hash)
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        return Dice.mix(state)
    }

    /// 0 ..< 1.
    public mutating func unit() -> Double { Double(next() >> 11) * 0x1p-53 }

    /// 0 ..< bound.
    public mutating func roll(_ bound: Int) -> Int { bound > 1 ? Int(next() % UInt64(bound)) : 0 }

    public mutating func range(_ low: Double, _ high: Double) -> Double { low + (high - low) * unit() }

    public mutating func between(_ low: Int, _ high: Int) -> Int { high <= low ? low : low + roll(high - low + 1) }

    /// True with this probability, 0 to 1.
    public mutating func chance(_ probability: Double) -> Bool { unit() < probability }

    public mutating func pick<T>(_ items: [T]) -> T { items[roll(items.count)] }

    /// One item by its weight. The weights must not all be zero.
    public mutating func weighted<T>(_ items: [(T, Double)]) -> T {
        let total = items.reduce(0) { $0 + max(0, $1.1) }
        var left = unit() * total
        for (item, weight) in items where weight > 0 {
            left -= weight
            if left < 0 { return item }
        }
        return items[items.count - 1].0
    }

    /// `count` different items, fewer when there are not enough.
    public mutating func sample<T>(_ items: [T], _ count: Int) -> [T] {
        var pool = items, out: [T] = []
        while out.count < count, !pool.isEmpty { out.append(pool.remove(at: roll(pool.count))) }
        return out
    }
}
