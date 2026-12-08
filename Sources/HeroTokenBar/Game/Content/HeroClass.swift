import Foundation

enum Role: String, Sendable, CaseIterable {
    case tank, fighter, marksman, caster, healer, support

    var name: Phrase {
        switch self {
        case .tank: Phrase("Tank", "Protecteur")
        case .fighter: Phrase("Fighter", "Combattant")
        case .marksman: Phrase("Marksman", "Tireur")
        case .caster: Phrase("Caster", "Mage")
        case .healer: Phrase("Healer", "Soigneur")
        case .support: Phrase("Support", "Soutien")
        }
    }

    /// What they do in a battle, in a few words.
    var job: Phrase {
        switch self {
        case .tank: Phrase("Takes the hits so that the others do not.", "Encaisse les coups à la place des autres.")
        case .fighter: Phrase("Hits hard, up close.", "Frappe fort, au corps à corps.")
        case .marksman: Phrase("Shoots from afar.", "Tire de loin.")
        case .caster: Phrase("Attacks from afar, with magic.", "Attaque de loin, avec la magie.")
        case .healer: Phrase("Heals the team during battles.", "Soigne l'équipe pendant les combats.")
        case .support: Phrase("Makes the team stronger and the enemies weaker.", "Renforce l'équipe et affaiblit les ennemis.")
        }
    }

    /// How much offense counts next to survival when the game compares gear and heroes.
    var offense: Double {
        switch self {
        case .tank: 0.3
        case .fighter: 0.68
        case .marksman, .caster: 0.75
        case .healer: 0.6
        case .support: 0.6
        }
    }
}

enum WeaponKind: String, Codable, CaseIterable, Sendable {
    case blade, axe, dagger, polearm, hammer, bow, staff
}

enum ArmorWeight: String, Codable, CaseIterable, Sendable {
    case heavy, medium, light

    var name: Phrase {
        switch self {
        case .heavy: Phrase("Heavy", "Lourd")
        case .medium: Phrase("Medium", "Intermédiaire")
        case .light: Phrase("Light", "Léger")
        }
    }
}

/// A choice among three, made when a hero reaches its level and changed freely afterwards.
struct Talent: Sendable, Equatable {
    let name: Phrase
    let perks: [Perk]
}

enum HeroClass: String, Codable, CaseIterable, Sendable {
    case warden, runesmith, reaver, shadowblade, monk
    case ranger, pyromancer, frostweaver, stormcaller, cleric, occultist, bard

    struct Data: Sendable {
        let name: Phrase
        let motto: Phrase
        let role: Role
        let row: Row
        let weapon: WeaponKind
        let armor: ArmorWeight
        /// Health, power, armor and ward against the reference hero's.
        let health: Double, power: Double, guardShare: Double, wardShare: Double
        /// Points every hero of the class has from the start.
        let points: [Stat: Double]
        let kit: [Skill]
        /// Four tiers of three.
        let talents: [[Talent]]
    }

    var data: Data { HeroClass.table[self]! }
    var name: Phrase { data.name }
    var role: Role { data.role }
    var row: Row { data.row }
    var kit: [Skill] { data.kit }

    /// The levels that open each tier of talents.
    static let talentLevels = [5, 15, 30, 50]

    private static let table: [HeroClass: Data] = [
        .warden: wardenData, .runesmith: runesmithData, .reaver: reaverData, .shadowblade: shadowbladeData, .monk: monkData, .ranger: rangerData,
        .pyromancer: pyromancerData, .frostweaver: frostweaverData, .stormcaller: stormcallerData, .cleric: clericData,
        .occultist: occultistData, .bard: bardData,
    ]

    private static func talent(_ en: String, _ fr: String, _ perks: Perk...) -> Talent {
        Talent(name: Phrase(en, fr), perks: perks)
    }

    // MARK: The front row

