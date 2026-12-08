import Foundation

/// What a room holds.
enum RoomKind: String, Codable, CaseIterable, Sendable {
    case fight, elite, rivals, treasure, trap, spring, shrine, encounter, guardian, boss

    var isBattle: Bool { self == .fight || self == .elite || self == .rivals || self == .guardian || self == .boss }

    var name: Phrase {
        switch self {
        case .fight: Phrase("Monsters", "Monstres")
        case .elite: Phrase("Elite", "Élite")
        case .rivals: Phrase("Rival guild", "Guilde rivale")
        case .treasure: Phrase("Treasure", "Trésor")
        case .trap: Phrase("Trap", "Piège")
        case .spring: Phrase("Spring", "Source")
        case .shrine: Phrase("Shrine", "Autel")
        case .encounter: Phrase("Encounter", "Rencontre")
        case .guardian: Phrase("Guardian", "Gardien")
        case .boss: Phrase("Boss", "Boss")
        }
    }

    /// Several of them, inside a sentence.
    var many: Phrase {
        switch self {
        case .fight: Phrase("ordinary fights", "combats ordinaires")
        case .elite: Phrase("elites", "élites")
        case .rivals: Phrase("rival guilds", "guildes rivales")
        case .treasure: Phrase("treasures", "trésors")
        case .trap: Phrase("traps", "pièges")
        case .spring: Phrase("springs", "sources")
        case .shrine: Phrase("shrines", "autels")
        case .encounter: Phrase("encounters", "rencontres")
        case .guardian: Phrase("guardians", "gardiens")
        case .boss: Phrase("bosses", "boss")
        }
    }

    /// What it does to the company, for someone who never saw one.
    var effect: Phrase {
        switch self {
        case .fight: Phrase("experience and a little gold", "de l'expérience et un peu d'or")
        case .elite: Phrase("harder fights, better loot", "combats plus durs, meilleur butin")
        case .rivals: Phrase("four heroes to beat, gold and crests", "quatre héros à battre, de l'or et des écussons")
        case .treasure: Phrase("items and gold, no fight", "des objets et de l'or, sans combat")
        case .trap: Phrase("they hurt the team", "ils blessent l'équipe")
        case .spring: Phrase("they heal the team", "elles soignent l'équipe")
        case .shrine: Phrase("they give a blessing", "ils donnent une bénédiction")
        case .encounter: Phrase("surprises, good or bad", "des surprises, bonnes ou mauvaises")
        case .guardian: Phrase("a strong foe halfway to the boss", "un ennemi fort, à mi-chemin du boss")
        case .boss: Phrase("holds the way to the next camp", "garde le passage vers le prochain camp")
        }
    }

    /// How often a plain corridor leads there.
    static let weights: [(RoomKind, Double)] = [
        (.fight, 56), (.elite, 7), (.rivals, 2), (.treasure, 11), (.trap, 8), (.spring, 7), (.shrine, 3), (.encounter, 8),
    ]
}

/// The way taken for five floors: what it gives, what it costs.
struct Route: Sendable, Equatable, Identifiable {
    let id: String
    let name: Phrase
    let line: Phrase
    let perks: [Perk]
    /// How much more or less often each kind of room comes.
    let rooms: [RoomKind: Double]
    /// How dangerous it is, 0 to 3: what the default way looks at.
    let risk: Int
    /// How good it is for the purse, 0 to 3.
    let reward: Int
    /// Floors skipped at its start.
    var shortcut = 0

    var icon: String { "route/\(id)" }

