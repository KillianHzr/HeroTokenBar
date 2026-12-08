import Foundation

/// The layers of the Delve, ten floors each, always in this order: the regions of the campaign's map.
enum Biome: String, Codable, CaseIterable, Sendable {
    case cellars, warrens, mines, drowned, catacombs, silk, forge, frozen, vaults, court, hoard, infernal, abyss

    struct Data: Sendable {
        let name: Phrase
        let line: Phrase
        /// What its traps are made of.
        let hazard: Element
        /// Ten kinds: five common, three less so, one rare, and one most guilds never see.
        let monsters: [Monster]
        let bosses: [Monster]
    }

    static let floors = 10

    var data: Data { Biome.table[self]! }
    var name: Phrase { data.name }

    private static let table: [Biome: Data] = [
        .cellars: cellarsData, .warrens: warrensData, .mines: minesData, .drowned: drownedData, .catacombs: catacombsData, .silk: silkData,
        .forge: forgeData, .frozen: frozenData, .vaults: vaultsData, .court: courtData, .hoard: hoardData, .infernal: infernalData, .abyss: abyssData,
    ]

    static func at(floor: Int) -> Biome { Waypoint(floor: floor).biome }

    private static func monster(_ id: String, _ en: String, _ fr: String, _ family: Family, _ archetype: Archetype, _ element: Element,
                                _ loreEN: String, _ loreFR: String, _ rarity: Rarity = .common) -> Monster {
        Monster(id: id, name: Phrase(en, fr), family: family, archetype: archetype, element: element, lore: Phrase(loreEN, loreFR), rarity: rarity)
    }

    private static func boss(_ id: String, _ en: String, _ fr: String, _ family: Family, _ element: Element, _ moves: [BossMove],
                             _ loreEN: String, _ loreFR: String) -> Monster {
        Monster(id: id, name: Phrase(en, fr), family: family, archetype: .giant, element: element, lore: Phrase(loreEN, loreFR), moves: moves)
    }

    private static let cellarsData = Data(
        name: Phrase("The Old Cellars", "Les Vieilles Caves"), line: Phrase("It started as a hole under an inn.", "Au début, c'était un trou sous une auberge."),
        hazard: .physical,
        monsters: [
            monster("cellarCat", "Cellar Cat", "Chat de cave", .beast, .skirmisher, .physical, "It was here first. It says so.", "Il était là avant. Il le dit."),
            monster("cheeseRat", "Cheese Rat", "Rat à fromage", .vermin, .swarm, .physical, "Where there is one, there is a pantry.", "Là où il y en a un, il y a un garde-manger."),
            monster("larderPig", "Larder Pig", "Cochon du cellier", .beast, .soldier, .physical, "Ate the lock first.", "A commencé par manger le cadenas."),
            monster("bottleThief", "Bottle Thief", "Voleur de bouteilles", .folk, .soldier, .physical, "That was the good year.", "C'était le bon millésime."),
            monster("barrelNewt", "Barrel Newt", "Triton des fûts", .vermin, .biter, .venom, "Vintage poison.", "Un poison millésimé."),
            monster("maskedButcher", "Masked Butcher", "Boucher masqué", .folk, .brute, .physical, "Here about the meat.", "Vient pour la viande.", .fine),
            monster("banditTortoise", "Bandit Tortoise", "Tortue bandit", .folk, .skirmisher, .physical, "Your purse, please. Take your time.", "Ta bourse, s'il te plaît. Prends ton temps.", .fine),
            monster("unshornThing", "Unshorn Thing", "Bête jamais tondue", .beast, .bulwark, .physical, "Somewhere in there is an animal.", "Quelque part là-dedans, il y a un animal.", .fine),
            monster("threeCousins", "The Three Cousins", "Les Trois Cousins", .vermin, .swarm, .physical, "They only want a carrot. And the farm.", "Ils veulent juste une carotte. Et la ferme.", .rare),
            monster("luckyStout", "Lucky Stout", "Stout la Chance", .folk, .brute, .light, "If you see him, it is already your lucky day.", "Si tu le vois, c'est déjà ton jour de chance.", .epic),
        ],
        bosses: [
            boss("landlord", "The Landlord", "Le Propriétaire", .beast, .physical, [.slam, .roar, .quake], "You are late. Three hundred years late.", "Vous êtes en retard. De trois cents ans."),
            boss("baronSnout", "Baron Snout", "Le Baron Groin", .beast, .physical, [.pounce, .frenzy, .storm], "Crowned himself with a ladle.", "S'est couronné d'une louche."),
        ])