    private static let wardenData = Data(
        name: Phrase("Warden", "Garde"), motto: Phrase("Nothing gets past the shield.", "Rien ne passe le bouclier."),
        role: .tank, row: .front, weapon: .blade, armor: .heavy, health: 1.9, power: 0.78, guardShare: 2.0, wardShare: 1.4,
        points: [.haste: -5, .crit: 5],
        kit: [
            Skill("shieldBash", Phrase("Shield Bash", "Coup de bouclier"), .physical, .frontFoe,
                  [.strike(95, hits: 1), .inflict(.weak, seconds: 3, 12, chance: 35)]),
            Skill("challenge", Phrase("Challenge", "Défi"), .physical, .allFoes, cooldown: 10, rule: .unlessActive(.taunt),
                  [.inflict(.taunt, seconds: 6, 0, chance: 100), .grantSelf(.guarded, seconds: 6, 25)]),
            Skill("shieldWall", Phrase("Shield Wall", "Mur de boucliers"), .physical, .allAllies, cooldown: 14,
                  [.barrierFromHealth(9)]),
            Skill("lastBastion", Phrase("Last Bastion", "Dernier bastion"), .physical, .allAllies, cooldown: 32, rule: .partyBelow(75),
                  [.grant(.guarded, seconds: 7, 40), .healShare(10)]),
        ],
        talents: [
            [talent("Stone Stance", "Posture de pierre", .stat(.armor, 25), .stat(.ward, 15)),
             talent("Iron Constitution", "Constitution de fer", .stat(.health, 16)),
             talent("Spiked Shield", "Bouclier à pointes", .stat(.thorns, 25), .stat(.power, 10))],
            [talent("Loud Voice", "Voix de stentor", .skillHaste(.first, 25), .skillInflicts(.first, .regen, seconds: 6, 30, chance: 100)),
             talent("Interlocked Shields", "Boucliers liés", .skillPower(.second, 40)),
             talent("Punishing Blows", "Coups vengeurs", .skillPower(.basic, 45), .skillInflicts(.basic, .sunder, seconds: 5, 20, chance: 50))],
            [talent("Unbroken", "Inébranlable", .secondWind(30)),
             talent("Guardian's Oath", "Serment du gardien", .aura(.toughness, 6)),
             talent("Retribution", "Représailles", .on(.hurt, chance: 25, .strike(.light, 80)))],
            [talent("Living Fortress", "Forteresse vivante", .desperate(.toughness, 30), .stat(.regen, 2)),
             talent("Standard Bearer", "Porte-étendard", .aura(.damage, 8), .aura(.health, 6)),
             talent("Avalanche", "Avalanche", .skillSpreads(.basic, 60), .stat(.physical, 20))],
        ])

    private static let runesmithData = Data(
        name: Phrase("Runesmith", "Runiste"), motto: Phrase("Every wound is a rune waiting to be carved.", "Chaque plaie est une rune à graver."),
        role: .tank, row: .front, weapon: .hammer, armor: .heavy, health: 1.6, power: 0.9, guardShare: 1.7, wardShare: 1.8,
        points: [.haste: -8, .crit: 5, .thorns: 10],
        kit: [
            Skill("runeHammer", Phrase("Rune Hammer", "Marteau runique"), .storm, .frontFoe,
                  [.strike(105, hits: 1), .inflict(.sunder, seconds: 5, 15, chance: 40)]),
            Skill("wardingRune", Phrase("Warding Rune", "Rune de garde"), .storm, .weakestAlly, cooldown: 8, rule: .allyBelow(85),
                  [.barrier(230)]),
            Skill("brandingRune", Phrase("Branding Rune", "Rune infamante"), .fire, .frontRow, cooldown: 11,
                  [.strike(110, hits: 1), .inflict(.sunder, seconds: 7, 30, chance: 100), .inflict(.taunt, seconds: 4, 0, chance: 100)]),
            Skill("worldAnvil", Phrase("World Anvil", "Enclume du monde"), .storm, .allFoes, cooldown: 30,
                  [.strike(190, hits: 1), .inflict(.stun, seconds: 2.5, 0, chance: 80), .grantSelf(.guarded, seconds: 6, 30)]),
        ],
        talents: [
            [talent("Barbed Runes", "Runes barbelées", .stat(.thorns, 30)),
             talent("Masterwork Plate", "Plates de maître", .stat(.armor, 18), .stat(.ward, 18)),
             talent("Heavy Hand", "Main lourde", .stat(.power, 16))],
            [talent("Twice Carved", "Deux fois gravée", .skillPower(.first, 40)),
             talent("Deep Brand", "Marque profonde", .skillInflicts(.second, .burn, seconds: 6, 30, chance: 100)),
             talent("Resonance", "Résonance", .skillInflicts(.basic, .shock, seconds: 4, 12, chance: 60))],
            [talent("Rune of Return", "Rune de retour", .on(.hurt, chance: 20, .shield(6))),
             talent("Rune of Sharing", "Rune de partage", .aura(.shielding, 25), .aura(.ward, 12)),
             talent("Rune of Ruin", "Rune de ruine", .versus(.condition(.sunder), 25))],
            [talent("Anvil Echo", "Écho de l'enclume", .skillHaste(.ultimate, 30)),
             talent("Living Metal", "Métal vivant", .desperate(.thorns, 60), .stat(.health, 15)),
             talent("Forge of Heroes", "Forge des héros", .aura(.power, 8), .aura(.armor, 10))],
        ])

