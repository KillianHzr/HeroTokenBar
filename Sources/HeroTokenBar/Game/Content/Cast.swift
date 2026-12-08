import Foundation

/// Someone the lantern can call: a face, a trade, a temper. There is only one of each.
struct Figure: Sendable, Identifiable, Equatable {
    let id: String
    let name: Phrase
    let title: Phrase
    /// What they say when they arrive.
    let line: Phrase
    let heroClass: HeroClass
    let rarity: Rarity
    let origin: Origin
    /// Traits they share with others.
    let traits: [String]
    /// What only they can do: legendary and mythic heroes have one.
    let signature: Signature?

    struct Signature: Sendable, Equatable {
        let name: Phrase
        let perks: [Perk]
    }

    var art: String { "hero/\(id)" }
    var traitData: [Trait] { traits.compactMap { Trait.byID[$0] } }
}

/// Everyone who may answer: six of each trade, two rare, two epic, one legendary, one mythic.
enum Cast {
    static let all: [Figure] = front + back
    static let byID: [String: Figure] = Dictionary(uniqueKeysWithValues: (all + nobodies).map { ($0.id, $0) })
    static let rarities: [Rarity] = [.rare, .epic, .legendary, .mythic]

    static func of(_ rarity: Rarity) -> [Figure] { all.filter { $0.rarity == rarity } }
    static func of(_ heroClass: HeroClass) -> [Figure] { all.filter { $0.heroClass == heroClass } }

    /// Someone of that trade with nothing of their own: what the others are measured against. Never answers.
    static func nobody(_ heroClass: HeroClass) -> Figure { byID["nobody.\(heroClass.rawValue)"]! }

    private static let nobodies = HeroClass.allCases.map { who("nobody.\($0.rawValue)", "Nobody/Personne", "of Nowhere", "de Nulle Part", $0, .rare, .free, [], "...", "...") }

    /// "English/Français", or one name for both.
    private static func spoken(_ name: String) -> Phrase {
        let both = name.split(separator: "/").map(String.init)
        return Phrase(both[0], both.last!)
    }

    private static func who(_ id: String, _ name: String, _ titleEN: String, _ titleFR: String, _ heroClass: HeroClass, _ rarity: Rarity, _ origin: Origin,
                            _ traits: [String], _ lineEN: String, _ lineFR: String) -> Figure {
        Figure(id: id, name: spoken(name), title: Phrase(titleEN, titleFR), line: Phrase(lineEN, lineFR), heroClass: heroClass, rarity: rarity, origin: origin,
               traits: traits, signature: nil)
    }

    private static func star(_ id: String, _ name: String, _ titleEN: String, _ titleFR: String, _ heroClass: HeroClass, _ rarity: Rarity, _ origin: Origin,
                             _ traits: [String], _ signEN: String, _ signFR: String, _ perks: [Perk], _ lineEN: String, _ lineFR: String) -> Figure {
        Figure(id: id, name: spoken(name), title: Phrase(titleEN, titleFR), line: Phrase(lineEN, lineFR), heroClass: heroClass, rarity: rarity, origin: origin,
               traits: traits, signature: Figure.Signature(name: Phrase(signEN, signFR), perks: perks))
    }