    private static let warrensData = Data(
        name: Phrase("The Fungal Warrens", "Les Galeries fongiques"), line: Phrase("Something down here is breathing out.", "Quelque chose, ici, expire lentement."),
        hazard: .venom,
        monsters: [
            monster("walkingMandrake", "Walking Mandrake", "Mandragore en marche", .plant, .bulwark, .venom, "Do not pull it. It pulls back.", "Ne tire pas dessus. Elle tire aussi."),
            monster("sporeherd", "Sporeherd", "Berger de spores", .plant, .caster, .venom, "The flock is in your lungs.", "Le troupeau est dans tes poumons."),
            monster("notableCaterpillar", "Notable Caterpillar", "Chenille notable", .vermin, .biter, .venom, "It has plans for the wings.", "Elle a des projets pour ses ailes."),
            monster("caveHornet", "Cave Hornet", "Frelon des galeries", .vermin, .swarm, .venom, "The honey is worth it. There is no honey.", "Le miel en vaut la peine. Il n'y a pas de miel."),
            monster("loamMaw", "Loam Maw", "Gueule de terreau", .vermin, .soldier, .physical, "The ground blinked.", "Le sol a cligné de l'œil."),
            monster("mossManedBrute", "Moss-Maned Brute", "Brute à crinière de mousse", .beast, .brute, .physical, "Remembers your friend fondly.", "Garde un bon souvenir de ton ami.", .fine),
            monster("bogDoctor", "Bog Doctor", "Docteur des tourbes", .folk, .hexer, .shadow, "The treatment is mud.", "Le traitement, c'est la boue.", .fine),
            monster("leafMantis", "Leaf Mantis", "Mante-feuille", .plant, .archer, .physical, "Prays for you. Then begins.", "Prie pour toi. Puis commence.", .fine),
            monster("fanHare", "Fan Hare", "Lièvre à l'éventail", .beast, .skirmisher, .storm, "One wave, one gale.", "Un coup d'éventail, une tempête.", .rare),
            monster("paleKeeper", "The Pale Keeper", "Le Gardien blême", .spirit, .shaman, .light, "It counts the mushrooms. All of them.", "Il compte les champignons. Tous.", .epic),
        ],
        bosses: [
            boss("motherMoss", "Mother Moss", "Mère Mousse", .plant, .venom, [.storm, .pounce, .frenzy], "She grew over the last expedition.", "Elle a poussé sur la dernière expédition."),
            boss("oldRootbeard", "Old Rootbeard", "Vieux Barbe-Racine", .plant, .physical, [.quake, .mend, .breath], "He was here before the hole.", "Il était là avant le trou."),
        ])

    private static let minesData = Data(
        name: Phrase("The Hollow Mines", "Les Mines creuses"), line: Phrase("They dug for gold and found more digging.", "Ils cherchaient de l'or, ils ont trouvé à creuser."),
        hazard: .physical,
        monsters: [
            monster("hiredDigger", "Hired Digger", "Terrassier à gages", .folk, .soldier, .physical, "Paid by the hole.", "Payé au trou."),
            monster("powderEngine", "Powder Engine", "Machine à poudre", .construct, .caster, .fire, "Fire in the hole. And in the hallway.", "Feu dans le trou. Et dans le couloir."),
            monster("mineChaplain", "Mine Chaplain", "Aumônier des mines", .folk, .shaman, .light, "Blesses the tunnel. Then runs.", "Bénit la galerie. Puis court."),
            monster("oreHound", "Ore Hound", "Molosse de minerai", .elemental, .bulwark, .physical, "Sit. Stay. Sediment.", "Assis. Pas bouger. Sédiment."),
            monster("candleThief", "Candle Thief", "Voleur de chandelles", .folk, .skirmisher, .physical, "The dark suits them.", "Le noir leur va bien."),
            monster("foremanRock", "Foreman With a Rock", "Contremaître au rocher", .folk, .brute, .physical, "Motivation comes in one size.", "La motivation n'existe qu'en une taille.", .fine),
            monster("rubyGolem", "Ruby Golem", "Golem de rubis", .construct, .giant, .physical, "Worth a fortune. Try collecting.", "Vaut une fortune. Essaie de l'encaisser.", .fine),
            monster("runawayDynamo", "Runaway Dynamo", "Dynamo en fuite", .construct, .hexer, .storm, "Nobody knows who wound it.", "Personne ne sait qui l'a remontée.", .fine),
            monster("geodeCrab", "Geode Crab", "Crabe géode", .elemental, .bulwark, .frost, "Prettier inside. Do not check.", "Plus joli dedans. Ne vérifie pas.", .rare),
            monster("looseDiamond", "The Loose Diamond", "Le Diamant en vrac", .construct, .skirmisher, .light, "Eleven hundred carats and a grudge.", "Onze cents carats et une rancune.", .epic),
        ],
        bosses: [
            boss("captainAuger", "Captain Auger", "Capitaine Tarière", .construct, .physical, [.roar, .slam, .shield], "The mountain asked for a break.", "La montagne a demandé une pause."),
            boss("veinEater", "The Vein-Eater", "Le Mange-Filon", .beast, .physical, [.drain, .quake, .mend], "Bites the rock. The rock complains.", "Mord la roche. La roche se plaint."),
        ])