    private static let reaverData = Data(
        name: Phrase("Reaver", "Ravageur"), motto: Phrase("The best armor is a dead enemy.", "La meilleure armure, c'est un ennemi mort."),
        role: .fighter, row: .front, weapon: .axe, armor: .heavy, health: 1.45, power: 1.15, guardShare: 1.1, wardShare: 0.8,
        points: [.haste: 5, .crit: 10, .leech: 5],
        kit: [
            Skill("cleave", Phrase("Cleave", "Fauchage"), .physical, .frontFoe,
                  [.strike(115, hits: 1), .inflict(.bleed, seconds: 4, 12, chance: 30)]),
            Skill("rend", Phrase("Rend", "Lacération"), .physical, .frontFoe, cooldown: 7,
                  [.strike(170, hits: 1), .inflict(.bleed, seconds: 8, 32, chance: 100)]),
            Skill("bloodFrenzy", Phrase("Blood Frenzy", "Frénésie"), .physical, .caster, cooldown: 14, rule: .unlessActive(.might),
                  [.cost(8), .grant(.might, seconds: 8, 30), .grant(.swift, seconds: 8, 30)]),
            Skill("carnage", Phrase("Carnage", "Carnage"), .physical, .allFoes, cooldown: 26,
                  [.strike(120, hits: 2), .exploit(.bleed, 40), .drain(20)]),
        ],
        talents: [
            [talent("Bloodthirst", "Soif de sang", .stat(.leech, 6)),
             talent("Brutality", "Brutalité", .stat(.critDamage, 35)),
             talent("Thick Skin", "Peau dure", .stat(.health, 15), .stat(.armor, 12))],
            [talent("Jagged Edge", "Tranchant dentelé", .stat(.affliction, 40)),
             talent("Wide Swing", "Large envolée", .skillSpreads(.basic, 65)),
             talent("Endless Fury", "Fureur sans fin", .skillHaste(.second, 35))],
            [talent("Executioner", "Bourreau", .versus(.wounded, 35)),
             talent("Deathwish", "Goût du risque", .desperate(.damage, 35), .desperate(.haste, 20)),
             talent("Trophy Hunter", "Chasseur de trophées", .on(.kill, chance: 100, .mend(8)), .on(.kill, chance: 100, .quicken(3)))],
            [talent("Red Harvest", "Moisson rouge", .versus(.condition(.bleed), 25)),
             talent("Too Angry to Die", "Trop en colère pour mourir", .secondWind(35), .desperate(.leech, 15)),
             talent("Warpath", "Sentier de guerre", .skillHaste(.ultimate, 30), .skillPower(.ultimate, 20))],
        ])

    private static let shadowbladeData = Data(
        name: Phrase("Shadowblade", "Lame d'ombre"), motto: Phrase("You were dead when the torch flickered.", "Tu étais mort quand la torche a vacillé."),
        role: .fighter, row: .front, weapon: .dagger, armor: .medium, health: 1.08, power: 1.08, guardShare: 0.85, wardShare: 0.9,
        points: [.haste: 25, .crit: 18, .evasion: 14],
        kit: [
            Skill("twinStabs", Phrase("Twin Stabs", "Double estocade"), .physical, .frontFoe,
                  [.strike(58, hits: 2), .inflict(.poison, seconds: 5, 9, chance: 35)]),
            Skill("envenom", Phrase("Envenom", "Envenimer"), .venom, .strongestFoe, cooldown: 8,
                  [.strike(80, hits: 1), .inflict(.poison, seconds: 8, 38, chance: 100)]),
            Skill("backstab", Phrase("Backstab", "Coup dans le dos"), .shadow, .weakestFoe, cooldown: 9, ranged: true,
                  [.strike(240, hits: 1), .precise(35), .grantSelf(.veil, seconds: 3, 25)]),
            Skill("deathMark", Phrase("Death Mark", "Marque de mort"), .shadow, .strongestFoe, cooldown: 25, ranged: true,
                  [.strike(420, hits: 1), .execute(below: 50, 50), .inflict(.mark, seconds: 8, 25, chance: 100)]),
        ],
        talents: [
            [talent("Razor Reflexes", "Réflexes de rasoir", .stat(.evasion, 10)),
             talent("Killer Instinct", "Instinct de tueur", .stat(.crit, 10)),
             talent("Virulence", "Virulence", .stat(.affliction, 30), .stat(.venom, 12))],
            [talent("Shadow Step", "Pas de l'ombre", .skillHaste(.second, 30)),
             talent("Cocktail", "Cocktail", .skillSpreads(.first, 70)),
             talent("Open Wounds", "Plaies ouvertes", .skillInflicts(.basic, .bleed, seconds: 5, 10, chance: 60))],
            [talent("Riposte", "Riposte", .on(.dodge, chance: 100, .strike(.physical, 110))),
             talent("Predator", "Prédateur", .versus(.condition(.poison), 22)),
             talent("Cutpurse", "Coupe-bourse", .stat(.gold, 25), .stat(.luck, 12), .trapSense(40))],
            [talent("Perfect Murder", "Crime parfait", .stat(.critDamage, 60)),
             talent("Ghost", "Fantôme", .desperate(.evasion, 30), .secondWind(25)),
             talent("Contract Killer", "Tueur à gages", .on(.kill, chance: 100, .quicken(8)), .versus(.bosses, 15))],
        ])