    /// All it changes, in plain words, what is good first.
    var facts: [(isGood: Bool, text: String)] {
        var out: [(isGood: Bool, text: String)] = shortcut > 0 ? [(true, tr("Skips \(shortcut) step\(shortcut > 1 ? "s" : "")", "Saute \(shortcut) étape\(shortcut > 1 ? "s" : "")"))] : []
        out += perks.map { ($0.isBoon, $0.text()) }
        for kind in RoomKind.allCases {
            guard let share = rooms[kind] else { continue }
            let isWelcome = kind != .trap
            if share > 1.2 { out.append((isWelcome, tr("More \(kind.many.en) (\(kind.effect.en))", "Plus \(Perk.de(kind.many.fr)) (\(kind.effect.fr))"))) }
            if share < 0.85 { out.append((!isWelcome || kind == .elite, tr("Fewer \(kind.many.en) (\(kind.effect.en))", "Moins \(Perk.de(kind.many.fr)) (\(kind.effect.fr))"))) }
        }
        return out.filter(\.isGood) + out.filter { !$0.isGood }
    }

    static func danger(_ risk: Int) -> Phrase { [Phrase("Low", "Faible"), Phrase("Moderate", "Moyen"), Phrase("High", "Élevé"), Phrase("Extreme", "Extrême")][min(3, risk)] }
    static func loot(_ reward: Int) -> Phrase { [Phrase("Poor", "Maigre"), Phrase("Fair", "Correct"), Phrase("Good", "Bon"), Phrase("Excellent", "Excellent")][min(3, reward)] }

    static let byID: [String: Route] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    static let length = 5

    private init(_ id: String, _ en: String, _ fr: String, _ lineEN: String, _ lineFR: String, risk: Int, reward: Int,
                 _ perks: [Perk], _ rooms: [RoomKind: Double], shortcut: Int = 0) {
        self.id = id
        name = Phrase(en, fr)
        line = Phrase(lineEN, lineFR)
        self.perks = perks
        self.rooms = rooms
        self.risk = risk
        self.reward = reward
        self.shortcut = shortcut
    }

    static let all: [Route] = [
        Route("quiet", "Quiet Passage", "Passage tranquille", "Nobody comes this way. Nobody leaves gold here either.", "Personne ne passe ici. Personne n'y laisse d'or non plus.",
              risk: 0, reward: 0, [.foes(.power, -12), .stat(.gold, -20), .stat(.luck, -10)], [.spring: 1.8, .elite: 0.4]),
        Route("gallery", "Treasure Gallery", "Galerie au trésor", "Chests everywhere. So are the needles.", "Des coffres partout. Des aiguilles aussi.",
              risk: 1, reward: 2, [.trapSense(-40)], [.treasure: 2.6, .trap: 2.6, .fight: 0.8]),
        Route("hunt", "Hunting Grounds", "Terrain de chasse", "Crowded, loud, and good for learning.", "Du monde, du bruit, et de quoi apprendre.",
              risk: 2, reward: 1, [.stat(.insight, 35)], [.fight: 1.5, .elite: 1.4, .treasure: 0.5, .encounter: 0.5]),
        Route("cursed", "Cursed Stair", "Escalier maudit", "The steps are worn by people going down only.", "Les marches sont usées, mais seulement dans le sens de la descente.",
              risk: 3, reward: 3, [.foes(.power, 18), .foes(.health, 18), .stat(.luck, 70)], [:]),
        Route("springs", "Warm Springs", "Sources chaudes", "Take off your boots. Keep your sword.", "Retire tes bottes. Garde ton épée.",
              risk: 0, reward: 1, [.recovery(10), .stat(.insight, -15)], [.spring: 2.5]),
        Route("market", "Smugglers' Road", "Route des contrebandiers", "Everything here fell off a cart.", "Tout ce qui est ici est tombé d'un chariot.",
              risk: 1, reward: 2, [.stat(.gold, 90), .stat(.luck, -15)], [.rivals: 3, .encounter: 1.6]),
        Route("gauntlet", "The Gauntlet", "Le Défilé", "One door, one champion, again.", "Une porte, un champion, et on recommence.",
              risk: 3, reward: 3, [.stat(.luck, 25)], [.elite: 4.5, .fight: 0.5, .spring: 1.4]),
        Route("shaft", "Broken Shaft", "Puits effondré", "Faster down. Harder landing.", "On descend plus vite. On atterrit plus fort.",
              risk: 2, reward: 1, [.trapSense(-60)], [.trap: 1.5], shortcut: 2),
        Route("shrines", "Pilgrims' Walk", "Chemin des pèlerins", "Every alcove holds a small forgotten god.", "Chaque niche abrite un petit dieu oublié.",
              risk: 1, reward: 1, [], [.shrine: 7, .treasure: 0.7]),
        Route("dark", "Lightless Hall", "Salle sans lumière", "The lantern shrinks. So do the odds.", "La lanterne faiblit. Les chances aussi.",
              risk: 2, reward: 2, [.aura(.evasion, -8), .foes(.evasion, 10), .stat(.luck, 45)], [:]),
        Route("windy", "Windy Gallery", "Galerie venteuse", "The wind pushes you, and everyone else.", "Le vent te pousse, et tous les autres avec.",
              risk: 1, reward: 1, [.aura(.haste, 18), .foes(.haste, 18), .stat(.gold, 25)], [:]),
        Route("library", "Sunken Library", "Bibliothèque engloutie", "Quiet, please. Something is reading.", "Silence, merci. Quelque chose lit.",
              risk: 1, reward: 1, [.stat(.insight, 60), .stat(.gold, -25)], [.encounter: 2.5]),
        Route("arena", "Old Arena", "Vieille arène", "The stands are full. Do not look at the stands.", "Les gradins sont pleins. Ne regarde pas les gradins.",
              risk: 2, reward: 2, [.aura(.damage, 20), .foes(.damage, 20), .stat(.gold, 40)], [.rivals: 5, .elite: 1.5, .trap: 0.2]),
        Route("garden", "Glow Garden", "Jardin luisant", "Soft moss, slow air, long naps.", "Mousse tendre, air lent, longues siestes.",
              risk: 0, reward: 1, [.aura(.regen, 2), .aura(.haste, -6)], [.trap: 0.4]),
    ]
}