    private static let drownedData = Data(
        name: Phrase("The Drowned Halls", "Les Halls noyés"), line: Phrase("The tide came in and forgot to leave.", "La marée est entrée et a oublié de repartir."),
        hazard: .frost,
        monsters: [
            monster("pikeFacedGuard", "Pike-Faced Guard", "Garde à tête de brochet", .aquatic, .soldier, .physical, "Guards a door that washed away.", "Garde une porte emportée par les eaux."),
            monster("lanternKoi", "Lantern Koi", "Carpe-lanterne", .aquatic, .biter, .storm, "Follow the light. Do not follow the light.", "Suis la lumière. Ne suis pas la lumière."),
            monster("standingWave", "Standing Wave", "Vague debout", .elemental, .brute, .frost, "It broke once. It was not impressed.", "Elle s'est brisée une fois. Sans plus."),
            monster("chandelierJelly", "Chandelier Jelly", "Méduse-lustre", .aquatic, .archer, .venom, "Lovely over a dinner table.", "Très jolie au-dessus d'une table."),
            monster("drownedSoul", "Drowned Soul", "Âme noyée", .spirit, .skirmisher, .frost, "Still holding its breath.", "Retient encore son souffle."),
            monster("cisternNaga", "Cistern Naga", "Naga des citernes", .aquatic, .caster, .frost, "The water does what she says. Mostly.", "L'eau fait ce qu'elle dit. En gros.", .fine),
            monster("cisternSiren", "Cistern Siren", "Sirène des citernes", .aquatic, .hexer, .shadow, "The acoustics are excellent.", "L'acoustique est excellente.", .fine),
            monster("oldShellback", "Old Shellback", "Vieille Carapace", .aquatic, .bulwark, .physical, "Older than the building.", "Plus vieux que le bâtiment.", .fine),
            monster("carpPaladin", "Carp Paladin", "Paladin carpe", .aquatic, .bulwark, .light, "Sworn to the pond.", "A prêté serment à l'étang.", .rare),
            monster("dreamManta", "Dream Manta", "Raie des songes", .spirit, .caster, .storm, "Swims in what you were about to say.", "Nage dans ce que tu allais dire.", .epic),
        ],
        bosses: [
            boss("thingCistern", "The Thing in the Cistern", "La Chose de la citerne", .aquatic, .physical, [.storm, .drain, .roar], "The cistern is not deep. It is.", "La citerne n'est pas profonde. Elle, si."),
            boss("ysalineTideQueen", "Ysaline, Tide Queen", "Ysaline, reine des marées", .aquatic, .frost, [.breath, .freeze, .mend], "The moon asks her permission.", "La lune lui demande la permission."),
        ])

