import Foundation

/// A named item with a power of its own: legendary, or mythic when the Delve is generous.
struct Unique: Sendable, Equatable, Identifiable {
    let id: String
    let name: Phrase
    /// The kind of item it is.
    let base: String
    let perks: [Perk]
    let lore: Phrase

    var kind: ItemBase { ItemBase.byID[base]! }
    var icon: String { "unique/\(id)" }

    static let byID: [String: Unique] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    static let all: [Unique] = weapons + wear + charms

    private init(_ id: String, _ base: String, _ en: String, _ fr: String, _ perks: [Perk], _ loreEN: String, _ loreFR: String) {
        self.id = id
        self.base = base
        name = Phrase(en, fr)
        self.perks = perks
        lore = Phrase(loreEN, loreFR)
    }

    private static let weapons: [Unique] = [
        Unique("oathlight", "longsword", "Oathlight", "Lueur du Serment",
               [.on(.hurt, chance: 20, .mendAll(3)), .stat(.light, 20)],
               "It shines only for those who stay.", "Elle ne brille que pour ceux qui restent."),
        Unique("goldenFang", "falchion", "Golden Fang", "Croc d'or",
               [.on(.kill, chance: 100, .gain(.might, seconds: 8, 25)), .stat(.gold, 30)],
               "Its last owner was buried with everything but this.", "On a enterré son maître avec tout, sauf elle."),
        Unique("lastWord", "rapier", "The Last Word", "Le Dernier Mot",
               [.on(.dodge, chance: 100, .strike(.physical, 140)), .stat(.evasion, 6)],
               "Every argument ends the same way.", "Toutes les disputes finissent pareil."),
        Unique("sunforged", "sword", "Sunforged", "Forge-Soleil",
               [.imbue(.fire), .skillInflicts(.basic, .burn, seconds: 5, 22, chance: 100)],
               "Still warm. Always warm.", "Encore tiède. Toujours tiède."),
        Unique("grudge", "greataxe", "Grudge", "Rancune",
               [.desperate(.damage, 45), .stat(.leech, 4)],
               "It remembers every name carved into its haft.", "Elle se souvient de chaque nom gravé sur son manche."),
        Unique("moonsplitter", "waraxe", "Moonsplitter", "Fend-Lune",
               [.skillSpreads(.basic, 80)],
               "There used to be two moons.", "Avant, il y avait deux lunes."),
        Unique("whisperReap", "scythe", "Whisper of the Reaper", "Murmure du Faucheur",
               [.versus(.wounded, 45), .on(.kill, chance: 100, .quicken(4))],
               "You hear it after, never before.", "On l'entend après, jamais avant."),
        Unique("widowsKiss", "dagger", "Widow's Kiss", "Baiser de la Veuve",
               [.skillInflicts(.basic, .poison, seconds: 6, 20, chance: 100), .versus(.condition(.poison), 15)],
               "She asked him to dance. He said yes.", "Elle l'invita à danser. Il dit oui."),
        Unique("nightneedle", "stiletto", "Nightneedle", "Aiguille de Nuit",
               [.stat(.crit, 14), .on(.crit, chance: 25, .gain(.veil, seconds: 3, 30))],
               "It sews shut more than clothes.", "Elle ne recoud pas que des vêtements."),
        Unique("winterReach", "spear", "Winter's Reach", "Allonge de l'Hiver",
               [.imbue(.frost), .skillInflicts(.basic, .freeze, seconds: 1.2, 0, chance: 14)],
               "The cold arrives first.", "Le froid arrive en premier."),
        Unique("balanceKeeper", "quarterstaff", "Keeper of Balance", "Gardien de l'Équilibre",
               [.stat(.haste, 14), .on(.heal, chance: 100, .gainAll(.swift, seconds: 5, 12))],
               "Take one step. Give one back.", "Fais un pas. Rends-en un."),
        Unique("crownbreaker", "morningstar", "Crownbreaker", "Brise-Couronne",
               [.versus(.elites, 35)],
               "Three kings. One swing each.", "Trois rois. Un coup chacun."),
        Unique("undeadhunter", "mace", "Rest in Pieces", "Repos en morceaux",
               [.versus(.family(.undead), 60), .versus(.family(.spirit), 60), .stat(.healing, 12)],
               "They only die if you insist.", "Ils ne meurent que si on insiste."),
        Unique("thunderGavel", "hammer", "Thunder Gavel", "Maillet du Tonnerre",
               [.on(.crit, chance: 100, .inflict(.stun, seconds: 0.8, 0)), .stat(.storm, 25)],
               "Order! Order!", "Silence dans la salle !"),
        Unique("stormstring", "longbow", "Stormstring", "Corde d'Orage",
               [.imbue(.storm), .on(.crit, chance: 40, .strikeAll(.storm, 40))],
               "Pluck it and the sky answers.", "Pince-la et le ciel répond."),
        Unique("patientOne", "crossbow", "The Patient One", "La Patiente",
               [.versus(.healthy, 60), .stat(.critDamage, 25)],
               "It waited a century for this shot.", "Elle a attendu ce tir pendant un siècle."),
        Unique("sunbow", "shortbow", "Golden Hour", "L'Heure dorée",
               [.skillHaste(.second, 35), .stat(.light, 20)],
               "The light is best just before the end.", "La lumière est plus belle juste avant la fin."),
        Unique("emberheart", "staff", "Emberheart", "Cœur-de-Braise",
               [.skillPower(.ultimate, 35), .on(.kill, chance: 100, .inflictAll(.burn, seconds: 5, 18))],
               "Cut it and it bleeds sparks.", "Coupe-le, il saigne des étincelles."),
        Unique("serpentCrook", "crook", "Serpent Crook", "Crosse du Serpent",
               [.stat(.affliction, 45), .stat(.venom, 25)],
               "It only bites strangers.", "Elle ne mord que les inconnus."),
        Unique("voidScepter", "scepter", "Scepter of the Hollow King", "Sceptre du Roi creux",
               [.on(.ultimate, chance: 100, .gain(.might, seconds: 10, 45)), .stat(.shadow, 25)],
               "Heavy for something so empty.", "Lourd, pour quelque chose de si vide."),
    ]