    private static let monkData = Data(
        name: Phrase("Monk", "Moine"), motto: Phrase("Breathe in. Break a jaw. Breathe out.", "Inspire. Brise une mâchoire. Expire."),
        role: .fighter, row: .front, weapon: .polearm, armor: .medium, health: 1.4, power: 0.98, guardShare: 1.0, wardShare: 1.3,
        points: [.haste: 18, .crit: 8, .evasion: 16],
        kit: [
            Skill("flurry", Phrase("Flurry", "Rafale de coups"), .physical, .frontFoe, [.strike(42, hits: 3)]),
            Skill("innerPeace", Phrase("Inner Peace", "Paix intérieure"), .light, .caster, cooldown: 11, rule: .selfBelow(75),
                  [.heal(190), .grant(.guarded, seconds: 5, 20), .cleanse]),
            Skill("sweepingPalm", Phrase("Sweeping Palm", "Paume balayante"), .light, .frontRow, cooldown: 9,
                  [.strike(120, hits: 1), .inflict(.stun, seconds: 1.5, 0, chance: 45), .inflict(.taunt, seconds: 4, 0, chance: 100)]),
            Skill("thousandFists", Phrase("Thousand Fists", "Mille poings"), .light, .someFoes(10, repeats: true), cooldown: 27,
                  [.strike(62, hits: 1), .drainForAll(12)]),
        ],
        talents: [
            [talent("Flowing Water", "Eau vive", .stat(.evasion, 10)),
             talent("Iron Body", "Corps de fer", .stat(.health, 15)),
             talent("Swift Hands", "Mains lestes", .stat(.haste, 12))],
            [talent("Shared Breath", "Souffle partagé", .on(.heal, chance: 100, .mendAll(4))),
             talent("Pressure Points", "Points de pression", .skillInflicts(.basic, .weak, seconds: 4, 15, chance: 60)),
             talent("Tremor", "Secousse", .skillPower(.second, 45))],
            [talent("Counterstrike", "Contre-attaque", .on(.dodge, chance: 100, .strike(.light, 100))),
             talent("Serenity", "Sérénité", .stat(.regen, 3), .stat(.ward, 20)),
             talent("Focus", "Concentration", .stat(.crit, 10), .stat(.critDamage, 25))],
            [talent("Transcendence", "Transcendance", .skillHaste(.ultimate, 30)),
             talent("Harmony", "Harmonie", .aura(.haste, 7), .aura(.evasion, 4)),
             talent("Diamond Soul", "Âme de diamant", .secondWind(40), .desperate(.toughness, 20))],
        ])

    // MARK: The back row

