import Foundation

/// Where a hero comes from. Two of the same origin in the company resonate; four resonate louder.
enum Origin: String, Codable, CaseIterable, Sendable {
    case crown, road, sands, moonless, winter, wilds, free

    var name: Phrase {
        switch self {
        case .crown: Phrase("The Sun Crown", "La Couronne solaire")
        case .road: Phrase("The Scarlet Road", "La Route écarlate")
        case .sands: Phrase("The Clock Sands", "Les Sables-Horloge")
        case .moonless: Phrase("The Moonless Court", "La Cour sans lune")
        case .winter: Phrase("The Long Winter", "Le Long Hiver")
        case .wilds: Phrase("The Deep Wilds", "Les Terres sauvages")
        case .free: Phrase("The Free Blades", "Les Lames libres")
        }
    }

    /// What every hero of this origin is born with.
    var gift: Perk {
        switch self {
        case .crown: .stat(.toughness, 3)
        case .road: .stat(.crit, 4)
        case .sands: .stat(.haste, 4)
        case .moonless: .stat(.leech, 2.5)
        case .winter: .stat(.ward, 14)
        case .wilds: .stat(.regen, 1)
        case .free: .stat(.luck, 6)
        }
    }

    /// What `count` of them in the same company give to everyone.
    func resonance(_ count: Int) -> [Perk] {
        guard count >= 2 else { return [] }
        let n = count >= 4 ? 2.2 : count == 3 ? 1.5 : 1
        switch self {
        case .crown: return [.aura(.toughness, 3 * n)]
        case .road: return [.aura(.crit, 3 * n), .aura(.critDamage, 8 * n)]
        case .sands: return [.aura(.haste, 3.5 * n)]
        case .moonless: return [.aura(.leech, 2 * n)]
        case .winter: return [.aura(.armor, 10 * n), .aura(.ward, 10 * n)]
        case .wilds: return [.aura(.regen, 0.7 * n), .aura(.health, 3 * n)]
        case .free: return [.aura(.damage, 4 * n)]
        }
    }

    /// The resonances of a company, in a fixed order.
    static func resonances(_ heroes: [Hero]) -> [(origin: Origin, count: Int)] {
        allCases.compactMap { origin in
            let count = heroes.filter { $0.figure.origin == origin }.count
            return count >= 2 ? (origin, count) : nil
        }
    }
}