    private static let front: [Figure] = [
        // Wardens
        who("pell", "Pell", "the Borrowed Shield", "Bouclier d'emprunt", .warden, .rare, .crown, ["stubborn"],
            "I will give it back when I am done.", "Je le rendrai quand j'aurai fini."),
        who("odwin", "Odwin", "First Through the Door", "Toujours devant", .warden, .rare, .free, ["sturdy"],
            "Somebody has to.", "Il faut bien quelqu'un."),
        who("haldane", "Haldane", "the White Gate", "la Porte blanche", .warden, .epic, .winter, ["leatherneck", "protector"],
            "Stand behind me. Closer.", "Derrière moi. Plus près."),
        who("corvane", "Corvane", "the Silver Mane", "Crinière d'argent", .warden, .epic, .crown, ["giantSlayer", "unkillable"],
            "Nine arenas. Nine exits.", "Neuf arènes. Neuf sorties."),
        star("aurelienne", "Aurelienne/Aurélienne", "Wall of the Dawn", "Rempart de l'aube", .warden, .legendary, .crown, ["sturdy", "protector"],
             "Nobody Dies Before Noon", "Personne ne meurt avant midi", [.on(.start, chance: 100, .shieldAll(9)), .aura(.toughness, 4)],
             "The sun holds a line too.", "Le soleil aussi tient la ligne."),
        star("thessarak", "Thessarak", "the Mountain's Last Word", "Dernier Mot de la montagne", .warden, .mythic, .wilds, ["colossus", "spiteful"],
             "Avalanche, Politely", "Avalanche, poliment", [.secondWind(50), .on(.hurt, chance: 30, .strikeAll(.frost, 55)), .aura(.health, 10)],
             "I was a cliff. I learned to walk.", "J'étais une falaise. J'ai appris à marcher."),
        // Runesmiths
        who("dorrin", "Dorrin", "Soot and Prayer", "Suie et Prière", .runesmith, .rare, .crown, ["tinkerer"],
            "It is not broken. It is unfinished.", "Ce n'est pas cassé. C'est pas fini."),
        who("ferrule", "Ferrule", "the Ring of Rivets", "l'Anneau de rivets", .runesmith, .rare, .free, ["leatherneck"],
            "One clank for yes.", "Un coup de métal pour oui."),
        who("orsimund", "Orsimund", "of the Blue Coal", "de la Braise bleue", .runesmith, .epic, .sands, ["bitter", "lanternKeeper"],
            "This fire never went out. Neither did I.", "Ce feu ne s'est jamais éteint. Moi non plus."),
        who("kelda", "Kelda", "Thunder in Both Hands", "Tonnerre à deux mains", .runesmith, .epic, .free, ["strong", "colossus"],
            "Hold this. No, do not.", "Tiens ça. Non, surtout pas."),
        star("quern", "Quern", "the Slow Verdict", "le Lent Verdict", .runesmith, .legendary, .moonless, ["skeptic", "leader"],
             "Case Closed", "Affaire classée", [.versus(.bosses, 22), .on(.ultimate, chance: 100, .inflictAll(.sunder, seconds: 8, 25))],
             "I have read your case. It is short.", "J'ai lu ton dossier. Il est court."),
        star("ninefold", "Ninefold/Neuf-Sceaux", "the Armor That Stayed", "l'Armure qui est restée", .runesmith, .mythic, .crown, ["colossus", "leatherneck"],
             "Nobody Inside", "Personne à l'intérieur", [.stat(.thorns, 40), .on(.hurt, chance: 35, .shield(8)), .aura(.armor, 18), .aura(.ward, 18)],
             "My wearer left. I did not.", "Mon porteur est parti. Pas moi."),
        // Reavers
        who("skara", "Skara", "Red at the Edges", "Fil rouge", .reaver, .rare, .wilds, ["bitter"],
            "Aim? I just start.", "Viser ? Je commence, c'est tout."),
        who("brannok", "Brannok", "Two Bad Moods", "Deux Mauvaises Humeurs", .reaver, .rare, .free, ["cruel"],
            "This is me calm.", "Là, je suis calme."),
        who("ulvhild", "Ulvhild", "Winter Under the Skin", "l'Hiver sous la peau", .reaver, .epic, .winter, ["quick", "vampiric"],
            "The wolf eats first.", "Le loup mange en premier."),
        who("tetsugo", "Tetsugo", "of a Hundred Debts", "aux Cent Dettes", .reaver, .epic, .road, ["finisher", "colossus"],
            "Paid. Paid. Paid.", "Payé. Payé. Payé."),
        star("baldrun", "Baldrun", "Mane of the Arena", "Crinière de l'arène", .reaver, .legendary, .wilds, ["strong", "unkillable"],
             "The Crowd Wants More", "La foule en redemande", [.on(.kill, chance: 100, .gain(.might, seconds: 10, 30)), .on(.kill, chance: 100, .mend(14))],
             "I do not tame beasts. We agreed.", "Je ne dompte pas les bêtes. On s'est mis d'accord."),
        star("ignarok", "Ignarok", "the Fist That Woke the Volcano", "le Poing qui réveilla le volcan", .reaver, .mythic, .sands, ["strong", "vampiric"],
             "Knock Knock", "Toc, toc", [.imbue(.fire), .stat(.fire, 30), .desperate(.damage, 60), .skillSpreads(.first, 70)],
             "I only knocked once.", "Je n'ai frappé qu'une fois."),
        // Shadowblades
        who("nix", "Nix", "Twice Before Breakfast", "Deux fois avant midi", .shadowblade, .rare, .free, ["quick"],
            "You felt that one? You missed the first.", "T'as senti celle-là ? T'as raté la première."),
        who("marisol", "Marisol", "a Shipload of Trouble", "des Ennuis par tonneaux", .shadowblade, .rare, .free, ["greedy"],
            "I only steal what is loose.", "Je ne vole que ce qui dépasse."),
        who("hollis", "Hollis", "the Hat and the Rain", "le Chapeau et la Pluie", .shadowblade, .epic, .moonless, ["sharp", "mastermind"],
            "Look up. Everyone does, once.", "Lève les yeux. Tout le monde le fait, une fois."),
        who("velvet", "Velvet/Velours", "Last Dance of the Evening", "Dernière Danse du soir", .shadowblade, .epic, .moonless, ["nimble", "vampiric"],
            "May I have this dance? Too late.", "Vous dansez ? Trop tard."),
        star("sezhen", "Sezhen", "Six Cuts and a Silence", "Six Coupes et un silence", .shadowblade, .legendary, .road, ["quick", "mastermind"],
             "Count Them", "Compte-les", [.on(.crit, chance: 35, .strike(.shadow, 80)), .stat(.critDamage, 35)],
             "Count them. I will wait.", "Compte-les. J'attends."),
        star("kageroth", "Kageroth", "the Red Hour", "l'Heure rouge", .shadowblade, .mythic, .road, ["sharp", "fated"],
             "Already Struck", "Déjà frappé", [.versus(.healthy, 45), .on(.kill, chance: 100, .quicken(8)), .stat(.evasion, 10), .stat(.crit, 10)],
             "You have already been struck. Walk, and see.", "Tu es déjà touché. Marche, tu verras."),
        // Monks
        who("tavi", "Tavi", "Bare Feet, Bad Ideas", "Pieds nus, mauvaises idées", .monk, .rare, .wilds, ["nimble"],
            "Weapons are for people without elbows.", "Les armes, c'est pour ceux qui n'ont pas de coudes."),
        who("ruo", "Ruo", "the Tiger's Patience", "la Patience du tigre", .monk, .rare, .road, ["breather"],
            "Slow. Slow. Now.", "Doucement. Doucement. Là."),
        who("shiyun", "Shiyun", "the Sparrow's Kick", "le Pied du moineau", .monk, .epic, .road, ["quick", "leader"],
            "Small bird. Long leg.", "Petit oiseau. Longue jambe."),
        who("gan", "Gan", "Who Argues With Stones", "Qui discute avec les pierres", .monk, .epic, .road, ["stubborn", "prodigy"],
            "The stone agreed with me.", "La pierre était d'accord avec moi."),
        star("taikwei", "Taikwei", "of the Open Sky", "du Ciel ouvert", .monk, .legendary, .road, ["nimble", "fated"],
             "Never Touched the Ground", "Jamais touché terre", [.stat(.evasion, 12), .on(.dodge, chance: 60, .strike(.storm, 110))],
             "I fell once. I did not like it.", "Je suis tombé une fois. Ça ne m'a pas plu."),
        star("jinhou", "Jinhou", "Who Bowed to No One", "Qui ne salua personne", .monk, .mythic, .road, ["quick", "unkillable"],
             "Seventy-Two Tricks", "Soixante-douze tours", [.stat(.haste, 18), .on(.hurt, chance: 25, .gain(.swift, seconds: 5, 40)), .on(.crit, chance: 30, .strikeAll(.physical, 45)), .aura(.evasion, 4)],
             "Heaven asked me to leave. I kept the staff.", "Le ciel m'a demandé de partir. J'ai gardé le bâton."),
    ]