    private static let catacombsData = Data(
        name: Phrase("The Catacombs", "Les Catacombes"), line: Phrase("Everyone here was told to rest.", "On a dit à tout le monde, ici, de se reposer."),
        hazard: .shadow,
        monsters: [
            monster("boneSentry", "Bone Sentry", "Sentinelle d'os", .undead, .soldier, .physical, "Nobody told him the war ended.", "Personne ne lui a dit que la guerre était finie."),
            monster("ghoul", "Ghoul", "Goule", .undead, .biter, .venom, "Skipped dinner. Two centuries of them.", "A sauté le dîner. Deux siècles de dîners."),
            monster("pinkGuest", "Pink Guest", "Invité rose", .spirit, .skirmisher, .shadow, "Came for the wake. Stayed.", "Venu pour la veillée. Resté."),
            monster("chatterskull", "Chatterskull", "Crâne bavard", .undead, .swarm, .fire, "Has opinions about your stance.", "A un avis sur ta garde."),
            monster("gravekeeper", "Gravekeeper", "Fossoyeur", .folk, .shaman, .shadow, "Digs both ways.", "Creuse dans les deux sens."),
            monster("smoulderingHusk", "Smouldering Husk", "Carcasse fumante", .undead, .brute, .fire, "The pyre was cancelled halfway.", "Le bûcher a été annulé à moitié.", .fine),
            monster("ribGolem", "Rib Golem", "Golem de côtes", .undead, .bulwark, .shadow, "Made of everyone.", "Fait de tout le monde.", .fine),
            monster("paleCount", "Pale Count", "Comte pâle", .undead, .caster, .shadow, "Not a vampire. Stop asking.", "Pas un vampire. Arrête de demander.", .fine),
            monster("restlessGrave", "Restless Grave", "Tombe agitée", .undead, .bulwark, .shadow, "Here lies. Mostly elsewhere.", "Ci-gît. Le plus souvent ailleurs.", .rare),
            monster("thinOne", "The Thin One", "Le Mince", .undead, .brute, .shadow, "It has been standing there for a while.", "Il est là depuis un moment.", .epic),
        ],
        bosses: [
            boss("archivistMorvane", "Archivist Morvane", "Morvane, l'archiviste", .undead, .shadow, [.curse, .rain, .shield], "Your death is already filed.", "Votre mort est déjà classée."),
            boss("ossuaryWyrm", "The Ossuary Wyrm", "Le Ver de l'ossuaire", .undead, .shadow, [.breath, .slam, .drain], "Assembled from regrets and ribs.", "Assemblé de regrets et de côtes."),
        ])

    private static let silkData = Data(
        name: Phrase("The Silk Hollows", "Les Creux de soie"), line: Phrase("Every thread leads to someone.", "Chaque fil mène à quelqu'un."),
        hazard: .venom,
        monsters: [
            monster("widowNurse", "Widow Nurse", "Veuve infirmière", .vermin, .biter, .venom, "This will not hurt her a bit.", "Ça ne lui fera pas mal du tout."),
            monster("starScarab", "Star Scarab", "Scarabée étoilé", .vermin, .brute, .physical, "Carries a small sky. Will not share.", "Porte un petit ciel. Ne partage pas."),
            monster("flittingScarab", "Flitting Scarab", "Scarabée voltigeur", .vermin, .skirmisher, .venom, "Blink and it is on your hat.", "Cligne, et il est sur ton chapeau."),
            monster("dustMoth", "Dust Moth", "Phalène de poussière", .vermin, .shaman, .fire, "Loves lanterns. Yours especially.", "Adore les lanternes. La tienne surtout."),
            monster("vampireMidge", "Vampire Midge", "Moustique vampire", .vermin, .swarm, .physical, "One is nothing. There is never one.", "Un seul, ce n'est rien. Il n'y en a jamais un seul."),
            monster("orbWeaver", "Orb Weaver", "Tisseur d'orbes", .folk, .caster, .storm, "The web hums when you lie.", "La toile bourdonne quand tu mens.", .fine),
            monster("tarantella", "Tarantella", "Tarentelle", .folk, .hexer, .shadow, "Dance or be danced.", "Danse, ou sois dansé.", .fine),
            monster("onyxScorpion", "Onyx Scorpion", "Scorpion d'onyx", .vermin, .bulwark, .venom, "Polite at both ends but one.", "Poli des deux bouts, sauf un.", .fine),
            monster("royalScarab", "Royal Scarab", "Scarabée royal", .vermin, .bulwark, .light, "Buried with kings. Got bored.", "Enterré avec des rois. S'est ennuyé.", .rare),
            monster("thunderBeetle", "Thunder Beetle", "Scarabée-tonnerre", .vermin, .caster, .storm, "Count the seconds between its steps.", "Compte les secondes entre ses pas.", .epic),
        ],
        bosses: [
            boss("eclipseMoth", "The Eclipse Moth", "Le Papillon d'éclipse", .spirit, .shadow, [.curse, .storm, .drain], "It circles the last light. Yours.", "Il tourne autour de la dernière lumière. La tienne."),
            boss("broodmotherAnkhe", "Broodmother Ankhe", "Ankhe, mère des couvées", .vermin, .venom, [.pounce, .breath, .shield], "Every thread in this place is hers.", "Chaque fil, ici, est à elle."),
        ])

