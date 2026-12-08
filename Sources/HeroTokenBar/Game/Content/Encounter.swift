import Foundation

/// A small scene of the descent. Someone of the right trade makes it go well; otherwise it is up to the dice.
struct Encounter: Sendable, Identifiable {
    enum Outcome: Sendable, Equatable {
        /// Times a room's worth.
        case gold(Double), essence(Double), xp(Double)
        case item, fineItem, boon, flask
        case crests(Int)
        /// Percent of everyone's health, given or taken.
        case heal(Double), hurt(Double)
        case nothing
    }

    let id: String
    let scene: Phrase
    /// The classes that know what to do.
    let experts: [HeroClass]
    /// `{hero}` is the expert, or whoever was in front.
    let good: Phrase
    let goodOutcome: Outcome
    let bad: Phrase
    let badOutcome: Outcome
    /// The odds without an expert.
    let odds: Double

    static let byID: [String: Encounter] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    private init(_ id: String, _ sceneEN: String, _ sceneFR: String, _ experts: [HeroClass], odds: Double,
                 good: (String, String, Outcome), bad: (String, String, Outcome)) {
        self.id = id
        scene = Phrase(sceneEN, sceneFR)
        self.experts = experts
        self.good = Phrase(good.0, good.1)
        goodOutcome = good.2
        self.bad = Phrase(bad.0, bad.1)
        badOutcome = bad.2
        self.odds = odds
    }