    private static let wear: [Unique] = [
        Unique("dragonMask", "hornedHelm", "Dragon's Countenance", "Visage du Dragon",
               [.stat(.toughness, 8), .on(.hurt, chance: 15, .strikeAll(.fire, 60))],
               "It is rude to stare back.", "Il est impoli de le fixer."),
        Unique("wingedHelm", "helm", "Herald's Helm", "Heaume du Héraut",
               [.aura(.damage, 7), .stat(.haste, 6)],
               "Victory likes to be announced.", "La victoire aime être annoncée."),
        Unique("alchemistHood", "hood", "Alchemist's Hood", "Capuche de l'Alchimiste",
               [.flasks(1), .flaskPower(35)],
               "Do not sniff the lining.", "Ne pas renifler la doublure."),
        Unique("councilHat", "hat", "Hat of the Ninth Seat", "Chapeau du Neuvième Siège",
               [.skillHaste(.first, 20), .skillHaste(.second, 20)],
               "The council had eight members.", "Le conseil comptait huit membres."),
        Unique("bonecrown", "circlet", "Crown of Small Bones", "Couronne de petits os",
               [.secondWind(50), .stat(.shadow, 15)],
               "Count them. Count them again.", "Compte-les. Recompte-les."),
        Unique("starplate", "plate", "Plate of the Fallen Star", "Harnois de l'Étoile tombée",
               [.stat(.armor, 40), .stat(.ward, 40)],
               "The crater is still smoking.", "Le cratère fume encore."),
        Unique("salamanderMail", "scalemail", "Salamander Hide", "Peau de Salamandre",
               [.stat(.regen, 4), .desperate(.regen, 6)],
               "It grows back. So will you.", "Elle repousse. Toi aussi."),
        Unique("starlitCoat", "coat", "Starlit Coat", "Manteau étoilé",
               [.stat(.evasion, 9), .on(.dodge, chance: 35, .gainAll(.veil, seconds: 3, 12))],
               "The constellations are wrong.", "Les constellations sont fausses."),
        Unique("jesterJerkin", "jerkin", "Fool's Motley", "Habit du Fou",
               [.stat(.luck, 25), .stat(.gold, 25)],
               "He who laughs last found more gold.", "Rira bien qui trouvera le plus d'or."),
        Unique("robeOfNight", "robe", "Robe of Quiet Nights", "Robe des Nuits calmes",
               [.on(.start, chance: 100, .shieldAll(10)), .stat(.ward, 25)],
               "Nothing howls near it.", "Rien ne hurle à proximité."),
        Unique("cloudVestment", "vestment", "Vestment of Clouds", "Tunique des Nuages",
               [.stat(.healing, 25), .on(.heal, chance: 25, .mendAll(3))],
               "It weighs less than nothing.", "Elle pèse moins que rien."),
        Unique("warGauntlets", "gauntlets", "Hands of the Siege", "Mains du Siège",
               [.stat(.power, 14), .skillInflicts(.basic, .sunder, seconds: 5, 25, chance: 100)],
               "The gate held. The hinges did not.", "La porte a tenu. Pas les gonds."),
        Unique("fencerGloves", "leatherGloves", "Fencer's Lie", "Mensonge d'escrimeur",
               [.stat(.crit, 10), .stat(.haste, 8)],
               "I am not left-handed.", "Je ne suis pas gaucher."),
        Unique("assassinBoots", "leatherBoots", "Boots of No Sound", "Bottes sans bruit",
               [.on(.start, chance: 100, .gain(.veil, seconds: 8, 35)), .trapSense(50)],
               "They were loud once. They learned.", "Elles étaient bruyantes. Elles ont appris."),
    ]