    private static let forgeData = Data(
        name: Phrase("The Ember Forges", "Les Forges de braise"), line: Phrase("The smiths left. The work did not stop.", "Les forgerons sont partis. Le travail, non."),
        hazard: .fire,
        monsters: [
            monster("salamanderSmith", "Salamander Smith", "Salamandre forgeronne", .elemental, .soldier, .fire, "Tests the blades on visitors.", "Teste les lames sur les visiteurs."),
            monster("kilnHog", "Kiln Hog", "Hérisson de four", .beast, .bulwark, .fire, "Do not pet. Do not baste.", "Ne pas caresser. Ne pas arroser."),
            monster("cinderHound", "Cinder Hound", "Molosse de cendre", .demon, .skirmisher, .fire, "Fetches. Never returns.", "Rapporte. Ne rend jamais."),
            monster("looseFlame", "Loose Flame", "Flamme en liberté", .elemental, .caster, .fire, "Somebody left the door open.", "Quelqu'un a laissé la porte ouverte."),
            monster("sparkLizard", "Spark Lizard", "Lézard d'étincelles", .elemental, .swarm, .fire, "Small fires add up.", "Les petits feux s'additionnent."),
            monster("slagDrake", "Slag Drake", "Drake de scories", .dragon, .biter, .fire, "What is left when a dragon cools.", "Ce qui reste quand un dragon refroidit.", .fine),
            monster("crucibleGolem", "Crucible Golem", "Golem de creuset", .construct, .brute, .fire, "Full. Very full.", "Plein. Très plein.", .fine),
            monster("emberMystic", "Ember Mystic", "Mystique de braise", .folk, .shaman, .fire, "Reads the future in your smoke.", "Lit l'avenir dans ta fumée.", .fine),
            monster("roseFlame", "Rose Flame", "Flamme rose", .elemental, .caster, .light, "It only burns on good days.", "Elle ne brûle que les bons jours.", .rare),
            monster("walkingEruption", "The Walking Eruption", "L'Éruption qui marche", .elemental, .giant, .fire, "The volcano went for a stroll.", "Le volcan est parti se promener.", .epic),
        ],
        bosses: [
            boss("forgemasterSurn", "Forgemaster Surn", "Surn, maître de forge", .elemental, .fire, [.slam, .rain, .shield], "Still looking for the right hammer.", "Cherche encore le bon marteau."),
            boss("lastPhoenix", "The Last Phoenix", "Le Dernier Phénix", .elemental, .fire, [.breath, .mend, .storm], "It is tired of coming back.", "Il en a assez de revenir."),
        ])

    private static let frozenData = Data(
        name: Phrase("The Frozen Deep", "Les Profondeurs gelées"), line: Phrase("Sound arrives late here.", "Ici, les sons arrivent en retard."),
        hazard: .frost,
        monsters: [
            monster("rimeYeti", "Rime Yeti", "Yéti de givre", .beast, .brute, .frost, "Hugs are free. Letting go is not.", "Les câlins sont gratuits. En sortir, non."),
            monster("winterWolf", "Winter Wolf", "Loup d'hiver", .beast, .skirmisher, .frost, "Its howl arrives after it does.", "Son hurlement arrive après lui."),
            monster("frostOwlet", "Frost Owlet", "Chouetton de givre", .beast, .swarm, .frost, "Who. Who. You.", "Hou. Hou. Toi."),
            monster("iceHunter", "Ice Hunter", "Chasseur de glace", .folk, .soldier, .frost, "Has been waiting since the last thaw.", "Attend depuis le dernier dégel."),
            monster("crystalBeetle", "Crystal Beetle", "Scarabée de cristal", .vermin, .bulwark, .frost, "Rings when struck. In tune.", "Tinte quand on le frappe. Juste."),
            monster("paleBear", "Pale Bear", "Ours pâle", .beast, .giant, .physical, "The snowdrift stood up.", "La congère s'est levée.", .fine),
            monster("northWind", "North Wind", "Vent du nord", .elemental, .caster, .frost, "It knows your name. It mispronounces it.", "Il connaît ton nom. Il le prononce mal.", .fine),
            monster("auroraSerpent", "Aurora Serpent", "Serpent d'aurore", .dragon, .hexer, .storm, "Beautiful. That is the trap.", "Magnifique. C'est le piège.", .fine),
            monster("sittingBear", "The Sitting Bear", "L'Ours assis", .beast, .bulwark, .physical, "Will not move. Wants fish.", "Ne bougera pas. Veut du poisson.", .rare),
            monster("stagFirstSnow", "Stag of the First Snow", "Cerf de la première neige", .spirit, .shaman, .light, "Where it walks, it has always been winter.", "Où il marche, ça a toujours été l'hiver.", .epic),
        ],
        bosses: [
            boss("hrimgarSlow", "Hrimgar the Slow", "Hrimgar le Lent", .elemental, .frost, [.slam, .freeze, .roar], "He began this blow last winter.", "Il a commencé ce coup l'hiver dernier."),
            boss("vaelWhiteSilence", "Vael, the White Silence", "Vael, le Silence blanc", .dragon, .frost, [.breath, .freeze, .rain], "Nobody ever heard it land.", "Personne ne l'a jamais entendu se poser."),
        ])