/// A blessing chosen at a camp, kept until the next one.
struct Boon: Sendable, Equatable, Identifiable {
    let id: String
    let name: Phrase
    let perks: [Perk]
    /// Where its altar's picture comes from.
    let altar: String

    var icon: String { "altar/\(altar)" }

    static let byID: [String: Boon] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    private init(_ id: String, _ altar: String, _ en: String, _ fr: String, _ perks: Perk...) {
        self.id = id
        self.altar = altar
        name = Phrase(en, fr)
        self.perks = perks
    }

    static let all: [Boon] = [
        Boon("warmth", "flame", "Hearth's Warmth", "Chaleur du foyer", .aura(.health, 18)),
        Boon("edge", "sword", "Honed Edge", "Fil affûté", .aura(.power, 14)),
        Boon("stone", "stone", "Stone Vow", "Vœu de pierre", .aura(.armor, 35), .aura(.ward, 20)),
        Boon("veil", "dusk", "Veil of Dusk", "Voile du soir", .aura(.evasion, 8)),
        Boon("gale", "storm", "Tailwind", "Vent arrière", .aura(.haste, 10)),
        Boon("hunger", "skulls", "Red Hunger", "Faim rouge", .aura(.leech, 6)),
        Boon("pyre", "flame", "Pyre Song", "Chant du bûcher", .aura(.fire, 35), .aura(.affliction, 20)),
        Boon("rime", "ice", "Rime Song", "Chant du frimas", .aura(.frost, 35), .foes(.haste, -5)),
        Boon("thunder", "storm", "Thunder Song", "Chant du tonnerre", .aura(.storm, 35), .aura(.crit, 4)),
        Boon("venom", "garden", "Viper Song", "Chant de la vipère", .aura(.venom, 30), .aura(.affliction, 30)),
        Boon("dusk", "dusk", "Raven Song", "Chant du corbeau", .aura(.shadow, 35), .aura(.leech, 2)),
        Boon("dawn", "gold", "Dawn Song", "Chant de l'aube", .aura(.light, 35), .aura(.healing, 15)),
        Boon("iron", "sword", "Iron Song", "Chant du fer", .aura(.physical, 28)),
        Boon("cellar", "flask", "Full Cellar", "Cave pleine", .flasks(2), .flaskPower(20)),
        Boon("greed", "gold", "Midas Itch", "Démangeaison d'or", .stat(.gold, 60)),
        Boon("fortune", "cards", "Loaded Dice", "Dés pipés", .stat(.luck, 35)),
        Boon("scholar", "book", "Scholar's Eye", "Œil du savant", .stat(.insight, 35)),
        Boon("thorns", "garden", "Briar Pact", "Pacte des ronces", .aura(.thorns, 35), .aura(.armor, 10)),
        Boon("precision", "eye", "Third Eye", "Troisième œil", .aura(.crit, 8), .aura(.critDamage, 20)),
        Boon("giantbane", "skulls", "Giantbane", "Fléau des géants", .versus(.elites, 25)),
        Boon("shelter", "light", "Morning Shelter", "Abri du matin", .on(.start, chance: 100, .shield(15))),
        Boon("phoenix", "flame", "Second Breath", "Second souffle", .secondWind(35)),
        Boon("patience", "time", "Slow Sand", "Sable lent", .skillHaste(.ultimate, 22)),
        Boon("mending", "light", "Quiet Mending", "Guérison muette", .recovery(12), .aura(.regen, 1)),
    ]
}

