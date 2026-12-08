import Foundation

/// How a place on the map is told: "3-2" where room is short, in full elsewhere.
extension Waypoint {
    var full: String { prefix + tr("\(campaign > 1 ? "region" : "Region") \(region), step \(step)", "\(campaign > 1 ? "région" : "Région") \(region), étape \(step)") }

    private var prefix: String { campaign > 1 ? tr("Campaign \(Waypoint.roman(campaign)), ", "Campagne \(Waypoint.roman(campaign)), ") : "" }

    /// "steps 6 to 10", for a stretch that starts here.
    func stretch(_ length: Int) -> String { tr("steps \(step) to \(step + length - 1)", "étapes \(step) à \(step + length - 1)") }
}

extension GuildState {
    var waypoint: Waypoint { Waypoint(floor: delve.floor) }

    /// Where the company is, in a few signs: on the map, or which room of a hunt, which step of the Rift.
    var position: String {
        if let run = rift.run { return "\(run.step + 1)" }
        if let hunt { return "\(min(hunt.room + 1, Hunt.length))/\(Hunt.length)" }
        return waypoint.text
    }

    /// The same, told.
    var whereabouts: String {
        if let run = rift.run { return tr("The Rift, step \(run.step + 1)", "La Faille, palier \(run.step + 1)") }
        if let hunt { return tr("Hunt, room \(min(hunt.room + 1, Hunt.length)) of \(Hunt.length): \(hunt.biome.name.en)", "Chasse, salle \(min(hunt.room + 1, Hunt.length)) sur \(Hunt.length) : \(hunt.biome.name.fr)") }
        return waypoint.full + ", " + biome.name.text
    }
}

extension Campaign {
    /// What beating the boss of a floor brings: the region's bonus, a flame for some of them.
    static func prize(_ floor: Int) -> String {
        let bonus = Campaign.bonus(Waypoint(floor: floor).biome)
        guard let flame = DelveRules.flame(floor: DelveRules.bossFloor(after: floor)) else { return bonus }
        return bonus + tr(", and ", ", et ") + Campaign.one(flame)
    }

    /// The bonus of a region, the whole team's as all of them are: no need to say so each time.
    static func bonus(_ biome: Biome, times: Int = 1) -> String {
        if case .aura(let stat, let value) = biome.trophy { return Perk.stat(stat, value * Double(times)).text() }
        return biome.trophy.scaled(Double(times)).text()
    }

    static func one(_ flame: Flame) -> String {
        switch flame {
        case .plain: tr("a flame", "une flamme")
        case .silver: tr("a silver flame", "une flamme d'argent")
        case .gold: tr("a golden flame", "une flamme d'or")
        }
    }

    /// What else opens behind a region.
    static func opening(_ floor: Int) -> String? {
        switch DelveRules.bossFloor(after: floor) + 1 {
        case Rift.opensAt: tr("Opens the Rift", "Ouvre la Faille")
        case Delver.ageOpensAt: tr("Opens Rebirth", "Ouvre la Renaissance")
        default: nil
        }
    }
}