    private static let vaultsData = Data(
        name: Phrase("The Clockwork Vaults", "Les Voûtes mécaniques"), line: Phrase("It all still works. That is the problem.", "Tout marche encore. C'est bien le problème."),
        hazard: .storm,
        monsters: [
            monster("hollowGuard", "Hollow Guard", "Garde creux", .construct, .bulwark, .physical, "Nobody home. Still angry.", "Personne dedans. Fâché quand même."),
            monster("brassSentinel", "Brass Sentinel", "Sentinelle de laiton", .construct, .archer, .storm, "Your ticket has expired.", "Ton billet a expiré."),
            monster("strayCurrent", "Stray Current", "Courant vagabond", .elemental, .swarm, .storm, "Looking for the ground. You will do.", "Cherche la terre. Tu feras l'affaire."),
            monster("liveWire", "Live Wire", "Fil sous tension", .construct, .soldier, .storm, "Safety notice: see ash.", "Consigne de sécurité : voir cendres."),
            monster("maintenanceUnit", "Maintenance Unit", "Unité d'entretien", .construct, .shaman, .physical, "Repairs everything. You are not everything.", "Répare tout. Tu n'es pas tout."),
            monster("vaultGolem", "Vault Golem", "Golem des voûtes", .construct, .brute, .physical, "Opens for the right key. You are not it.", "S'ouvre avec la bonne clé. Ce n'est pas toi.", .fine),
            monster("spellPrism", "Spell Prism", "Prisme à sorts", .construct, .caster, .storm, "Three sides to every story. All of them hurt.", "Trois faces à chaque histoire. Toutes font mal.", .fine),
            monster("dancingBlades", "Dancing Blades", "Lames dansantes", .construct, .biter, .physical, "Nobody taught them to stop.", "Personne ne leur a appris à s'arrêter.", .fine),
            monster("prototypeWhite", "Prototype White", "Prototype blanc", .construct, .soldier, .light, "The only one that asked why.", "Le seul qui ait demandé pourquoi.", .rare),
            monster("committee", "The Committee", "Le Comité", .construct, .brute, .shadow, "Decided unanimously. Against you.", "A voté à l'unanimité. Contre toi.", .epic),
        ],
        bosses: [
            boss("engineNine", "Engine Nine", "Moteur Neuf", .construct, .storm, [.slam, .storm, .shield], "One to Eight were the safe ones.", "Les huit premiers étaient les plus sûrs."),
            boss("auditor", "The Auditor", "L'Auditeur", .construct, .physical, [.quake, .mark, .frenzy], "There is a discrepancy. It is you.", "Il y a un écart. C'est toi."),
        ])

    private static let courtData = Data(
        name: Phrase("The Twilight Court", "La Cour du crépuscule"), line: Phrase("You were expected. You are underdressed.", "On vous attendait. Votre tenue laisse à désirer."),
        hazard: .shadow,
        monsters: [
            monster("courtDuelist", "Court Duelist", "Duelliste de la cour", .folk, .soldier, .physical, "Bows first. It counts as a strike.", "Salue d'abord. Ça compte comme un coup."),
            monster("moonlitThrower", "Moonlit Thrower", "Lame au clair de lune", .folk, .archer, .physical, "Never misses. Never apologizes.", "Ne rate jamais. Ne s'excuse jamais."),
            monster("duskConfessor", "Dusk Confessor", "Confesseur du soir", .folk, .shaman, .shadow, "Forgives everyone but you.", "Pardonne à tout le monde sauf à toi."),
            monster("tracedGuard", "Traced Guard", "Garde en silhouette", .spirit, .bulwark, .shadow, "Somebody forgot to fill him in.", "On a oublié de le remplir."),
            monster("maskedGuest", "Masked Guest", "Invité masqué", .demon, .skirmisher, .shadow, "That was not the mask.", "Ce n'était pas le masque."),
            monster("mirrorMagister", "Mirror Magister", "Magister aux miroirs", .folk, .caster, .shadow, "Seven years, per spell.", "Sept ans, par sort.", .fine),
            monster("boredSphinx", "Bored Sphinx", "Sphinx blasé", .beast, .giant, .light, "Asks for the answer. Keeps the question.", "Demande la réponse. Garde la question.", .fine),
            monster("skullJuggler", "Skull Juggler", "Jongleur de crânes", .folk, .hexer, .fire, "Takes requests. And heads.", "Prend les demandes. Et les têtes.", .fine),
            monster("readerEndings", "Reader of Endings", "Liseuse de fins", .folk, .caster, .light, "Skipped to your last page.", "Est passée directement à ta dernière page.", .rare),
            monster("jugglerFates", "The Juggler of Fates", "La Jongleuse des sorts", .folk, .hexer, .storm, "One of those is yours.", "L'un d'eux est le tien.", .epic),
        ],
        bosses: [
            boss("queenMasks", "The Queen of Masks", "La Reine des masques", .folk, .shadow, [.curse, .mark, .rain], "Nobody has seen her face twice.", "Personne n'a vu son visage deux fois."),
            boss("graciousHost", "The Gracious Host", "L'Hôte courtois", .demon, .fire, [.drain, .storm, .mend], "Dinner is served. Please lie down.", "Le dîner est servi. Veuillez vous allonger."),
        ])