/// What hangs over a whole week, the same for every guild in the world: one gift, one worry.
struct Omen: Sendable, Equatable, Identifiable {
    let id: String
    let name: Phrase
    let perks: [Perk]

    static let byID: [String: Omen] = Dictionary(uniqueKeysWithValues: (gifts + worries).map { ($0.id, $0) })

    private init(_ id: String, _ en: String, _ fr: String, _ perks: Perk...) {
        self.id = id
        name = Phrase(en, fr)
        self.perks = perks
    }

    static let gifts: [Omen] = [
        Omen("goldrush", "Gold Rush", "Ruée vers l'or", .stat(.gold, 40)),
        Omen("kindStars", "Kind Stars", "Étoiles clémentes", .stat(.luck, 25)),
        Omen("schoolYear", "Old Lessons", "Vieilles leçons", .stat(.insight, 25)),
        Omen("fullMoon", "Full Moon", "Pleine lune", .aura(.crit, 6)),
        Omen("harvest", "Harvest Week", "Semaine des moissons", .recovery(8)),
        Omen("longDays", "Long Days", "Longs jours", .aura(.light, 25), .aura(.healing, 12)),
        Omen("dryWood", "Dry Wood", "Bois sec", .aura(.fire, 25)),
        Omen("coldSnap", "Cold Snap", "Coup de froid", .aura(.frost, 25)),
        Omen("staticAir", "Static Air", "Air électrique", .aura(.storm, 25)),
        Omen("sharpWeek", "Grinding Week", "Semaine d'affûtage", .aura(.physical, 20)),
    ]

    static let worries: [Omen] = [
        Omen("bloodMoon", "Blood Moon", "Lune de sang", .foes(.power, 10)),
        Omen("thickHides", "Thick Hides", "Cuirs épais", .foes(.health, 14)),
        Omen("restless", "Restless Dark", "Ombre agitée", .foes(.haste, 9)),
        Omen("rustyTraps", "Fresh Traps", "Pièges tout neufs", .trapSense(-50)),
        Omen("ironWeek", "Iron Week", "Semaine de fer", .foes(.armor, 30)),
        Omen("hexWeek", "Muffled Magic", "Magie étouffée", .foes(.ward, 30)),
        Omen("thinBlood", "Thin Blood", "Sang clair", .aura(.healing, -12)),
        Omen("slippery", "Slippery Week", "Semaine glissante", .foes(.evasion, 6)),
    ]

    /// The ISO week a date belongs to, as "2026-W50".
    static func week(of date: Date) -> String {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        let parts = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return String(format: "%04d-W%02d", parts.yearForWeekOfYear ?? 0, parts.weekOfYear ?? 0)
    }

    static func pair(week: String) -> [Omen] {
        var dice = Dice(Dice.hash("omen:" + week))
        return [dice.pick(gifts), dice.pick(worries)]
    }
}