    private static let rangerData = Data(
        name: Phrase("Ranger", "Rôdeur"), motto: Phrase("Three arrows ahead of you.", "Trois flèches d'avance."),
        role: .marksman, row: .back, weapon: .bow, armor: .medium, health: 0.98, power: 1.16, guardShare: 0.8, wardShare: 0.8,
        points: [.haste: 10, .crit: 14],
        kit: [
            Skill("aimedShot", Phrase("Aimed Shot", "Tir visé"), .physical, .weakestFoe, ranged: true, [.strike(108, hits: 1)]),
            Skill("pinningShot", Phrase("Pinning Shot", "Tir clouant"), .physical, .strongestFoe, cooldown: 7, ranged: true,
                  [.strike(150, hits: 1), .inflict(.chill, seconds: 5, 30, chance: 100), .inflict(.mark, seconds: 5, 12, chance: 100)]),
            Skill("volley", Phrase("Volley", "Volée"), .physical, .allFoes, cooldown: 10, rule: .foesAtLeast(2), ranged: true,
                  [.strike(82, hits: 1), .inflict(.bleed, seconds: 4, 10, chance: 50)]),
            Skill("deadeye", Phrase("Deadeye", "Œil mortel"), .physical, .strongestFoe, cooldown: 24, ranged: true,
                  [.strike(460, hits: 1), .pierce(70), .precise(25)]),
        ],
        talents: [
            [talent("Keen Eye", "Regard perçant", .stat(.crit, 10)),
             talent("Quick Draw", "Dégaine rapide", .stat(.haste, 12)),
             talent("Broadheads", "Pointes larges", .stat(.physical, 18))],
            [talent("Rain of Arrows", "Pluie de flèches", .skillPower(.second, 35)),
             talent("Crippling Shot", "Tir invalidant", .skillInflicts(.first, .weak, seconds: 5, 25, chance: 100)),
             talent("Split Arrow", "Flèche fendue", .skillSpreads(.basic, 50))],
            [talent("Big Game", "Gros gibier", .versus(.elites, 22)),
             talent("Hawk's Patience", "Patience du faucon", .versus(.healthy, 35)),
             talent("Pathfinder", "Éclaireur", .stat(.luck, 15), .trapSense(50), .recovery(3))],
            [talent("One Shot", "Un seul tir", .skillPower(.ultimate, 45)),
             talent("Hunter's Rhythm", "Rythme du chasseur", .on(.crit, chance: 100, .quicken(1.2))),
             talent("Wolf Pack", "Meute", .aura(.crit, 5), .aura(.physical, 10))],
        ])

    private static let pyromancerData = Data(
        name: Phrase("Pyromancer", "Pyromancien"), motto: Phrase("It was cold. It is no longer cold.", "Il faisait froid. Il ne fait plus froid."),
        role: .caster, row: .back, weapon: .staff, armor: .light, health: 0.88, power: 1.2, guardShare: 0.55, wardShare: 1.1,
        points: [.crit: 8],
        kit: [
            Skill("firebolt", Phrase("Firebolt", "Trait de feu"), .fire, .anyFoe, ranged: true,
                  [.strike(98, hits: 1), .inflict(.burn, seconds: 4, 10, chance: 40)]),
            Skill("fireball", Phrase("Fireball", "Boule de feu"), .fire, .allFoes, cooldown: 8, ranged: true,
                  [.strike(88, hits: 1), .inflict(.burn, seconds: 6, 18, chance: 100)]),
            Skill("combust", Phrase("Combust", "Embrasement"), .fire, .strongestFoe, cooldown: 9, ranged: true,
                  [.strike(190, hits: 1), .exploit(.burn, 60)]),
            Skill("meteor", Phrase("Meteor", "Météore"), .fire, .allFoes, cooldown: 28, ranged: true,
                  [.strike(280, hits: 1), .inflict(.burn, seconds: 8, 26, chance: 100)]),
        ],
        talents: [
            [talent("Kindling", "Petit bois", .stat(.fire, 18)),
             talent("Slow Burn", "Feu couvant", .stat(.affliction, 40)),
             talent("Ember Cloak", "Manteau de braises", .stat(.health, 14), .on(.hurt, chance: 30, .inflict(.burn, seconds: 4, 15)))],
            [talent("Wildfire", "Feu de forêt", .skillHaste(.first, 25)),
             talent("Flashpoint", "Point d'éclair", .skillPower(.second, 40)),
             talent("Searing Bolts", "Traits ardents", .skillInflicts(.basic, .burn, seconds: 6, 16, chance: 100))],
            [talent("Arsonist", "Incendiaire", .versus(.condition(.burn), 20)),
             talent("Melt Armor", "Fondre l'armure", .skillInflicts(.first, .sunder, seconds: 6, 22, chance: 100)),
             talent("Chain Reaction", "Réaction en chaîne", .on(.kill, chance: 100, .strikeAll(.fire, 60)))],
            [talent("Second Sun", "Second soleil", .skillPower(.ultimate, 40)),
             talent("Phoenix", "Phénix", .secondWind(40), .desperate(.fire, 40)),
             talent("Inferno", "Fournaise", .aura(.fire, 15), .foes(.ward, -10))],
        ])