    private static let hoardData = Data(
        name: Phrase("The Dragon Hoard", "Le Trésor des dragons"), line: Phrase("Every coin here has been counted.", "Ici, chaque pièce a été comptée."),
        hazard: .fire,
        monsters: [
            monster("scaleGuard", "Scale Guard", "Garde d'écailles", .dragon, .soldier, .fire, "Stands on the third coin from the left.", "Se tient sur la troisième pièce à gauche."),
            monster("titheCollector", "Tithe Collector", "Percepteur de dîme", .dragon, .hexer, .shadow, "One tenth. Of you.", "Un dixième. De toi."),
            monster("dustWyvern", "Dust Wyvern", "Vouivre des poussières", .dragon, .skirmisher, .venom, "A dragon on a budget.", "Un dragon à petit budget."),
            monster("coilDrake", "Coil Drake", "Drake lové", .dragon, .biter, .venom, "Longer than it looks. It looks long.", "Plus long qu'il n'y paraît. Et il paraît long."),
            monster("basilisk", "Basilisk", "Basilic", .dragon, .bulwark, .physical, "Eye contact is discouraged.", "Contact visuel déconseillé."),
            monster("stormScale", "Storm Scale", "Écaille d'orage", .dragon, .caster, .storm, "Files complaints by lightning.", "Dépose ses plaintes par la foudre.", .fine),
            monster("mireDragon", "Mire Dragon", "Dragon de vase", .dragon, .giant, .venom, "Sleeps in it. Is it.", "Dort dedans. En est fait.", .fine),
            monster("quicksilverWyrm", "Quicksilver Wyrm", "Ver de vif-argent", .dragon, .shaman, .light, "Cannot be held. Many tried.", "Impossible à tenir. Beaucoup ont essayé.", .fine),
            monster("goodBoy", "The Good Boy", "Le Bon Chien", .dragon, .skirmisher, .light, "Half dog, half river. All good.", "Moitié chien, moitié rivière. Tout bon.", .rare),
            monster("sugarGlassDrake", "Sugar-Glass Drake", "Drake de sucre", .dragon, .caster, .frost, "Licked once. The scholar is missed.", "Léché une fois. On regrette l'érudit.", .epic),
        ],
        bosses: [
            boss("aurumvexCounted", "Aurumvex the Counted", "Aurumvex le Comptable", .dragon, .fire, [.breath, .slam, .rain], "Noticed one coin missing. Guess whose fault.", "A remarqué une pièce en moins. Devine la faute à qui."),
            boss("fiveOpinions", "Five Opinions", "Cinq Avis", .dragon, .venom, [.storm, .mend, .frenzy], "The heads agree on one thing.", "Les têtes sont d'accord sur un point."),
        ])

