import Foundation

/// A treasure the whole company profits from. Finding one again makes it stronger, without end.
struct Relic: Sendable, Equatable, Identifiable {
    let id: String
    let name: Phrase
    let rarity: Rarity
    let perks: [Perk]
    let lore: Phrase

    var icon: String { "relic/\(id)" }

    /// What its perks are multiplied by at this rank.
    static func factor(rank: Int) -> Double { rank <= 1 ? 1 : pow(Double(rank), 0.55) }

    /// Copies to find from one rank to the next.
    static func copies(from rank: Int) -> Int { max(1, (rank + 1) / 2) }

    func perks(rank: Int) -> [Perk] { perks.map { $0.scaled(Relic.factor(rank: rank)) } }

    static let byID: [String: Relic] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    private init(_ id: String, _ rarity: Rarity, _ en: String, _ fr: String, _ perks: [Perk], _ loreEN: String, _ loreFR: String) {
        self.id = id
        self.rarity = rarity
        name = Phrase(en, fr)
        self.perks = perks
        lore = Phrase(loreEN, loreFR)
    }

    static let all: [Relic] = [
        Relic("oldLantern", .fine, "Old Lantern", "Vieille Lanterne", [.aura(.health, 8)],
              "The first one. It never went out.", "La première. Elle ne s'est jamais éteinte."),
        Relic("whetstone", .fine, "Marbled Whetstone", "Pierre à aiguiser veinée", [.aura(.power, 7)],
              "Worn down by a thousand careful hands.", "Usée par mille mains soigneuses."),
        Relic("mirrorShard", .fine, "Hand Mirror", "Miroir à main", [.aura(.ward, 15)],
              "Your reflection blinks a little late.", "Ton reflet cligne un peu en retard."),
        Relic("stoneTablet", .fine, "Blank Tablet", "Tablette vierge", [.aura(.armor, 15)],
              "Whatever was written here is still true.", "Ce qui était écrit là reste vrai."),
        Relic("featherFan", .fine, "Feather Fan", "Éventail de plumes", [.aura(.haste, 4)],
              "One flick and you are somewhere else.", "Un geste et te voilà ailleurs."),
        Relic("magpieCoin", .fine, "Magpie's Hoard", "Magot de la Pie", [.stat(.gold, 25)],
              "It is all here. Even the button.", "Tout y est. Même le bouton."),
        Relic("fieldManual", .fine, "Field Manual", "Manuel de campagne", [.stat(.insight, 15)],
              "Chapter one: do not die.", "Chapitre un : ne pas mourir."),
        Relic("wornMap", .fine, "Nobody's Map", "Carte de personne", [.trapSense(30), .recovery(3)],
              "It shows where you should have turned.", "Elle montre où il fallait tourner."),
        Relic("ironRune", .rare, "Iron Rune", "Rune de fer", [.aura(.physical, 14)],
              "It hums when steel is drawn.", "Elle fredonne quand on dégaine."),
        Relic("emberRune", .rare, "Ember Rune", "Rune de braise", [.aura(.fire, 18)],
              "Do not keep it in a wooden box.", "À ne pas ranger dans une boîte en bois."),
        Relic("frostRune", .rare, "Frost Rune", "Rune de givre", [.aura(.frost, 18)],
              "The frost spells a name. Not yours.", "Le givre écrit un nom. Pas le tien."),
        Relic("stormRune", .rare, "Storm Rune", "Rune d'orage", [.aura(.storm, 18)],
              "It ticks. It is not a clock.", "Elle fait tic-tac. Ce n'est pas une horloge."),
        Relic("venomRune", .rare, "Bog Rune", "Rune des marais", [.aura(.venom, 14), .aura(.affliction, 14)],
              "It was green before it was a stone.", "Elle était verte avant d'être une pierre."),
        Relic("shadowRune", .rare, "Dusk Rune", "Rune du crépuscule", [.aura(.shadow, 18)],
              "Darker when you look straight at it.", "Plus sombre quand on la regarde en face."),
        Relic("sunRune", .rare, "Dawn Rune", "Rune de l'aube", [.aura(.light, 14), .aura(.healing, 8)],
              "It points east, wherever east is.", "Elle indique l'est, où qu'il soit."),
        Relic("crystalBall", .rare, "Clouded Crystal", "Cristal voilé", [.aura(.crit, 4)],
              "It shows the second after the blow.", "Il montre la seconde d'après le coup."),
        Relic("boneLantern", .rare, "Skull Lantern", "Lanterne-crâne", [.on(.kill, chance: 100, .mend(4))],
              "It smiles more after a fight.", "Elle sourit davantage après un combat."),
        Relic("warHorn", .rare, "Horn of the Last Charge", "Cor de la dernière charge", [.on(.start, chance: 100, .gain(.might, seconds: 8, 20))],
              "The echo comes from in front of you.", "L'écho vient de devant toi."),
        Relic("bloodPhial", .rare, "Phial of Old Blood", "Fiole de vieux sang", [.aura(.leech, 2.5)],
              "Warm, for something that old.", "Tiède, pour quelque chose d'aussi vieux."),
        Relic("sealedDeck", .rare, "Marked Deck", "Jeu marqué", [.stat(.luck, 18)],
              "Fifty-three cards.", "Cinquante-trois cartes."),
        Relic("turtleIdol", .epic, "Patient Idol", "Idole patiente", [.aura(.toughness, 6)],
              "It has outlived every hurry.", "Elle a survécu à toutes les hâtes."),
        Relic("royalJelly", .epic, "Queen's Jar", "Pot de la Reine", [.flasks(1), .flaskPower(20)],
              "Guarded by forty thousand stings.", "Gardé par quarante mille dards."),
        Relic("hourglassHeart", .epic, "Borrowed Hour", "Heure empruntée", [.skillHaste(.ultimate, 14)],
              "You will have to give it back.", "Il faudra la rendre."),
        Relic("thornBriar", .epic, "Crown of Briars", "Couronne de ronces", [.aura(.thorns, 20)],
              "It blooms when someone regrets.", "Elle fleurit quand quelqu'un regrette."),
        Relic("giantTooth", .epic, "Giant's Tooth", "Dent de géant", [.versus(.bosses, 18)],
              "The giant is looking for it.", "Le géant la cherche."),
        Relic("guardianSeal", .epic, "Guardian's Seal", "Sceau du gardien", [.on(.start, chance: 100, .shield(12))],
              "Break it only once. It mends.", "Ne le brise qu'une fois. Il se répare."),
        Relic("frozenTear", .epic, "Frozen Tear", "Larme gelée", [.foes(.haste, -6)],
              "Time slows down out of respect.", "Le temps ralentit, par respect."),
        Relic("cursedIdol", .epic, "Idol of Envy", "Idole de l'Envie", [.foes(.power, -5)],
              "It wants what they have.", "Elle veut ce qu'ils ont."),
        Relic("phoenixFeather", .legendary, "Phoenix Feather", "Plume de phénix", [.secondWind(25)],
              "Fire is just a way of coming back.", "Le feu n'est qu'une façon de revenir."),
        Relic("starCompass", .legendary, "Star Compass", "Boussole stellaire", [.stat(.luck, 22), .stat(.insight, 15), .stat(.gold, 15)],
              "It points at what you are missing.", "Elle indique ce qui te manque."),
        Relic("worldSeed", .legendary, "Seed of the World", "Graine du monde", [.aura(.regen, 2), .recovery(8)],
              "Plant it and walk away quickly.", "Plante-la et pars vite."),
        Relic("orbOfRuin", .legendary, "Orb of Ruin", "Orbe de ruine", [.aura(.damage, 14)],
              "It is not a gift. Nobody gave it.", "Ce n'est pas un cadeau. Personne ne l'a donné."),
        Relic("giantsBelt", .legendary, "Unfinished Crown", "Couronne inachevée", [.aura(.critDamage, 30), .aura(.crit, 3)],
              "The king died one jewel too soon.", "Le roi est mort à un joyau près."),
        Relic("voidEye", .legendary, "Eye of the Deep", "Œil des profondeurs", [.foes(.armor, -15), .foes(.ward, -15)],
              "It sees where they are soft.", "Il voit où ils sont tendres."),
    ]
}
