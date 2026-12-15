import Foundation

public enum Difficulty: Int, Codable, CaseIterable, Sendable, Comparable {
    case normal, hard, brutal, nightmare, legend, myth

    public static func < (lhs: Difficulty, rhs: Difficulty) -> Bool { lhs.rawValue < rhs.rawValue }

    /// The campaign's acts: one road, each act going on where the last ended (never the same chapters again).
    public var name: Phrase {
        switch self {
        case .normal: Phrase("Act I", "Acte I")
        case .hard: Phrase("Act II", "Acte II")
        case .brutal: Phrase("Act III", "Acte III")
        case .nightmare: Phrase("Act IV", "Acte IV")
        case .legend: Phrase("Act V", "Acte V")
        case .myth: Phrase("Act VI", "Acte VI")
        }
    }
}

/// A stage of the campaign: chapter 1 to 12 of an act (the difficulty), stage 1 to 7. The player reads one road of 72
/// chapters: `number` counts them all.
public struct StageID: Hashable, Codable, Sendable, Comparable {
    public var chapter: Int
    public var stage: Int
    public var difficulty: Difficulty

    public init(_ chapter: Int, _ stage: Int, _ difficulty: Difficulty = .normal) {
        self.chapter = chapter
        self.stage = stage
        self.difficulty = difficulty
    }

    /// Its place in the whole campaign, from 0.
    public var order: Int { (difficulty.rawValue * Campaign.chapters + chapter - 1) * Campaign.stages + stage - 1 }
    public static func < (lhs: StageID, rhs: StageID) -> Bool { lhs.order < rhs.order }

    /// The chapter on the whole road, 1 to 72.
    public var number: Int { difficulty.rawValue * Campaign.chapters + chapter }

    /// "21-5": the chapter on the whole road, the stage.
    public var label: String { "\(number)-\(stage)" }

    /// The first stage of a chapter on the whole road.
    public static func chapter(_ number: Int) -> StageID {
        let n = max(1, min(Campaign.chapters * Difficulty.allCases.count, number))
        return StageID((n - 1) % Campaign.chapters + 1, 1, Difficulty(rawValue: (n - 1) / Campaign.chapters)!)
    }

    public var next: StageID? {
        if stage < Campaign.stages { return StageID(chapter, stage + 1, difficulty) }
        if chapter < Campaign.chapters { return StageID(chapter + 1, 1, difficulty) }
        guard let harder = Difficulty(rawValue: difficulty.rawValue + 1) else { return nil }
        return StageID(1, 1, harder)
    }

    public static let first = StageID(1, 1)
}

/// The campaign: one road of 72 chapters in six acts, about six months long, seven stages each, never the same place twice in a row. Three waves a
/// stage, a boss on the seventh.
public enum Campaign {
    public static let chapters = 12
    public static let stages = 7