    private static let frostweaverData = Data(
        name: Phrase("Frostweaver", "Tisse-givre"), motto: Phrase("Patience is also a kind of cold.", "La patience aussi est un froid."),
        role: .caster, row: .back, weapon: .staff, armor: .light, health: 0.95, power: 1.05, guardShare: 0.6, wardShare: 1.3,
        points: [.crit: 6, .shielding: 10],
        kit: [
            Skill("iceShard", Phrase("Ice Shard", "Éclat de glace"), .frost, .anyFoe, ranged: true,
                  [.strike(95, hits: 1), .inflict(.chill, seconds: 4, 18, chance: 60)]),
            Skill("frostNova", Phrase("Frost Nova", "Nova de givre"), .frost, .allFoes, cooldown: 11, ranged: true,
                  [.strike(80, hits: 1), .inflict(.chill, seconds: 5, 25, chance: 100), .inflict(.freeze, seconds: 2, 0, chance: 35)]),
            Skill("iceBarrier", Phrase("Ice Barrier", "Barrière de glace"), .frost, .weakestAlly, cooldown: 9, rule: .allyBelow(80),
                  [.barrier(240), .grant(.guarded, seconds: 4, 12)]),
            Skill("absoluteZero", Phrase("Absolute Zero", "Zéro absolu"), .frost, .allFoes, cooldown: 30, ranged: true,
                  [.strike(215, hits: 1), .exploit(.chill, 30), .inflict(.freeze, seconds: 3, 0, chance: 85)]),
        ],
        talents: [
            [talent("Rime", "Frimas", .stat(.frost, 18)),
             talent("Glacial Armor", "Armure glaciaire", .stat(.armor, 30), .stat(.health, 10)),
             talent("Biting Cold", "Froid mordant", .skillInflicts(.basic, .weak, seconds: 4, 12, chance: 60))],
            [talent("Long Winter", "Long hiver", .skillHaste(.first, 25)),
             talent("Crystal Shell", "Coque de cristal", .skillPower(.second, 45)),
             talent("Shatter", "Fracasser", .versus(.condition(.freeze), 60))],
            [talent("Permafrost", "Pergélisol", .versus(.condition(.chill), 18)),
             talent("Snowdrift", "Congère", .aura(.shielding, 20), .aura(.toughness, 4)),
             talent("Icicles", "Stalactites", .skillSpreads(.basic, 50))],
            [talent("Ice Age", "Âge de glace", .skillHaste(.ultimate, 30)),
             talent("Frozen Heart", "Cœur gelé", .secondWind(35), .on(.hurt, chance: 20, .inflict(.freeze, seconds: 1.5, 0))),
             talent("Avalanche of Glass", "Avalanche de verre", .stat(.crit, 12), .stat(.critDamage, 45))],
        ])

    private static let stormcallerData = Data(
        name: Phrase("Stormcaller", "Appelle-foudre"), motto: Phrase("Count the seconds. There are none.", "Compte les secondes. Il n'y en a pas."),
        role: .caster, row: .back, weapon: .staff, armor: .light, health: 0.88, power: 1.12, guardShare: 0.55, wardShare: 1.1,
        points: [.haste: 10, .crit: 12],
        kit: [
            Skill("arc", Phrase("Arc", "Arc électrique"), .storm, .someFoes(2, repeats: false), ranged: true,
                  [.strike(62, hits: 1), .inflict(.shock, seconds: 3, 8, chance: 30)]),
            Skill("conduit", Phrase("Conduit", "Conducteur"), .storm, .strongestAlly, cooldown: 12, rule: .unlessActive(.swift),
                  [.grant(.swift, seconds: 8, 30), .grant(.might, seconds: 8, 12), .hasten(2)]),
            Skill("thunderclap", Phrase("Thunderclap", "Coup de tonnerre"), .storm, .someFoes(3, repeats: false), cooldown: 8, ranged: true,
                  [.strike(130, hits: 1), .inflict(.shock, seconds: 6, 18, chance: 100)]),
            Skill("tempest", Phrase("Tempest", "Tempête"), .storm, .someFoes(9, repeats: true), cooldown: 26, ranged: true,
                  [.strike(85, hits: 1), .exploit(.shock, 25), .inflict(.stun, seconds: 1, 0, chance: 12)]),
        ],
        talents: [
            [talent("High Voltage", "Haute tension", .stat(.storm, 18)),
             talent("Static Field", "Champ statique", .stat(.evasion, 8), .stat(.health, 10)),
             talent("Racing Pulse", "Pouls rapide", .stat(.haste, 12))],
            [talent("Superconductor", "Supraconducteur", .skillHaste(.first, 25), .skillPower(.first, 20)),
             talent("Rolling Thunder", "Tonnerre roulant", .skillHaste(.second, 30)),
             talent("Forked Lightning", "Éclair ramifié", .skillSpreads(.basic, 75))],
            [talent("Overload", "Surcharge", .versus(.condition(.shock), 20)),
             talent("Feedback", "Retour de flamme", .on(.crit, chance: 30, .strike(.storm, 70))),
             talent("Grounding", "Mise à la terre", .aura(.ward, 18), .aura(.haste, 4))],
            [talent("Eye of the Storm", "Œil du cyclone", .skillPower(.ultimate, 35), .stat(.toughness, 8)),
             talent("Perpetual Motion", "Mouvement perpétuel", .on(.crit, chance: 100, .quicken(1.2))),
             talent("Lightning Rod", "Paratonnerre", .on(.hurt, chance: 35, .strikeAll(.storm, 35)))],
        ])