    private static let charms: [Unique] = [
        Unique("sunMedallion", "amulet", "Medallion of the First Sun", "Médaillon du Premier Soleil",
               [.aura(.health, 8), .aura(.regen, 1)],
               "It was day before there was a sky.", "Il faisait jour avant qu'il y ait un ciel."),
        Unique("bloodlustChain", "amulet", "Chain of Bloodlust", "Chaîne de Soif",
               [.stat(.leech, 6), .on(.kill, chance: 100, .gain(.swift, seconds: 6, 25))],
               "It tightens when you rest.", "Elle se resserre quand on se repose."),
        Unique("vitalityHeart", "talisman", "Heart of the Mountain", "Cœur de la Montagne",
               [.stat(.health, 18), .stat(.toughness, 5)],
               "It beats once a year.", "Il bat une fois par an."),
        Unique("shadowRing", "ring", "Ring Nobody Wears", "L'Anneau de Personne",
               [.stat(.evasion, 8), .stat(.critDamage, 30)],
               "You have already forgotten it.", "Tu l'as déjà oublié."),
        Unique("gamblerRing", "ring", "Gambler's Ruin", "Ruine du Joueur",
               [.stat(.luck, 30), .stat(.toughness, -4)],
               "One more room. Just one more.", "Encore une salle. Juste une."),
        Unique("windsTalisman", "talisman", "Four Winds", "Quatre Vents",
               [.aura(.haste, 6), .stat(.evasion, 5)],
               "They agree on nothing but you.", "Ils ne sont d'accord que sur toi."),
    ]
}

/// Four pieces made to be worn together, each weight of armor having its own sets.
struct GearSet: Sendable, Equatable, Identifiable {
    let id: String
    let name: Phrase
    /// The French complement of a piece's name: "Heaume du Rempart englouti".
    let of: String
    let weight: ArmorWeight
    /// With two pieces, then with all four.
    let two: [Perk]
    let four: [Perk]

    static let slots: [Slot] = [.helm, .armor, .gloves, .boots]