    /// Every chapter of the road, by `StageID.number` - 1: its name, its foes' factions, the scene it is painted with.
    public static let places: [(name: Phrase, factions: [String], scene: String)] = [
        // Act I
        (Phrase("The Sunken Road", "La Route engloutie"), ["free", "pack"], "cellars"),
        (Phrase("Ashen Fields", "Les Champs de cendre"), ["primal", "free"], "infernal"),
        (Phrase("The Glass Dunes", "Les Dunes de verre"), ["dunes", "wanderers"], "mines"),
        (Phrase("Mistwood", "Bois-Brume"), ["mistblades", "pack"], "silk"),
        (Phrase("Frostfang Pass", "Le Col des Crocs-de-Givre"), ["frostborn", "stone"], "frozen"),
        (Phrase("The Clockwork City", "La Cité mécanique"), ["clockwork", "conclave"], "forge"),
        (Phrase("Shadowmere", "Le Lac des Ombres"), ["abyss", "wanderers"], "drowned"),
        (Phrase("The Primal Wilds", "Les Terres primordiales"), ["primal", "pack"], "hoard"),
        (Phrase("The Crystal Deep", "Les Profondeurs de cristal"), ["stone", "conclave"], "vaults"),
        (Phrase("Dawnspire", "La Flèche de l'aube"), ["sunguard", "mistblades"], "court"),
        (Phrase("The Abyssal Gate", "La Porte de l'abîme"), ["abyss", "outer"], "abyss"),
        (Phrase("The Edge of the World", "Le Bord du monde"), ["outer", "frostborn", "dunes"], "catacombs"),
        // Act II
        (Phrase("The Tin Marshes", "Les Marais d'étain"), ["pack", "wanderers"], "drowned"),
        (Phrase("The Black Forge", "La Forge noire"), ["clockwork", "primal"], "forge"),
        (Phrase("The King's Catacombs", "Les Catacombes du roi"), ["abyss", "free"], "catacombs"),
        (Phrase("The Silver Web", "La Toile d'argent"), ["mistblades", "dunes"], "silk"),
        (Phrase("The Eclipse Mines", "Les Mines de l'éclipse"), ["stone", "frostborn"], "mines"),
        (Phrase("The Dragon Hoard", "Le Trésor du dragon"), ["sunguard", "primal"], "hoard"),
        (Phrase("The Endless Warrens", "Les Terriers sans fin"), ["pack", "outer"], "warrens"),
        (Phrase("The Twilight Court", "La Cour du crépuscule"), ["conclave", "abyss"], "court"),
        (Phrase("The Salt Cellars", "Les Caves de sel"), ["wanderers", "free"], "cellars"),
        (Phrase("The Frozen Rift", "La Faille gelée"), ["frostborn", "outer"], "frozen"),
        (Phrase("The Sealed Vaults", "Les Voûtes scellées"), ["clockwork", "sunguard"], "vaults"),
        (Phrase("The Blaze", "Le Brasier"), ["primal", "dunes"], "infernal"),
        // Act III
        (Phrase("The Bottomless Abyss", "L'Abîme sans fond"), ["abyss", "outer"], "abyss"),
        (Phrase("The Drowned City", "La Cité noyée"), ["wanderers", "conclave"], "drowned"),
        (Phrase("The Glass Galleries", "Les Galeries de verre"), ["dunes", "stone"], "mines"),
        (Phrase("The Bone Cathedral", "La Cathédrale d'os"), ["abyss", "mistblades"], "catacombs"),
        (Phrase("The Spinners' Loom", "Le Métier des fileuses"), ["mistblades", "pack"], "silk"),
        (Phrase("The World's Anvil", "L'Enclume du monde"), ["clockwork", "stone"], "forge"),
        (Phrase("The Frost Palace", "Le Palais de givre"), ["frostborn", "sunguard"], "frozen"),
        (Phrase("The Empty Throne", "Le Trône vide"), ["conclave", "free"], "court"),
        (Phrase("The Dragon's Chamber", "La Chambre du dragon"), ["primal", "sunguard"], "hoard"),
        (Phrase("The Maze of Vaults", "Le Dédale des voûtes"), ["clockwork", "outer"], "vaults"),
        (Phrase("The Red Warrens", "Les Terriers rouges"), ["pack", "primal"], "warrens"),
        (Phrase("The Fire Maw", "La Gueule de feu"), ["dunes", "abyss"], "infernal"),
        // Act IV
        (Phrase("The Threshold of the Void", "Le Seuil du vide"), ["outer", "abyss"], "abyss"),
        (Phrase("The Cellars of Time", "Les Caves du temps"), ["conclave", "wanderers"], "cellars"),
        (Phrase("The Sea of Ashes", "La Mer de cendres"), ["primal", "dunes"], "infernal"),
        (Phrase("The Ice Fortress", "La Forteresse de glace"), ["frostborn", "stone"], "frozen"),
        (Phrase("The Clockwork Heart", "Le Cœur mécanique"), ["clockwork", "sunguard"], "forge"),
        (Phrase("The Forgotten Mines", "Les Mines oubliées"), ["stone", "outer"], "mines"),
        (Phrase("The Necropolis", "La Nécropole"), ["abyss", "free"], "catacombs"),
        (Phrase("The Spider's Veil", "Le Voile de l'araignée"), ["mistblades", "wanderers"], "silk"),
        (Phrase("The Cursed Hoard", "Le Trésor maudit"), ["sunguard", "pack"], "hoard"),
        (Phrase("The Court of Dead Kings", "La Cour des rois morts"), ["conclave", "abyss"], "court"),
        (Phrase("The Drowned Depths", "Les Abysses noyés"), ["wanderers", "outer"], "drowned"),
        (Phrase("The End of Time", "La Fin des temps"), ["outer", "abyss", "sunguard"], "vaults"),
        // Act V
        (Phrase("The Starless Shore", "La Rive sans étoiles"), ["outer", "wanderers"], "drowned"),
        (Phrase("The Iron Choir", "Le Chœur de fer"), ["clockwork", "conclave"], "forge"),
        (Phrase("The Hollow Crown", "La Couronne creuse"), ["conclave", "abyss"], "court"),
        (Phrase("The Wyrmfall", "La Chute du wyrm"), ["primal", "frostborn"], "frozen"),
        (Phrase("The Thousand Doors", "Les Mille Portes"), ["wanderers", "mistblades"], "vaults"),
        (Phrase("The Golden Ruin", "La Ruine dorée"), ["sunguard", "dunes"], "hoard"),
        (Phrase("The Burrows of Night", "Les Terriers de la nuit"), ["pack", "abyss"], "warrens"),
        (Phrase("The Ember Throne", "Le Trône de braise"), ["primal", "sunguard"], "infernal"),
        (Phrase("The Weeping Mines", "Les Mines qui pleurent"), ["stone", "frostborn"], "mines"),
        (Phrase("The Pale Catacombs", "Les Catacombes pâles"), ["abyss", "outer"], "catacombs"),
        (Phrase("The Silent Loom", "Le Métier silencieux"), ["mistblades", "conclave"], "silk"),
        (Phrase("The Last Cellar", "La Dernière Cave"), ["free", "wanderers"], "cellars"),
        // Act VI
        (Phrase("The Gate of Stars", "La Porte des étoiles"), ["outer", "sunguard"], "abyss"),
        (Phrase("The Clockwork Sea", "La Mer mécanique"), ["clockwork", "wanderers"], "drowned"),
        (Phrase("The Ancestors' Vault", "La Voûte des ancêtres"), ["stone", "conclave"], "vaults"),
        (Phrase("The Burning Sky", "Le Ciel en feu"), ["dunes", "primal"], "infernal"),
        (Phrase("The Winter King", "Le Roi d'hiver"), ["frostborn", "free"], "frozen"),
        (Phrase("The Web of Fates", "La Toile des destins"), ["mistblades", "abyss"], "silk"),
        (Phrase("The Forge of Gods", "La Forge des dieux"), ["clockwork", "sunguard"], "forge"),
        (Phrase("The Deep Warrens", "Les Terriers profonds"), ["pack", "outer"], "warrens"),
        (Phrase("The Throne of Ash", "Le Trône de cendre"), ["conclave", "primal"], "court"),
        (Phrase("The Sunken Gold", "L'Or englouti"), ["dunes", "wanderers"], "hoard"),
        (Phrase("The Mines at World's End", "Les Mines du bout du monde"), ["stone", "outer"], "mines"),
        (Phrase("The Last Darkness", "Les Ultimes Ténèbres"), ["abyss", "outer", "sunguard"], "catacombs"),
    ]