    private static let clericData = Data(
        name: Phrase("Cleric", "Clerc"), motto: Phrase("Not today. Not on my watch.", "Pas aujourd'hui. Pas devant moi."),
        role: .healer, row: .back, weapon: .hammer, armor: .light, health: 1.12, power: 0.98, guardShare: 0.8, wardShare: 1.4,
        points: [.crit: 5, .healing: 10],
        kit: [
            Skill("smite", Phrase("Smite", "Châtiment"), .light, .anyFoe, ranged: true, [.strike(85, hits: 1), .drainForAll(8)]),
            Skill("mend", Phrase("Mend", "Guérison"), .light, .weakestAlly, cooldown: 4, rule: .allyBelow(80), [.heal(210)]),
            Skill("prayer", Phrase("Prayer", "Prière"), .light, .allAllies, cooldown: 12, rule: .partyBelow(80),
                  [.heal(105), .grant(.regen, seconds: 5, 14), .cleanse]),
            Skill("dawn", Phrase("Dawn", "Aube"), .light, .fallenAlly, cooldown: 34, rule: .allyFallen,
                  [.revive(50), .grant(.guarded, seconds: 5, 30)]),
        ],
        talents: [
            [talent("Gentle Hands", "Mains douces", .stat(.healing, 18)),
             talent("Vestments", "Vêtements sacerdotaux", .stat(.armor, 25), .stat(.health, 12)),
             talent("Zeal", "Zèle", .stat(.light, 35), .stat(.haste, 6))],
            [talent("Quick Prayer", "Prière éclair", .skillHaste(.second, 25)),
             talent("Deep Mending", "Guérison profonde", .skillPower(.first, 28)),
             talent("Judgement", "Jugement", .skillInflicts(.basic, .shock, seconds: 5, 10, chance: 60))],
            [talent("Guardian Spirit", "Esprit gardien", .on(.heal, chance: 30, .shieldAll(4))),
             talent("Sanctuary", "Sanctuaire", .aura(.toughness, 5), .aura(.regen, 1)),
             talent("Exorcist", "Exorciste", .versus(.family(.undead), 40), .versus(.family(.demon), 40), .versus(.family(.spirit), 40))],
            [talent("Miracle", "Miracle", .skillHaste(.ultimate, 35), .skillPower(.ultimate, 40)),
             talent("Martyr", "Martyr", .on(.allyFalls, chance: 100, .mendAll(20))),
             talent("Holy Fire", "Feu sacré", .skillSpreads(.basic, 60), .stat(.power, 12))],
        ])