    private static let back: [Figure] = [
        // Rangers
        who("brin", "Brin", "Good Eye, Bad Map", "Bon Œil, mauvaise carte", .ranger, .rare, .wilds, ["paranoid"],
            "That way. Or the other.", "Par là. Ou l'autre."),
        who("rosalind", "Rosalind/Rosalinde", "String and Ember", "Corde et Braise", .ranger, .rare, .crown, ["openers"],
            "One breath, one arrow.", "Un souffle, une flèche."),
        who("isaure", "Isaure", "the Far Side of the Field", "l'Autre Bout du champ", .ranger, .epic, .crown, ["sharp", "dragonslayer"],
            "I can see your buttons from here.", "D'ici, je vois tes boutons."),
        who("vance", "Vance", "the Bow That Burns", "l'Arc qui brûle", .ranger, .epic, .free, ["finisher", "mastermind"],
            "Careful. It bites the archer too.", "Attention. Il mord aussi l'archer."),
        star("eiravel", "Eiravel", "Hooves on the First Snow", "Sabots sur la première neige", .ranger, .legendary, .winter, ["quick", "prodigy"],
             "The Forest Walks", "La forêt marche", [.skillInflicts(.basic, .chill, seconds: 4, 18, chance: 40), .versus(.condition(.chill), 24)],
             "The forest walks. I am how.", "La forêt marche. C'est grâce à moi."),
        star("solenne", "Solenne", "Arrow of the Last Sunset", "Flèche du dernier couchant", .ranger, .mythic, .sands, ["sharp", "fated"],
             "The Sun, From Here", "Le soleil, d'ici", [.imbue(.fire), .skillSpreads(.basic, 45), .stat(.fire, 25), .stat(.crit, 12)],
             "I shot the sun once. It came back politer.", "J'ai tiré sur le soleil. Il est revenu plus poli."),
        // Pyromancers
        who("cendra", "Cendra", "Both Sleeves on Fire", "Deux Manches en feu", .pyromancer, .rare, .sands, ["strong"],
            "It is supposed to do that.", "C'est normal que ça fasse ça."),
        who("kotaro", "Kotaro", "the Lamplighter", "l'Allumeur de réverbères", .pyromancer, .rare, .road, ["curious"],
            "They said one lamp. I heard one street.", "On m'a dit une lampe. J'ai compris une rue."),
        who("hibana", "Hibana", "Powder and Poetry", "Poudre et Poésie", .pyromancer, .epic, .road, ["cruel", "prodigy"],
            "Three lines. Then the bang.", "Trois vers. Puis le boum."),
        who("azkhar", "Azkhar", "Blood Like Lamp Oil", "le Sang comme de l'huile", .pyromancer, .epic, .free, ["bitter", "unkillable"],
            "I run warm.", "J'ai le sang chaud."),
        star("ombeline", "Ombeline", "the Hat of Nine Fires", "le Chapeau aux neuf feux", .pyromancer, .legendary, .moonless, ["cruel", "mastermind"],
             "Mind the Brim", "Attention au rebord", [.on(.kill, chance: 100, .strikeAll(.fire, 70)), .versus(.condition(.burn), 22)],
             "Mind the brim.", "Attention au rebord."),
        star("pyrrhane", "Pyrrhane", "Who Taught the Sun to Burn", "Qui apprit au soleil à brûler", .pyromancer, .mythic, .sands, ["strong", "prodigy"],
             "First Lesson", "Première leçon", [.stat(.fire, 45), .on(.start, chance: 100, .inflictAll(.burn, seconds: 10, 45)), .aura(.fire, 15), .skillHaste(.ultimate, 18)],
             "Be brief. You are made of paper.", "Sois bref. Tu es en papier."),
        // Frostweavers
        who("maren", "Maren", "a Candle for the Cold", "une Bougie pour le froid", .frostweaver, .rare, .winter, ["medic"],
            "Cold is just warmth being patient.", "Le froid, c'est de la chaleur patiente."),
        who("nerine", "Nerine/Nérine", "the Blue Hem", "l'Ourlet bleu", .frostweaver, .rare, .winter, ["skeptic"],
            "Mind the puddle. It minds you.", "Attention à la flaque. Elle t'observe."),
        who("huldrine", "Huldrine", "Wings of Thin Ice", "Ailes de glace fine", .frostweaver, .epic, .winter, ["nimble", "fated"],
            "Do not touch. You will stick.", "N'y touche pas. Ça colle."),
        who("rowan", "Rowan", "in the Last Bear's Coat", "au Manteau du dernier ours", .frostweaver, .epic, .wilds, ["sturdy", "lanternKeeper"],
            "He gave it to me. We were friends.", "Il me l'a donné. On était amis."),
        star("celandre", "Celandre/Célandre", "the Angel Under the Lake", "l'Ange sous le lac", .frostweaver, .legendary, .winter, ["skeptic", "protector"],
             "The Thaw Can Wait", "Le dégel attendra", [.on(.start, chance: 100, .inflictAll(.chill, seconds: 8, 30)), .aura(.ward, 14)],
             "I was waiting for the thaw. It can wait.", "J'attendais le dégel. Il attendra."),
        star("isgerd", "Isgerd", "the Winter That Kept Its Crown", "l'Hiver qui garda sa couronne", .frostweaver, .mythic, .winter, ["strong", "leader"],
             "Kneel or Fall", "À genoux ou à terre", [.foes(.haste, -12), .stat(.frost, 40), .on(.ultimate, chance: 100, .inflictAll(.freeze, seconds: 1.6, 0)), .versus(.condition(.chill), 25)],
             "Kneel, or fall. The snow accepts both.", "À genoux, ou à terre. La neige accepte les deux."),
        // Stormcallers
        who("nimbo", "Nimbo", "Small Cloud, Big Opinions", "Petit Nuage, grands avis", .stormcaller, .rare, .sands, ["lucky"],
            "It is raining. You are welcome.", "Il pleut. De rien."),
        who("cobalt", "Cobalt", "Two Orbs, No Plan", "Deux Orbes, aucun plan", .stormcaller, .rare, .free, ["quick"],
            "One is for hitting. I forget which.", "L'une sert à frapper. J'ai oublié laquelle."),
        who("thrum", "Thrum", "the Valley's Thunder", "le Tonnerre de la vallée", .stormcaller, .epic, .wilds, ["sturdy", "colossus"],
            "That was not thunder. That was me.", "Ce n'était pas le tonnerre. C'était moi."),
        who("philomene", "Philomene/Philomène", "Seven Rings Around Noon", "Sept Anneaux autour de midi", .stormcaller, .epic, .crown, ["sharp", "prodigy"],
            "The light bends. I ask nicely.", "La lumière plie. Je demande gentiment."),
        star("oraxis", "Oraxis", "the Mask That Speaks Storm", "le Masque qui parle l'orage", .stormcaller, .legendary, .wilds, ["cruel", "mastermind"],
             "The Mask Is Talking", "C'est le masque qui parle", [.on(.crit, chance: 40, .strikeAll(.storm, 40)), .stat(.storm, 20)],
             "The mask is talking. I just carry it.", "C'est le masque qui parle. Moi, je le porte."),
        star("azhurane", "Azhurane", "Tyrant of the Falling Sky", "Tyran du ciel qui tombe", .stormcaller, .mythic, .winter, ["quick", "leader"],
             "The Sky Is Yours. Catch.", "Le ciel est à toi. Attrape.", [.stat(.storm, 40), .versus(.condition(.shock), 35), .skillPower(.ultimate, 50), .aura(.haste, 6)],
             "Look up. Too late. Look down.", "Lève les yeux. Trop tard. Baisse-les."),
        // Clerics
        who("solivar", "Solivar", "Two Suns in Hand", "Deux Soleils en main", .cleric, .rare, .crown, ["medic"],
            "This may tingle.", "Ça peut picoter."),
        who("anselm", "Anselm/Anselme", "the Long Sermon", "le Long Sermon", .cleric, .rare, .crown, ["exmonk"],
            "Sit. It is only nine hours.", "Assieds-toi. Ça ne dure que neuf heures."),
        who("meriset", "Meriset/Mériset", "Water From the Stone Well", "l'Eau du puits de pierre", .cleric, .epic, .sands, ["thirsty", "lanternKeeper"],
            "Drink. Then complain.", "Bois. Tu te plaindras après."),
        who("volute", "Volute", "the Green Breath", "le Souffle vert", .cleric, .epic, .wilds, ["breather", "protector"],
            "Breathe in. That was my part.", "Inspire. Ça, c'était moi."),
        star("theodran", "Theodran/Théodran", "Twin Staves of Noon", "Deux Bâtons de midi", .cleric, .legendary, .crown, ["medic", "leader"],
             "One Heals, One Explains", "L'un soigne, l'autre explique", [.stat(.healing, 25), .on(.heal, chance: 35, .gain(.might, seconds: 6, 25)), .aura(.light, 12)],
             "One heals. One explains why.", "L'un soigne. L'autre explique pourquoi."),
        star("orphiel", "Orphiel", "the Choir Above the World", "le Chœur au-dessus du monde", .cleric, .mythic, .crown, ["skeptic", "lanternKeeper"],
             "Rise", "Lève-toi", [.on(.allyFalls, chance: 100, .mendAll(35)), .on(.start, chance: 100, .gainAll(.regen, seconds: 12, 30)), .stat(.healing, 40), .aura(.toughness, 5)],
             "Rise. I was not asking.", "Lève-toi. Ce n'était pas une question."),
        // Occultists
        who("murk", "Murk", "Green Candles, No Questions", "Bougies vertes, aucune question", .occultist, .rare, .moonless, ["gravedigger"],
            "I know someone. Dead, but helpful.", "Je connais quelqu'un. Mort, mais serviable."),
        who("garance", "Garance", "the Red Glass Ledger", "le Registre de verre rouge", .occultist, .rare, .moonless, ["thirsty"],
            "A drop. Two at most. Your arm, please.", "Une goutte. Deux au plus. Ton bras, s'il te plaît."),
        who("corvin", "Corvin", "House Calls After Midnight", "Visites après minuit", .occultist, .epic, .moonless, ["medic", "vampiric"],
            "The cure is worse. That is how you know.", "Le remède est pire. C'est à ça qu'on le reconnaît."),
        who("strix", "Strix", "of the Unlit Shelf", "du Rayon éteint", .occultist, .epic, .wilds, ["curious", "mastermind"],
            "Hush. The books are listening.", "Chut. Les livres écoutent."),
        star("morwenna", "Morwenna", "the Bell at the End", "le Glas", .occultist, .legendary, .moonless, ["cruel", "vampiric"],
             "It Tolls", "Il sonne", [.versus(.wounded, 40), .on(.kill, chance: 100, .mendAll(6))],
             "It tolls. Guess.", "Il sonne. Devine."),
        star("nyxathra", "Nyxathra", "Mother of the Hungry Halo", "Mère du halo affamé", .occultist, .mythic, .moonless, ["strong", "vampiric"],
             "The Halo Is Hungry", "Le halo a faim", [.stat(.shadow, 40), .stat(.affliction, 35), .on(.kill, chance: 100, .inflictAll(.decay, seconds: 8, 60)), .aura(.leech, 3)],
             "Be afraid, or do not. It eats both.", "Aie peur, ou pas. Il mange les deux."),
        // Bards
        who("lirelle", "Lirelle", "the Song That Follows", "la Chanson qui suit", .bard, .rare, .free, ["curious"],
            "You will hum it for a week.", "Tu vas la fredonner une semaine."),
        who("pip", "Pip", "Five Torches, Six Tries", "Cinq Torches, six essais", .bard, .rare, .wilds, ["lucky"],
            "The sixth one is for the crowd.", "La sixième, c'est pour le public."),
        who("clef", "Clef", "the Note That Walks", "la Note qui marche", .bard, .epic, .free, ["quick", "leader"],
            "Do. Re. Duck.", "Do. Ré. Baisse-toi."),
        who("zephine", "Zephine/Zéphine", "Queen of Loaded Dice", "Reine des dés pipés", .bard, .epic, .free, ["greedy", "fated"],
            "Heads, I win. Tails, again.", "Face, je gagne. Pile, on recommence."),
        star("meilin", "Meilin", "Dance of a Thousand Fans", "Danse des mille éventails", .bard, .legendary, .road, ["nimble", "leader"],
             "Applaud After", "Applaudis après", [.aura(.crit, 6), .aura(.critDamage, 18), .on(.ultimate, chance: 100, .gainAll(.swift, seconds: 8, 20))],
             "Applaud after. If you still have hands.", "Applaudis après. S'il te reste des mains."),
        star("anandara", "Anandara", "the First Chord", "le Premier Accord", .bard, .mythic, .sands, ["lucky", "leader"],
             "Everything Began With This", "Tout a commencé par là", [.aura(.damage, 12), .aura(.haste, 6), .on(.start, chance: 100, .gainAll(.might, seconds: 12, 20)), .skillHaste(.ultimate, 15)],
             "Listen. That silence was mine too.", "Écoute. Ce silence aussi était de moi."),
    ]
}