    /// A chapter's name, its foes and its scene.
    public static func place(_ id: StageID) -> (name: Phrase, factions: [String], scene: String) { places[id.number - 1] }

    /// The team's strength, as a tier of foes, every third chapter of the road: measured by `HeroSim` at 300 M tokens a day on
    /// the day each chapter should be reached (chapter 12 in a week, 24 in a month, then one every three days or so to 72 in
    /// six months). The strength rises fast while heroes level and rank, slowly once they are six stars.
    public static let road: [Double] = [1, 19, 32.5, 38, 43.5, 57, 64, 69.5, 75, 83, 93, 101, 106.5, 112, 116, 120, 122.5, 125,
                                        128, 131, 134, 136.5, 139, 142, 145]

    /// How strong its foes are: one rising road, read between its marks (a new act is never easier than the last's end).
    public static func tier(_ id: StageID) -> Double {
        let position = Double(id.order) / Double(stages) / 3, k = min(road.count - 2, Int(position))
        return road[k] + (road[k + 1] - road[k]) * (position - Double(k))
    }

    public static func energy(_ id: StageID) -> Int { [4, 6, 8, 10, 12, 14][id.difficulty.rawValue] + (id.chapter >= 7 ? 2 : 0) }

    public static func waves(_ id: StageID) -> [[Fighter]] {
        let tier = tier(id), factions = place(id).factions, seed = Dice.hash("stage:\(id.order)")
        return (0..<3).map { wave in
            let last = wave == 2 && id.stage == stages
            let size = id.chapter == 1 && id.stage < 3 ? 2 : last ? 3 : wave == 2 ? 4 : 3
            let foes = Foes.pick(size, factions: factions, tier: tier, seed: seed &+ UInt64(wave))
            return foes.enumerated().map { k, data in
                // The seventh stage ends on a chapter's boss: the first foe of the last wave, larger.
                var foe = Foes.make(data, tier: tier + (wave == 2 ? 1 : 0), boss: last && k == 0, health: 0.6)
                if last && k == 0, let power = mechanic(id) { foe.powers.append(power) }
                return foe
            }
        }
    }

