import Foundation

/// What changed, version by version, told to players. The latest first.
struct Changelog: Sendable, Identifiable {
    struct Entry: Sendable {
        enum Kind: Sendable { case new, better, fixed }
        let kind: Kind
        let text: Phrase
    }

    let version: String
    let date: String
    let entries: [Entry]
    var id: String { version }

    private static func new(_ en: String, _ fr: String) -> Entry { Entry(kind: .new, text: Phrase(en, fr)) }

    private static func better(_ en: String, _ fr: String) -> Entry { Entry(kind: .better, text: Phrase(en, fr)) }
    private static func fixed(_ en: String, _ fr: String) -> Entry { Entry(kind: .fixed, text: Phrase(en, fr)) }

    static let all: [Changelog] = [
        Changelog(version: "3.0.0", date: "2026-12-11", entries: [
            new("A new game: heroes who fight by themselves on your tokens, turn by turn, with speed, skills and effects.",
                "Un nouveau jeu : des héros qui combattent seuls grâce à tes tokens, au tour par tour, avec vitesse, compétences et effets."),
            new("693 heroes, every unit of the art pack, in 13 factions, from common to mythic.",
                "693 héros, toutes les unités du pack graphique, en 13 factions, de commun à mythique."),
            new("The steward plays for you: teams, growth, gear, market, rewards. You choose whom to build first and the week's goal.",
                "L'intendant joue pour toi : équipes, croissance, équipement, marché, récompenses. Tu choisis qui construire et l'objectif de la semaine."),
            new("Bosses with a mechanic hold your team: the game says why and proposes a team of your heroes that wins.",
                "Des boss à mécanique bloquent ton équipe : le jeu dit pourquoi et propose une équipe de tes héros qui gagne."),
            new("When you come back: what happened while you worked, already done for you.",
                "À ton retour : ce qui s'est passé pendant que tu codais, déjà fait pour toi."),
            better("A simple, clear look, and a new adventure from the start: your game of before stays untouched in its own file.",
                   "Un look simple et clair, et une nouvelle aventure dès le début : ta partie d'avant reste intacte dans son propre fichier."),
        ]),
        Changelog(version: "2.8.1", date: "2026-12-09", entries: [
            fixed("Your team stops four minutes after your last tokens and waits by the lantern, even with the panel open: it used to walk on.", "Ton équipe s'arrête quatre minutes après tes derniers tokens et attend près de la lanterne, même panneau ouvert : elle marchait sans fin."),
            better("While it waits, the place hardly moves, like a camera held by hand.", "Pendant qu'elle attend, le décor bouge à peine, comme une caméra tenue à la main."),
        ]),
        Changelog(version: "2.8.0", date: "2026-12-08", entries: [
            new("Claude accounts: give each one its key, and its limits are read by themselves. macOS never asks for the keychain again.", "Les comptes Claude : donne sa clé à chacun, et ses limites se lisent toutes seules. macOS ne redemande plus l'accès au trousseau."),
            new("Several Claude accounts, as in Tokedex: a tab each, with its plan, its tokens of the day and the month, its limits and its 5-hour block. A dot marks the one you worked with last, and the menu bar follows it.", "Plusieurs comptes Claude, comme dans Tokedex : un onglet chacun, avec sa formule, ses tokens du jour et du mois, ses limites et son bloc de 5 heures. Un point marque celui avec lequel tu as travaillé en dernier, et la barre des menus le suit."),
            new("A notification when a limit reaches 80%, then 95%, and your 5-hour limit in the menu bar if you like.", "Une notification quand une limite arrive à 80 %, puis à 95 %, et ta limite 5 heures dans la barre des menus si tu veux."),
            new("A Claude folder kept elsewhere can be added: its limits and its tokens count.", "Un dossier Claude rangé ailleurs peut être ajouté : ses limites et ses tokens comptent."),
            better("Limits are asked for every five minutes, so that Claude stops answering that it is too often.", "Les limites sont demandées toutes les cinq minutes, pour que Claude ne réponde plus que c'est trop souvent."),
        ]),
        Changelog(version: "2.7.0", date: "2026-12-08", entries: [
            new("Your tokens come first: today's number burns on the first page, with its price, your week and your month.", "Tes tokens d'abord : le total du jour brûle dès la première page, avec son prix, ta semaine et ton mois."),
            new("They fall on your team the moment you burn them, and you see how many are left before the next room.", "Ils tombent sur ton équipe au moment où tu les brûles, et tu vois combien il en manque avant la prochaine salle."),
            new("My statistics: by week, month or year, by tool, by model and by kind, with your records and what your team made of them. The past months are read from your logs, once.", "Mes statistiques : par semaine, mois ou année, par outil, par modèle et par type, avec tes records et ce que ton équipe en a fait. Les mois passés sont relus dans tes journaux, une seule fois."),
            new("Your official limits, if you want them: the 5 hours and the week, when they start again, and whether you will run out first.", "Tes limites officielles, si tu veux : les 5 heures et la semaine, quand elles repartent, et si tu vas les atteindre avant."),
            better("Only those who fight learn. A hero in training gets a part of it, never as much.", "Seuls ceux qui combattent apprennent. Un héros à l'entraînement en gagne une partie, jamais autant."),
            better("The Guild is now the Citadel, and the wish page says what a wish does.", "La Guilde devient la Citadelle, et la page du vœu dit ce qu'un vœu change."),
        ]),
        Changelog(version: "2.6.0", date: "2026-12-08", entries: [
            new("Updates in one press: the game tells you when a new version is out, installs it and restarts by itself. Your game is kept.", "La mise à jour en un clic : le jeu te dit quand une nouvelle version est sortie, l'installe et redémarre tout seul. Ta partie reste telle quelle."),
        ]),
        Changelog(version: "2.5.0", date: "2026-12-08", entries: [
            new("A new name: HeroTokenBar. Your game, your settings and opening at login came along by themselves.", "Un nouveau nom : HeroTokenBar. Ta partie, tes réglages et l'ouverture au démarrage ont suivi tout seuls."),
        ]),
        Changelog(version: "2.4.2", date: "2026-12-08", entries: [
            fixed("\"See the arrival\" no longer closes the game.", "\"Revoir l'arrivée\" ne ferme plus le jeu."),
        ]),
        Changelog(version: "2.4.1", date: "2026-12-08", entries: [
            better("The \"i\" of the flames tells everything: what each one can bring, every way to get silver and golden ones, how far you are and which is closest.", "Le \"i\" des flammes dit tout : ce que chacune peut amener, toutes les façons d'en avoir d'argent et d'or, où tu en es et laquelle est la plus proche."),
        ]),
        Changelog(version: "2.4.0", date: "2026-12-08", entries: [
            new("You have a citadel. Each building stands in it, grows at levels 1, 5 and 10, and shines when you can improve it: touch it to see what it gives.", "Tu as une citadelle. Chaque bâtiment y a sa place, grandit aux niveaux 1, 5 et 10, et brille quand tu peux l'améliorer : touche-le pour voir ce qu'il apporte."),
            new("Training: a hero in reserve learns three times faster, until they catch up with your team. The game tells you who is worth it.", "L'entraînement : un héros de la réserve apprend trois fois plus vite, jusqu'à rattraper ton équipe. Le jeu te dit qui vaut le coup."),
        ]),
        Changelog(version: "2.3.0", date: "2026-12-08", entries: [
            new("A campaign and its map: thirteen regions to conquer, a boss at the end of each, and your team on the road. After the last one, it starts again, harder.", "Une campagne et sa carte : treize régions à conquérir, un boss au bout de chacune, et ton équipe sur la route. Après la dernière, ça recommence, en plus dur."),
            new("Each region conquered gives a bonus for good, and its own moment.", "Chaque région conquise donne un bonus pour toujours, et a droit à son moment."),
            new("Legendary, mythic and prismatic heroes no longer just appear: see for yourself, from any hero's page, with \"See the arrival\".", "Les héros légendaires, mythiques et prismatiques n'apparaissent plus comme les autres : regarde, depuis la page d'un héros, avec \"Revoir l'arrivée\"."),
            better("Bosses resist from the very first one. When your team loses, it comes back for its revenge: stronger each time, until the boss falls. A region is never lost.", "Les boss résistent dès le premier. Quand ton équipe perd, elle revient prendre sa revanche : plus forte à chaque fois, jusqu'à ce que le boss tombe. Une région n'est jamais perdue."),
            better("A camp halfway through each region: a defeat costs half the way.", "Un camp au milieu de chaque région : une défaite coûte deux fois moins de chemin."),
            better("A prismatic hero says so on their page, and their colors change much faster.", "Un héros prismatique le dit sur sa page, et ses couleurs changent bien plus vite."),
            fixed("During a hunt, the top of the page and the menu bar show the same thing: the room of the hunt.", "Pendant une chasse, le haut de la page et la barre de menu montrent la même chose : la salle de la chasse."),
        ]),
        Changelog(version: "2.2.0", date: "2026-12-07", entries: [
            new("When a hero arrives, copy the whole scene as a GIF or the last view as an image, ready to paste in a chat.", "Quand un héros arrive, copie toute la scène en GIF ou la vue finale en image, prêtes à coller dans une discussion."),
            new("The game tells you who is worth training: at the same level, stronger than some of your four.", "Le jeu te dit qui vaut le coup d'être entraîné : à niveau égal, plus fort que certains de tes quatre."),
            better("Your four heroes share one stage, each under a light of their rank.", "Tes quatre héros partagent la même scène, chacun dans une lumière de son rang."),
            better("Gilded creatures are cast in solid gold, and the light runs over them.", "Les créatures dorées sont coulées dans l'or massif, et la lumière passe dessus."),
            better("The panel opens out of the menu bar and goes back to it.", "Le panneau sort de la barre de menu et y retourne."),
        ]),
        Changelog(version: "2.1.1", date: "2026-12-07", entries: [
            better("The summoning page is back as it was, with its hero in full light.", "La page d'invocation est revenue comme avant, avec son héros en pleine lumière."),
        ]),
        Changelog(version: "2.1.0", date: "2026-12-07", entries: [
            new("All that waits for you is in one list on the first page, with what it brings and what the game would advise.", "Tout ce qui t'attend est dans une seule liste, sur la première page, avec ce que ça rapporte et ce que le jeu conseille."),
            new("A small \"i\" explains every word of the game: what it is for, how to get some. Tap gold, potions or essence too.", "Un petit \"i\" explique chaque mot du jeu : à quoi ça sert, comment en avoir. Touche aussi l'or, les potions ou l'essence."),
            better("One page, one subject: your team first, items and relics on their own pages, buildings with their price beside them, settings in the settings.", "Une page, un sujet : ton équipe d'abord, les objets et les reliques sur leurs pages, les bâtiments avec leur prix à côté, les réglages dans les réglages."),
            better("Plain words everywhere: attack, speed, potion, path, mission.", "Des mots simples partout : attaque, vitesse, potion, chemin, mission."),
            better("Heroes you do not have are black shapes, and yours come first. Their faces are a surprise again, even in rival teams.", "Les héros que tu n'as pas sont des silhouettes noires, et les tiens passent en premier. Leur visage redevient une surprise, même dans les équipes rivales."),
            better("Flames always wait for you: the game no longer summons in your place once your team is full.", "Les flammes t'attendent toujours : le jeu n'invoque plus à ta place une fois l'équipe complète."),
            better("Gold can be spent as soon as it is found.", "L'or se dépense dès qu'il est trouvé."),
            fixed("The bar at the bottom no longer slides off the panel on the summoning page.", "La barre du bas ne sort plus du cadre sur la page d'invocation."),
        ]),
        Changelog(version: "2.0.2", date: "2026-12-07", entries: [
            fixed("The team no longer walks backwards after a while: the place goes on without end, always the same way.", "L'équipe ne marche plus à reculons au bout d'un moment : le décor continue sans fin, toujours dans le même sens."),
        ]),
        Changelog(version: "2.0.1", date: "2026-12-07", entries: [
            better("The battle takes a third less room at the top: more choices in sight, heroes as large as before. Essence now shows where it is spent, with the items.", "Le combat prend un tiers de place en moins en haut : plus de choix sous les yeux, des héros toujours aussi grands. L'essence s'affiche maintenant là où elle se dépense, avec les objets."),
        ]),
        Changelog(version: "2.0.0", date: "2026-12-07", entries: [
            new("Seventy-two heroes with a face, a name and a story, drawn and animated one by one. The twelve mythic ones are worth the wait.", "Soixante-douze héros avec un visage, un nom et une histoire, dessinés et animés un par un. Les douze mythiques valent l'attente."),
            new("The lantern calls them: a flame, a light that climbs, and someone answers. Wish for a legend, see the odds, and count the calls left before a sure one.", "La lanterne les appelle : une flamme, une lumière qui monte, et quelqu'un répond. Fais le vœu d'une légende, vois les chances, et compte les appels qui restent avant d'en avoir une à coup sûr."),
            new("Heroes are far rarer. One who answers again awakens and grows stronger; crests call the one you want by name.", "Les héros sont bien plus rares. Celui qui répond à nouveau s'éveille et devient plus fort ; les écussons appellent par son nom celui que tu veux."),
            new("Origins: two heroes from the same land resonate, and the whole team gains from it.", "Les origines : deux héros de la même terre résonnent, et toute l'équipe en profite."),
            new("A hundred and fifty-six creatures, some met every day, others once in a season. Any of them can be strange, gilded or prismatic.", "Cent cinquante-six créatures, certaines croisées tous les jours, d'autres une fois par saison. Chacune peut être étrange, dorée ou prismatique."),
            new("Everything you see is new: painted places, battles drawn blow by blow, five clear pages.", "Tout ce que tu vois est neuf : des lieux peints, des combats dessinés coup par coup, cinq pages claires."),
            better("Gear counts for its strength only: heroes keep their own look.", "L'équipement ne compte que pour sa force : les héros gardent leur allure."),
            better("A new story starts here. Games from before are set aside, untouched.", "Une nouvelle histoire commence ici. Les parties d'avant sont mises de côté, intactes."),
        ]),
        Changelog(version: "1.1.1", date: "2026-12-07", entries: [
            fixed("Buildings and stars no longer promise +0%, and a hunt counts its rooms the same way everywhere.", "Les bâtiments et les étoiles ne promettent plus +0 %, et une chasse compte ses salles partout de la même façon."),
        ]),
        Changelog(version: "1.1.0", date: "2026-12-07", entries: [
            new("Everyone moves: heroes draw back and swing the very weapon they carry, archers and mages let go, creatures throw themselves forward, the struck reel, and the winners raise their arms.", "Tout le monde bouge : les héros arment et abattent l'arme qu'ils portent vraiment, archers et mages lâchent leurs coups, les créatures se jettent en avant, les blessés vacillent et les vainqueurs lèvent les bras."),
            better("The company walks with its legs.", "La compagnie marche avec ses jambes."),
        ]),
        Changelog(version: "1.0.2", date: "2026-12-07", entries: [
            better("Compose for me looks at the gear first: your best heroes try on everything you own, then fight, and the four who go furthest leave.", "Compose pour moi regarde d'abord les objets : tes meilleurs héros essaient tout ce que tu possèdes, se battent, et les quatre qui vont le plus loin partent."),
            better("Wear the best also takes what sleeps on the heroes at home. Locked pieces stay put.", "Porter le meilleur prend aussi ce qui dort sur les héros au repos. Les objets verrouillés ne bougent pas."),
        ]),
        Changelog(version: "1.0.1", date: "2026-12-07", entries: [
            better("The company always fights the boss: nothing to decide any more, and the page says how far it is.", "La compagnie affronte toujours le boss : plus rien à décider, et la page dit à combien d'étages il est."),
            fixed("The odds of beating a boss now count what the company will find on the way. They were far too dark.", "Les chances de battre un boss comptent maintenant ce que la compagnie trouvera en route. Elles étaient bien trop sombres."),
        ]),
        Changelog(version: "1.0.0", date: "2026-12-07", entries: [
            new("The lantern is lit: a descent without end, fed by the tokens your coding tools burn.", "La lanterne est allumée : une descente sans fin, nourrie par les tokens que brûlent tes outils de code."),
            new("Twelve classes, each with four skills and twelve talents, and gear that shows on every hero.", "Douze classes, chacune avec quatre compétences et douze talents, et un équipement qui se voit sur chaque héros."),
            new("Thirteen layers, a hundred and thirty creatures, and a bestiary to fill, strange specimens included.", "Treize strates, cent trente créatures, et un bestiaire à remplir, spécimens étranges compris."),
            new("Forks, blessings, relics, bounties, a weekly Rift, hunts, and new ages for those who want to start again stronger.", "Des embranchements, des bénédictions, des reliques, des primes, une Faille chaque semaine, des chasses, et de nouveaux âges pour repartir plus fort."),
        ]),
    ]
}