    static let byID: [String: GearSet] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    static let all: [GearSet] = [
        GearSet(id: "sunkenBulwark", name: Phrase("Sunken Bulwark", "Rempart englouti"), of: "du Rempart englouti", weight: .heavy,
                two: [.stat(.armor, 20), .stat(.ward, 20)],
                four: [.on(.hurt, chance: 20, .shieldAll(4)), .aura(.toughness, 5)]),
        GearSet(id: "redOath", name: Phrase("Red Oath", "Serment rouge"), of: "du Serment rouge", weight: .heavy,
                two: [.stat(.leech, 5), .stat(.physical, 12)],
                four: [.desperate(.damage, 35), .on(.kill, chance: 100, .mend(10))]),
        GearSet(id: "runebound", name: Phrase("Runebound", "Pacte des runes"), of: "du Pacte des runes", weight: .heavy,
                two: [.stat(.thorns, 25), .stat(.shielding, 15)],
                four: [.on(.hurt, chance: 25, .strikeAll(.storm, 45)), .stat(.health, 12)]),
        GearSet(id: "viperKiss", name: Phrase("Viper's Kiss", "Baiser de la Vipère"), of: "de la Vipère", weight: .medium,
                two: [.stat(.affliction, 25), .stat(.crit, 5)],
                four: [.skillInflicts(.basic, .poison, seconds: 5, 15, chance: 100), .versus(.condition(.poison), 18)]),
        GearSet(id: "wildHunt", name: Phrase("Wild Hunt", "Chasse sauvage"), of: "de la Chasse sauvage", weight: .medium,
                two: [.stat(.haste, 8), .stat(.physical, 10)],
                four: [.on(.kill, chance: 100, .gainAll(.swift, seconds: 5, 20)), .versus(.elites, 20)]),
        GearSet(id: "quietStep", name: Phrase("Quiet Step", "Pas feutré"), of: "du Pas feutré", weight: .medium,
                two: [.stat(.evasion, 7), .stat(.critDamage, 20)],
                four: [.on(.dodge, chance: 100, .strike(.shadow, 90)), .desperate(.evasion, 20)]),
        GearSet(id: "ashenChoir", name: Phrase("Ashen Choir", "Chœur de cendre"), of: "du Chœur de cendre", weight: .light,
                two: [.stat(.fire, 18), .stat(.affliction, 15)],
                four: [.on(.ultimate, chance: 100, .inflictAll(.burn, seconds: 8, 30)), .versus(.condition(.burn), 15)]),
        GearSet(id: "deepWinter", name: Phrase("Deep Winter", "Hiver profond"), of: "de l'Hiver profond", weight: .light,
                two: [.stat(.frost, 18), .stat(.ward, 15)],
                four: [.on(.crit, chance: 25, .inflict(.freeze, seconds: 1.5, 0)), .versus(.condition(.chill), 18)]),
        GearSet(id: "dawnVigil", name: Phrase("Dawn Vigil", "Veille de l'aube"), of: "de la Veille", weight: .light,
                two: [.stat(.healing, 15), .stat(.health, 8)],
                four: [.on(.heal, chance: 40, .mendAll(3)), .on(.allyFalls, chance: 100, .mendAll(15))]),
        GearSet(id: "hollowCourt", name: Phrase("Hollow Court", "Cour creuse"), of: "de la Cour creuse", weight: .light,
                two: [.stat(.shadow, 18), .stat(.leech, 3)],
                four: [.on(.kill, chance: 100, .strikeAll(.shadow, 55)), .skillHaste(.ultimate, 20)]),
        GearSet(id: "thunderhead", name: Phrase("Thunderhead", "Front d'orage"), of: "du Front d'orage", weight: .light,
                two: [.stat(.storm, 18), .stat(.haste, 5)],
                four: [.on(.crit, chance: 35, .strikeAll(.storm, 30)), .skillInflicts(.basic, .shock, seconds: 4, 12, chance: 100)]),
    ]
}