    /// One chapter's boss in three has a named mechanic, so the first walls that ask for a hero, not for time, come in the
    /// first week: it mends (Heal Reduction answers) or wears a guard (many blows answer), harder with each difficulty.
    public static func mechanic(_ id: StageID) -> Power? {
        guard id.stage == stages, id.number % 3 == 0 else { return nil }
        let d = id.difficulty.rawValue
        // A guard of eight blows at most: it comes back at each of the boss's turns, and fifteen held a team of six stars for weeks.
        return id.number % 6 == 3 ? .renewal(0.06 + Double(d) * 0.02) : .ward(hits: min(8, 3 + id.chapter / 6 + d))
    }

    /// What a won stage gives.
    public static func reward(_ id: StageID, dice: inout Dice, nextID: () -> String) -> Loot {
        let tier = tier(id)
        var loot = Loot()
        loot.xp = (24 * pow(1.112, tier)).rounded()
        loot.add(.gold, (40 * pow(1.05, tier)).rounded())
        if dice.chance(0.28) {
            let stars = max(1, min(6, Int(tier / 14) + dice.between(0, 1)))
            let rarity: Rarity = dice.weighted([(.common, 30), (.uncommon, 30), (.rare, 22), (.epic, 12 + tier / 6), (.legendary, tier / 20)])
            loot.pieces.append(Piece.make(id: nextID(), slot: dice.pick(Array(Slot.allCases.prefix(6))), set: dice.pick(GearSet.allCases), faction: nil, rarity: rarity, stars: stars, dice: &dice))
        }
        // A spirit of the stage's stars or one less: a hero a rank behind the team is never left without (four-star heroes
        // waited eleven days once the stages gave only five-star spirits).
        if dice.chance(0.06 + 0.04 * Double(id.difficulty.rawValue)) {
            let top = max(1, min(5, Int(tier / 10) + 1))
            loot.add(.spirit(stars: dice.between(max(1, top - 1), top)), 1)
        }
        if dice.chance(0.012) { loot.add(.shard(.common), 1) }
        if id.stage == stages, dice.chance(0.05) { loot.add(.shard(.ancient), 1) }
        return loot
    }

    /// The first time a stage is won: crystals, and at the end of a chapter more.
    public static func firstReward(_ id: StageID) -> Loot {
        var loot = Loot()
        loot.add(.crystals, id.stage == stages ? 20 : 2)
        if id.stage == stages { loot.add(.shard(.common), 2) }
        if id.stage == stages && id.chapter % 4 == 0 { loot.add(.shard(.ancient), 1) }
        return loot
    }
}
