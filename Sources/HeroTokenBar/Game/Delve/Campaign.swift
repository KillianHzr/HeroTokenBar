import Foundation

/// Where a floor is on the map: the campaign, its region, the step in it. All from 1.
struct Waypoint: Sendable, Equatable {
    let campaign: Int
    let region: Int
    let step: Int

    init(floor: Int) {
        let layer = max(0, floor - 1) / Biome.floors
        campaign = layer / Biome.allCases.count + 1
        region = layer % Biome.allCases.count + 1
        step = max(0, floor - 1) % Biome.floors + 1
    }

    var biome: Biome { Biome.allCases[region - 1] }

    /// "3-2", and past the first campaign "II 3-2".
    var text: String { (campaign > 1 ? Waypoint.roman(campaign) + " " : "") + "\(region)-\(step)" }

    static func roman(_ number: Int) -> String {
        var left = number, out = ""
        for (value, letters) in [(1000, "M"), (900, "CM"), (500, "D"), (400, "CD"), (100, "C"), (90, "XC"), (50, "L"), (40, "XL"), (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")] {
            while left >= value { out += letters; left -= value }
        }
        return out
    }
}

/// The long walk through every layer, then again, harder.
enum Campaign {
    /// The steps before the bivouac: the guardian holds the fifth.
    static let bivouac = 5

    static let floors = Biome.allCases.count * Biome.floors

    /// The regions conquered in all, over every campaign.
    static func conquests(bestEver: Int) -> Int { max(0, bestEver - 1) / Biome.floors }

    /// How many times a region was conquered.
    static func conquests(of biome: Biome, bestEver: Int) -> Int {
        let all = conquests(bestEver: bestEver), place = Biome.allCases.firstIndex(of: biome)!
        return all / Biome.allCases.count + (all % Biome.allCases.count > place ? 1 : 0)
    }

    /// What the conquered regions give, for good.
    static func trophies(bestEver: Int) -> [Perk] {
        Biome.allCases.compactMap { biome in
            let times = conquests(of: biome, bestEver: bestEver)
            return times > 0 ? biome.trophy.scaled(Double(times)) : nil
        }
    }

    /// Beaten in a region, the company wants its revenge: stronger each time, until the boss falls.
    static func revenge(setbacks: Int) -> [Perk] {
        setbacks > 0 ? [.aura(.damage, revengeDamage * Double(setbacks)), .aura(.toughness, min(40, revengeToughness * Double(setbacks)))] : []
    }

    static let revengeDamage = 12.0, revengeToughness = 6.0
}

extension Biome {
    /// What conquering it gives to the whole company, for good; once more each time it is conquered again.
    var trophy: Perk {
        switch self {
        case .cellars: .aura(.health, 4)
        case .warrens: .aura(.healing, 5)
        case .mines: .stat(.gold, 8)
        case .drowned: .aura(.ward, 6)
        case .catacombs: .flaskPower(10)
        case .silk: .aura(.crit, 2)
        case .forge: .aura(.power, 4)
        case .frozen: .aura(.armor, 6)
        case .vaults: .stat(.insight, 6)
        case .court: .aura(.haste, 3)
        case .hoard: .stat(.luck, 10)
        case .infernal: .aura(.critDamage, 8)
        case .abyss: .aura(.power, 6)
        }
    }
}