    private static let infernalData = Data(
        name: Phrase("The Infernal Gate", "La Porte infernale"), line: Phrase("It opens inward.", "Elle s'ouvre vers l'intérieur."),
        hazard: .fire,
        monsters: [
            monster("contractImp", "Contract Imp", "Diablotin à contrats", .demon, .swarm, .fire, "Sign here. And here. And there.", "Signe ici. Et là. Et là."),
            monster("redDevil", "Red Devil", "Diable rouge", .demon, .soldier, .fire, "The classic.", "Le classique."),
            monster("hellion", "Hellion", "Boutefeu", .demon, .caster, .fire, "Started it. All of it.", "C'est lui qui a commencé. Tout."),
            monster("hellwing", "Hellwing", "Aile d'enfer", .demon, .skirmisher, .shadow, "Flies on spite.", "Vole à la rancune."),
            monster("tormentor", "Tormentor", "Tourmenteur", .demon, .hexer, .shadow, "Loves the job. Hates Mondays.", "Aime son métier. Déteste les lundis."),
            monster("juniorReaper", "Junior Reaper", "Faucheur stagiaire", .demon, .brute, .shadow, "First week. Very motivated.", "Première semaine. Très motivé.", .fine),
            monster("knightVices", "Knight of Vices", "Chevalier des vices", .demon, .bulwark, .fire, "Swore every oath, in both senses.", "A juré, dans les deux sens.", .fine),
            monster("noonDemon", "Noon Demon", "Démon de midi", .demon, .shaman, .light, "Works during your lunch.", "Travaille pendant ton déjeuner.", .fine),
            monster("minstrelDamned", "Minstrel of the Damned", "Ménestrel des damnés", .demon, .hexer, .fire, "Only knows one song. It is on fire.", "Ne connaît qu'une chanson. Elle est en feu.", .rare),
            monster("riderWithoutWar", "Rider Without a War", "Cavalier sans guerre", .demon, .giant, .shadow, "Brought his own.", "A apporté la sienne.", .epic),
        ],
        bosses: [
            boss("gatekeeper", "The Gatekeeper", "Le Portier", .demon, .fire, [.slam, .breath, .roar], "Nobody leaves. Nobody asked to.", "Personne ne sort. Personne n'a demandé."),
            boss("princeAzhariel", "Prince Azhariel", "Le Prince Azhariel", .demon, .shadow, [.curse, .rain, .drain], "He only wants to talk. Then everything.", "Il veut juste parler. Puis tout."),
        ])

    private static let abyssData = Data(
        name: Phrase("The Abyss", "L'Abîme"), line: Phrase("There is no floor. You are standing on it.", "Il n'y a pas de sol. Tu es debout dessus."),
        hazard: .shadow,
        monsters: [
            monster("manyTeeth", "Many-Teeth", "Plein-de-Dents", .horror, .skirmisher, .shadow, "You saw the smile. That was all of it.", "Tu as vu le sourire. Il n'y a rien d'autre."),
            monster("eyeRuin", "Eye of Ruin", "Œil de ruine", .horror, .archer, .venom, "Blinks once per civilization.", "Cligne une fois par civilisation."),
            monster("starCursedMass", "Star-Cursed Mass", "Masse maudite des étoiles", .horror, .bulwark, .shadow, "Fell from somewhere. Still falling.", "Tombée de quelque part. Tombe encore."),
            monster("inkSerpent", "Ink Serpent", "Serpent d'encre", .horror, .biter, .shadow, "Somebody crossed it out.", "Quelqu'un l'a raturé."),
            monster("violetMaw", "Violet Maw", "Gueule violette", .horror, .brute, .shadow, "Says grace. Eats it.", "Dit le bénédicité. Le mange."),
            monster("gazingStar", "Gazing Star", "Étoile fixe", .horror, .hexer, .light, "It was looking at you before you were born.", "Elle te regardait avant ta naissance.", .fine),
            monster("mindEater", "Mind Eater", "Mange-Pensées", .horror, .caster, .shadow, "What were you thinking? Delicious.", "À quoi tu pensais ? Délicieux.", .fine),
            monster("wretchedStar", "Wretched Star", "Étoile misérable", .horror, .shaman, .storm, "Made a wish. On you.", "A fait un vœu. Sur toi.", .fine),
            monster("holeSky", "Hole in the Sky", "Trou dans le ciel", .horror, .caster, .storm, "Patched twice. Came back.", "Rebouché deux fois. Revenu.", .rare),
            monster("smallBlackHole", "A Small Black Hole", "Un Petit Trou noir", .horror, .hexer, .shadow, "It is not small.", "Il n'est pas petit.", .epic),
        ],
        bosses: [
            boss("thatLooks", "That Which Looks Up", "Ce Qui Regarde En Haut", .horror, .shadow, [.mark, .rain, .freeze], "It has been watching the hole get closer.", "Il regarde le trou approcher depuis le début."),
            boss("tangle", "The Tangle", "L'Enchevêtrement", .horror, .venom, [.storm, .drain, .curse], "It used to be several things.", "Avant, c'étaient plusieurs choses."),
        ])
}