    private static let occultistData = Data(
        name: Phrase("Occultist", "Occultiste"), motto: Phrase("The dark pays its debts.", "L'ombre paie ses dettes."),
        role: .caster, row: .back, weapon: .staff, armor: .light, health: 1.0, power: 1.12, guardShare: 0.55, wardShare: 1.2,
        points: [.crit: 6, .affliction: 10],
        kit: [
            Skill("siphon", Phrase("Siphon", "Siphon"), .shadow, .anyFoe, ranged: true, [.strike(95, hits: 1), .drain(35)]),
            Skill("hex", Phrase("Hex", "Maléfice"), .shadow, .strongestFoe, cooldown: 8, ranged: true,
                  [.strike(90, hits: 1), .inflict(.weak, seconds: 7, 25, chance: 100), .inflict(.shock, seconds: 7, 15, chance: 100)]),
            Skill("plague", Phrase("Plague", "Peste"), .venom, .allFoes, cooldown: 11, rule: .unlessActive(.poison), ranged: true,
                  [.inflict(.poison, seconds: 9, 27, chance: 100), .inflict(.decay, seconds: 9, 40, chance: 100)]),
            Skill("soulHarvest", Phrase("Soul Harvest", "Moisson des âmes"), .shadow, .allFoes, cooldown: 28, ranged: true,
                  [.strike(215, hits: 1), .drainForAll(14)]),
        ],
        talents: [
            [talent("Dark Pact", "Pacte obscur", .stat(.shadow, 18)),
             talent("Contagion", "Contagion", .stat(.affliction, 35)),
             talent("Borrowed Life", "Vie empruntée", .stat(.leech, 6), .stat(.health, 8))],
            [talent("Deeper Hex", "Maléfice profond", .skillSpreads(.first, 70)),
             talent("Virulent Strain", "Souche virulente", .skillPower(.second, 40)),
             talent("Hungering Dark", "Ombre affamée", .skillPower(.basic, 35))],
            [talent("Torment", "Tourment", .versus(.condition(.poison), 22)),
             talent("Curse of Frailty", "Malédiction de fragilité", .foes(.power, -6)),
             talent("Grim Bargain", "Sombre marché", .on(.kill, chance: 100, .mendAll(4)), .stat(.luck, 10))],
            [talent("Reaper", "Faucheur", .skillHaste(.ultimate, 25), .versus(.wounded, 25)),
             talent("Undying", "Sans trépas", .secondWind(45)),
             talent("Black Sabbath", "Sabbat noir", .aura(.shadow, 12), .aura(.affliction, 25))],
        ])

    private static let bardData = Data(
        name: Phrase("Bard", "Barde"), motto: Phrase("If we die, it will rhyme.", "Si on meurt, ça rimera."),
        role: .support, row: .back, weapon: .blade, armor: .medium, health: 1.1, power: 0.95, guardShare: 0.85, wardShare: 1.0,
        points: [.haste: 10, .crit: 8, .insight: 5],
        kit: [
            Skill("dissonance", Phrase("Dissonance", "Dissonance"), .storm, .anyFoe, ranged: true,
                  [.strike(82, hits: 1), .inflict(.weak, seconds: 3, 10, chance: 40)]),
            Skill("warSong", Phrase("War Song", "Chant de guerre"), .light, .allAllies, cooldown: 13, rule: .unlessActive(.might),
                  [.grant(.might, seconds: 8, 18)]),
            Skill("lullaby", Phrase("Lullaby", "Berceuse"), .frost, .strongestFoe, cooldown: 10, ranged: true,
                  [.inflict(.stun, seconds: 3, 0, chance: 90), .inflict(.sunder, seconds: 6, 20, chance: 100)]),
            Skill("crescendo", Phrase("Crescendo", "Crescendo"), .light, .allAllies, cooldown: 28,
                  [.grant(.swift, seconds: 9, 35), .heal(120), .hasten(5)]),
        ],
        talents: [
            [talent("Perfect Pitch", "Oreille absolue", .stat(.power, 14)),
             talent("Encore", "Bis", .stat(.haste, 12)),
             talent("Traveller's Tales", "Récits de voyage", .stat(.insight, 15), .stat(.gold, 15))],
            [talent("Battle Hymn", "Hymne de bataille", .skillHaste(.first, 30)),
             talent("Discordant Chorus", "Chœur discordant", .skillSpreads(.basic, 60)),
             talent("Soothing Voice", "Voix apaisante", .skillInflicts(.first, .regen, seconds: 6, 22, chance: 100))],
            [talent("Inspiration", "Inspiration", .aura(.crit, 5), .aura(.critDamage, 15)),
             talent("Marching Beat", "Pas cadencé", .aura(.haste, 6)),
             talent("Satire", "Satire", .foes(.damage, -5))],
            [talent("Grand Finale", "Grand final", .skillHaste(.ultimate, 30)),
             talent("Epic Ballad", "Ballade épique", .aura(.damage, 10)),
             talent("The Show Goes On", "Le spectacle continue", .on(.allyFalls, chance: 100, .gainAll(.might, seconds: 10, 40)), .secondWind(30))],
        ])
}
