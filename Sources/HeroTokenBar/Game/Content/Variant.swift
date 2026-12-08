import Foundation

/// A creature unlike its kind. Any of them can be, bosses included; each sort is rarer than the one before.
enum Variant: String, Codable, CaseIterable, Sendable, Comparable {
    case strange, gilded, prismatic

    static func < (a: Variant, b: Variant) -> Bool { allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)! }

    var name: Phrase {
        switch self {
        case .strange: Phrase("Strange", "Étrange")
        case .gilded: Phrase("Gilded", "Doré")
        case .prismatic: Phrase("Prismatic", "Prismatique")
        }
    }

    var line: Phrase {
        switch self {
        case .strange: Phrase("Of another color than its kind.", "D'une autre couleur que les siens.")
        case .gilded: Phrase("Gold from horn to tail.", "En or, des cornes à la queue.")
        case .prismatic: Phrase("Every color, none of them still.", "Toutes les couleurs, aucune ne tient en place.")
        }
    }

    /// One creature in this many.
    var oneIn: Double { [.strange: 220, .gilded: 1400, .prismatic: 9000][self]! }

    var health: Double { [.strange: 1.5, .gilded: 2, .prismatic: 2.6][self]! }

    /// Crests for slaying one, the first time and after.
    var crests: (first: Int, again: Int) {
        switch self {
        case .strange: (4, 1)
        case .gilded: (25, 8)
        case .prismatic: (150, 50)
        }
    }

    /// The least a slain one leaves behind.
    var find: Rarity { [.strange: .rare, .gilded: .epic, .prismatic: .legendary][self]! }

    /// Where the tally keeps those of one kind.
    func key(_ monster: String) -> String { "\(monster).\(rawValue)" }

    static func draw(luck: Double, factor: Double, _ dice: inout Dice) -> Variant? {
        let roll = dice.unit(), odds = max(0.5, 1 + luck / 200) * factor
        var reached = 0.0
        // The rarest first, so that luck never turns one into a lesser one.
        for variant in allCases.reversed() {
            reached += odds / variant.oneIn
            if roll < reached { return variant }
        }
        return nil
    }
}

extension Tally {
    func slain(_ variant: Variant, _ monster: String) -> Int {
        variant == .strange ? strange[monster] ?? 0 : variants[variant.key(monster)] ?? 0
    }
}