    static let all: [Encounter] = [
        Encounter("lockedChest", "A chest with three locks and no keyhole.", "Un coffre à trois serrures, sans trou de clé.", [.shadowblade, .bard], odds: 0.45,
                  good: ("{hero} whistles at it. It opens.", "{hero} lui siffle un air. Il s'ouvre.", .fineItem),
                  bad: ("{hero} kicks it. It kicks back.", "{hero} lui donne un coup de pied. Il le rend.", .hurt(8))),
        Encounter("oldGrave", "A grave with fresh flowers, far from any sun.", "Une tombe fleurie de frais, loin de tout soleil.", [.cleric, .occultist], odds: 0.5,
                  good: ("{hero} says the right words. The team feels lighter.", "{hero} dit les mots qu'il faut. L'équipe se sent plus légère.", .boon),
                  bad: ("{hero} steps on the flowers. Someone sighs, below.", "{hero} marche sur les fleurs. Quelqu'un soupire, en dessous.", .hurt(10))),
        Encounter("brokenMachine", "A copper machine repeats the same half sentence.", "Une machine de cuivre répète la même moitié de phrase.", [.runesmith, .stormcaller], odds: 0.4,
                  good: ("{hero} tightens a bolt. It thanks them in gold.", "{hero} resserre un boulon. Elle remercie en or.", .gold(6)),
                  bad: ("{hero} presses the wrong button. All of them were.", "{hero} appuie sur le mauvais bouton. Ils l'étaient tous.", .hurt(9))),
        Encounter("wanderer", "A wounded explorer sits against the wall.", "Un explorateur blessé est assis contre le mur.", [.cleric, .monk], odds: 0.6,
                  good: ("{hero} patches them up. They leave the crests of those who did not make it.", "{hero} le soigne. Il laisse les écussons de ceux qui n'ont pas tenu.", .crests(3)),
                  bad: ("It was not an explorer. {hero} noticed second.", "Ce n'était pas un explorateur. {hero} l'a compris en second.", .hurt(12))),
        Encounter("cardGame", "Three skeletons playing cards. One chair is free.", "Trois squelettes jouent aux cartes. Une chaise est libre.", [.bard, .shadowblade], odds: 0.5,
                  good: ("{hero} wins with a pair of twos.", "{hero} gagne avec une paire de deux.", .gold(8)),
                  bad: ("{hero} loses, and they deal again.", "{hero} perd, et ils redistribuent.", .nothing)),
        Encounter("frozenLake", "Something shines under the ice.", "Quelque chose brille sous la glace.", [.pyromancer, .frostweaver], odds: 0.4,
                  good: ("{hero} opens a neat circle and reaches in.", "{hero} ouvre un cercle bien net et plonge la main.", .item),
                  bad: ("The ice opens first, under {hero}.", "La glace s'ouvre en premier, sous {hero}.", .hurt(9))),
        Encounter("wildTracks", "Tracks of something that limps.", "Les traces d'une chose qui boite.", [.ranger, .reaver], odds: 0.5,
                  good: ("{hero} follows them to a nest full of shiny things.", "{hero} les suit jusqu'à un nid plein de choses brillantes.", .essence(6)),
                  bad: ("{hero} follows them in a circle. They are the team's.", "{hero} les suit en rond. Ce sont celles de l'équipe.", .nothing)),
        Encounter("library", "A shelf of books that rearranges itself when ignored.", "Une étagère de livres qui se range quand on l'ignore.", [.occultist, .frostweaver, .stormcaller], odds: 0.5,
                  good: ("{hero} looks away at the right moment and catches one.", "{hero} détourne les yeux au bon moment et en attrape un.", .xp(5)),
                  bad: ("{hero} reads one aloud. Everyone's teeth hurt.", "{hero} en lit un à voix haute. Tout le monde a mal aux dents.", .hurt(7))),
        Encounter("statue", "A statue holds out its stone hand, palm up.", "Une statue tend sa main de pierre, paume ouverte.", [.warden, .monk], odds: 0.5,
                  good: ("{hero} shakes it. It seems pleased.", "{hero} la lui serre. Elle a l'air contente.", .boon),
                  bad: ("{hero} leaves a coin. It wanted two.", "{hero} y laisse une pièce. Elle en voulait deux.", .nothing)),
        Encounter("kitchen", "A kitchen, a warm stove, nobody.", "Une cuisine, un fourneau tiède, personne.", [.reaver, .warden, .bard], odds: 0.65,
                  good: ("{hero} cooks for everyone. It is even good.", "{hero} cuisine pour tout le monde. C'est même bon.", .heal(30)),
                  bad: ("{hero} tastes the soup. The soup objects.", "{hero} goûte la soupe. La soupe proteste.", .hurt(6))),
        Encounter("still", "A distillery dripping in the dark.", "Un alambic qui goutte dans le noir.", [.pyromancer, .runesmith], odds: 0.5,
                  good: ("{hero} fills an empty bottle. It glows politely.", "{hero} remplit une bouteille vide. Elle luit poliment.", .flask),
                  bad: ("{hero} lights a match to see better.", "{hero} craque une allumette pour mieux voir.", .hurt(11))),
        Encounter("bridge", "A rope bridge and a troll who wants a toll.", "Un pont de corde et un troll qui veut un péage.", [.ranger, .reaver, .monk], odds: 0.45,
                  good: ("{hero} negotiates. The troll pays.", "{hero} négocie. C'est le troll qui paie.", .gold(7)),
                  bad: ("{hero} negotiates. The bridge is shorter now.", "{hero} négocie. Le pont est plus court, maintenant.", .hurt(8))),
        Encounter("echo", "The echo answers before you speak.", "L'écho répond avant que tu parles.", [.bard, .stormcaller], odds: 0.5,
                  good: ("{hero} asks it what is ahead. It knows.", "{hero} lui demande ce qui vient après. Il le sait.", .xp(6)),
                  bad: ("{hero} argues with it and loses.", "{hero} se dispute avec lui et perd.", .nothing)),
        Encounter("armory", "A rack of weapons, each with a name tag.", "Un râtelier d'armes, chacune avec une étiquette.", [.warden, .ranger, .runesmith], odds: 0.5,
                  good: ("One of the tags reads \"{hero}\".", "Sur l'une des étiquettes, on lit \"{hero}\".", .fineItem),
                  bad: ("{hero} takes one. The others follow for a while.", "{hero} en prend une. Les autres suivent un moment.", .hurt(8))),
    ]
}
