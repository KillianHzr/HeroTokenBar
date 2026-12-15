import HeroRules
import SwiftUI

/// Every word of the game a newcomer may stumble on, explained the same way: what it is for, how to get some.
enum Topic: String, CaseIterable, Identifiable {
    case tokens, energy, steward, affinity, rarity, role, faction, stars, levels, ascension, skills, masteries, leader
    case gear, sets, upgrade, hall, index, campaign, dungeons, keeps, colossus, tower, trials, arena
    case shards, pity, fusion, quests, missions, event, market, training, crystals, gold, medals

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tokens: tr("Tokens", "Les tokens")
        case .energy: tr("Energy", "L'énergie")
        case .steward: tr("The steward", "L'intendant")
        case .affinity: tr("Affinities", "Les affinités")
        case .rarity: tr("Rarity", "La rareté")
        case .role: tr("Roles", "Les rôles")
        case .faction: tr("Factions", "Les factions")
        case .stars: tr("Stars", "Les étoiles")
        case .levels: tr("Levels", "Les niveaux")
        case .ascension: tr("Ascension", "L'ascension")
        case .skills: tr("Skills and books", "Compétences et grimoires")
        case .masteries: tr("Masteries", "Les maîtrises")
        case .leader: tr("The leader", "Le chef d'équipe")
        case .gear: tr("Gear", "L'équipement")
        case .sets: tr("Gear sets", "Les sets")
        case .upgrade: tr("Upgrading gear", "Améliorer l'équipement")
        case .hall: tr("The hall", "Le hall")
        case .index: tr("The index", "L'index")
        case .campaign: tr("The campaign", "La campagne")
        case .dungeons: tr("Dungeons", "Les donjons")
        case .keeps: tr("Keeps", "Les sanctuaires")
        case .colossus: tr("The Colossus", "Le Colosse")
        case .tower: tr("The Spire", "La Flèche")
        case .trials: tr("Faction trials", "Les épreuves de faction")
        case .arena: tr("The Arena", "L'Arène")
        case .shards: tr("Shards", "Les éclats")
        case .pity: tr("The guarantee", "La garantie")
        case .fusion: tr("Fusion", "La fusion")
        case .quests: tr("Quests", "Les quêtes")
        case .missions: tr("Missions", "Les missions")
        case .event: tr("The week's tournament", "Le tournoi de la semaine")
        case .market: tr("The market", "Le marché")
        case .training: tr("Training", "L'entraînement")
        case .crystals: tr("Crystals", "Les cristaux")
        case .gold: tr("Gold", "L'or")
        case .medals: tr("Medals", "Les médailles")
        }
    }

    var symbol: String {
        switch self {
        case .tokens: "terminal.fill"
        case .energy: "bolt.fill"
        case .steward: "gearshape.2.fill"
        case .affinity: "circle.hexagonpath.fill"
        case .rarity: "star.fill"
        case .role: "person.crop.square.fill"
        case .faction: "flag.fill"
        case .stars: "star.circle.fill"
        case .levels: "arrow.up.circle.fill"
        case .ascension: "flask.fill"
        case .skills: "book.closed.fill"
        case .masteries: "scroll.fill"
        case .leader: "crown.fill"
        case .gear: "shield.fill"
        case .sets: "square.grid.2x2.fill"
        case .upgrade: "hammer.fill"
        case .hall: "building.columns.fill"
        case .index: "books.vertical.fill"
        case .campaign: "map.fill"
        case .dungeons: "door.left.hand.closed"
        case .keeps: "flask.fill"
        case .colossus: "figure.stand"
        case .tower: "building.2.fill"
        case .trials: "flag.2.crossed.fill"
        case .arena: "trophy.fill"
        case .shards: "seal.fill"
        case .pity: "checkmark.seal.fill"
        case .fusion: "atom"
        case .quests: "checklist"
        case .missions: "list.number"
        case .event: "calendar.badge.clock"
        case .market: "cart.fill"
        case .training: "figure.martial.arts"
        case .crystals: "suit.diamond.fill"
        case .gold: "circle.hexagongrid.fill"
        case .medals: "medal.fill"
        }
    }

    /// What it is, and what for.
    var what: String {
        switch self {
        case .tokens: tr("Your coding tools burn tokens when you work. They become energy, and energy is what your heroes fight with. No work, no battles: the team waits.", "Tes outils de code consomment des tokens quand tu travailles. Ils deviennent de l'énergie, et c'est avec l'énergie que tes héros combattent. Sans travail, pas de combats : l'équipe attend.")
        case .energy: tr("Every battle of the campaign, the dungeons and the keeps costs energy. It comes only from your tokens, and never overflows: nothing is lost.", "Chaque combat de la campagne, des donjons et des sanctuaires coûte de l'énergie. Elle ne vient que de tes tokens, et ne déborde jamais : rien n'est perdu.")
        case .steward: tr("While you work, the steward spends the energy as your programme says, uses the keys before they are lost, ranks up fodder, equips your teams and claims what is won. Summons always wait for you.", "Pendant que tu travailles, l'intendant dépense l'énergie comme le dit ton programme, utilise les clés avant qu'elles ne soient perdues, fait monter le fourrage, équipe tes équipes et récupère ce qui est gagné. Les invocations t'attendent toujours.")
        case .affinity: tr("Tide beats ember, ember beats grove, grove beats tide. A strong blow crits more often and may land harder; a weak one may land softer, never crits and its debuffs miss. Void beats nobody and fears nobody.", "La marée bat la braise, la braise bat le bosquet, le bosquet bat la marée. Un coup fort tape plus souvent en critique et peut frapper plus fort ; un coup faible peut frapper moins fort, ne fait jamais de critique et ses malus ratent. Le néant ne bat personne et ne craint personne.")
        case .rarity: tr("From common to mythic. The rarer a hero, the higher its stats, the more skills it has and the better they are; it also arrives with more stars.", "De commun à mythique. Plus un héros est rare, plus ses stats sont hautes, plus il a de compétences et meilleures elles sont ; il arrive aussi avec plus d'étoiles.")
        case .role: tr("Attack heroes hit hard. Defense heroes protect and strike with their defense. Health heroes heal and last. Support heroes speed the team up and weaken the foes.", "Les héros d'attaque frappent fort. Ceux de défense protègent et frappent avec leur défense. Ceux de vie soignent et tiennent. Ceux de soutien accélèrent l'équipe et affaiblissent l'ennemi.")
        case .faction: tr("Thirteen peoples. Each has its own trial, where only its heroes may go, and its own trinkets. The index makes a whole faction stronger as you gather its heroes.", "Treize peuples. Chacun a son épreuve, où seuls ses héros peuvent aller, et ses propres bijoux. L'index rend toute une faction plus forte à mesure que tu réunis ses héros.")
        case .stars: tr("A hero's rank, from 1 to 6. Each star raises the level cap by ten and the stats a lot. A hero at its cap gains a star by taking as many heroes of the same stars as it has stars, or spirits.", "Le rang d'un héros, de 1 à 6. Chaque étoile monte le niveau maximum de dix et les stats de beaucoup. Un héros à son maximum gagne une étoile en absorbant autant de héros du même nombre d'étoiles qu'il en a, ou des esprits.")
        case .levels: tr("Heroes learn by fighting. Those in no team learn a fifth of what the campaign teaches, those in training all of it.", "Les héros apprennent en combattant. Ceux qui ne sont dans aucune équipe apprennent un cinquième de ce qu'enseigne la campagne, ceux à l'entraînement tout.")
        case .ascension: tr("Six steps, each a little more of every stat, paid in potions of the hero's affinity. A hero cannot ascend more times than it has stars.", "Six paliers, chacun un peu plus de toutes les stats, payés en potions de l'affinité du héros. Un héros ne peut pas faire plus d'ascensions qu'il n'a d'étoiles.")
        case .skills: tr("A basic attack, then skills that come back after a few turns, and for the rarest a passive. Skill books make a skill hit harder, land more often or come back sooner.", "Une attaque de base, puis des compétences qui reviennent après quelques tours, et pour les plus rares un passif. Les grimoires font frapper une compétence plus fort, réussir plus souvent ou revenir plus vite.")
        case .masteries: tr("Three trees, offense, defense and support, six tiers each. A point every five levels, scrolls to learn. The sixth tier holds the strongest.", "Trois arbres, attaque, défense et soutien, six paliers chacun. Un point tous les cinq niveaux, des parchemins pour apprendre. Le sixième palier garde les plus fortes.")
        case .leader: tr("The first hero of a team leads it: a rare one or better gives a bonus to everyone, in some places or everywhere.", "Le premier héros d'une équipe la mène : à partir de rare, il donne un bonus à tous, dans certains endroits ou partout.")
        case .gear: tr("Six pieces of armor and three trinkets. Each has a main stat and sub-stats; trinkets belong to a faction.", "Six pièces d'armure et trois bijoux. Chacun a une stat principale et des sous-stats ; les bijoux appartiennent à une faction.")
        case .sets: tr("Two or four pieces of the same set give a bonus: stats, or a power in battle such as healing on each blow or an extra turn.", "Deux ou quatre pièces du même set donnent un bonus : des stats, ou un pouvoir en combat comme se soigner à chaque coup ou rejouer.")
        case .upgrade: tr("Gold raises a piece from +0 to +16. The higher it is, the more often a try fails. At +4, +8, +12 and +16 a sub-stat is added or raised.", "L'or monte une pièce de +0 à +16. Plus elle est haute, plus un essai échoue souvent. À +4, +8, +12 et +16, une sous-stat s'ajoute ou grandit.")
        case .hall: tr("Medals from the Arena raise, for good, a stat of every hero of an affinity.", "Les médailles de l'Arène montent, pour toujours, une stat de tous les héros d'une affinité.")
        case .index: tr("Every hero you have ever owned stays in the index. Three, six, ten, fifteen and twenty-five of a faction make all its heroes stronger.", "Chaque héros que tu as possédé reste dans l'index. Trois, six, dix, quinze et vingt-cinq d'une faction rendent tous ses héros plus forts.")
        case .campaign: tr("Twelve chapters of seven stages, at four difficulties. Three waves each; a boss ends each chapter. It teaches your heroes and gives gold, gear and spirits.", "Douze chapitres de sept étapes, en quatre difficultés. Trois vagues à chaque fois ; un boss termine chaque chapitre. Elle fait apprendre tes héros et donne de l'or, de l'équipement et des esprits.")
        case .dungeons: tr("Four places of twenty-five stages, a boss at the end of each. Each gives the gear of its own sets, and each boss asks for another team.", "Quatre lieux de vingt-cinq étapes, un boss au bout de chacune. Chacun donne l'équipement de ses sets, et chaque boss demande une autre équipe.")
        case .keeps: tr("One keep for each affinity: their potions make the heroes of that affinity ascend.", "Un sanctuaire par affinité : ses potions font faire leurs ascensions aux héros de cette affinité.")
        case .colossus: tr("A huge boss that never falls. Strike it with a key: the more damage, the better the chest. Trinkets, books and shards come from here.", "Un boss immense qui ne tombe jamais. Frappe-le avec une clé : plus de dégâts, meilleur coffre. Les bijoux, les grimoires et les éclats viennent d'ici.")
        case .tower: tr("A hundred and twenty floors, one at a time with a key, a boss every ten. Its bosses change every month.", "Cent vingt étages, un à la fois avec une clé, un boss tous les dix. Ses boss changent chaque mois.")
        case .trials: tr("Twenty-one stages for each faction, where only its heroes may enter. The seventh gives an epic hero, the twenty-first a legendary one.", "Vingt et une étapes par faction, où seuls ses héros peuvent entrer. La septième donne un héros épique, la vingt et unième un légendaire.")
        case .arena: tr("Other guilds' defenses, chosen by you or the steward. Wins raise your rating and give medals; the week's league gives crystals and shards.", "Les défenses d'autres guildes, choisies par toi ou l'intendant. Les victoires montent ta cote et donnent des médailles ; la ligue de la semaine donne des cristaux et des éclats.")
        case .shards: tr("A shard calls a hero. Quartz brings common ones, ancient ones rare to legendary, void ones only heroes of the void, sacred ones epic or better, primal ones legendary or mythic.", "Un éclat appelle un héros. Le quartz amène des héros communs, l'ancien du rare au légendaire, celui du néant seulement des héros du néant, le sacré de l'épique ou mieux, le primordial du légendaire ou du mythique.")
        case .pity: tr("After a dry spell, the rarer heroes get likelier with every shard, until one comes: an epic after twenty ancient shards, a legendary after two hundred, a legendary after twelve sacred ones.", "Après une période sans, les héros rares deviennent plus probables à chaque éclat, jusqu'à ce qu'il en vienne un : un épique après vingt éclats anciens, un légendaire après deux cents, un légendaire après douze éclats sacrés.")
        case .fusion: tr("Each month, four epic heroes of a faction can be fused into one legendary that cannot be summoned. The week's tournaments give them.", "Chaque mois, quatre héros épiques d'une faction peuvent fusionner en un légendaire qu'on ne peut pas invoquer. Les tournois de la semaine les donnent.")
        case .quests: tr("Five goals a day, four a week, three a month. Three and five of the day open a chest.", "Cinq objectifs par jour, quatre par semaine, trois par mois. Trois et cinq du jour ouvrent un coffre.")
        case .missions: tr("The long list of everything there is to do, each done once, each with its reward.", "La longue liste de tout ce qu'il y a à faire, chacun une fois, chacun avec sa récompense.")
        case .event: tr("Each week, a theme: points for one kind of deed, prizes on the way, and parts of the month's fusion.", "Chaque semaine, un thème : des points pour un genre d'action, des prix en chemin, et des morceaux de la fusion du mois.")
        case .market: tr("Six offers a day, for gold or crystals: spirits, shards, books, potions, scrolls, tickets.", "Six offres par jour, contre de l'or ou des cristaux : esprits, éclats, grimoires, potions, parchemins, tickets.")
        case .training: tr("Two seats where heroes in no team learn all that the campaign teaches, instead of a fifth: the way to bring a new hero level with the team.", "Deux places où des héros hors équipe apprennent tout ce qu'enseigne la campagne, au lieu d'un cinquième : le moyen d'amener un nouveau héros au niveau de l'équipe.")
        case .crystals: tr("The rare currency: the market's best offers.", "La monnaie rare : les meilleures offres du marché.")
        case .gold: tr("Upgrades gear, builds the hall, buys at the market.", "Améliore l'équipement, construit le hall, achète au marché.")
        case .medals: tr("Won in every arena fight, more for a win; spent in the hall, where they make an affinity stronger for good.", "Gagnées à chaque combat d'Arène, plus pour une victoire ; dépensées au hall, où elles rendent une affinité plus forte pour toujours.")
        }
    }

    /// Where to get some, or how to raise it.
    var how: [String] {
        switch self {
        case .energy: [tr("Work with your coding tools: every prompt brings some", "Travaille avec tes outils de code : chaque prompt en apporte"), tr("A heavy day brings more battles, never proportionally more", "Une grosse journée apporte plus de combats, jamais proportionnellement plus")]
        case .shards: [tr("Campaign chapters, missions and quests", "Chapitres de campagne, missions et quêtes"), tr("The Colossus, the Spire, the Arena's week", "Le Colosse, la Flèche, la semaine d'Arène"), tr("The market and the login calendar", "Le marché et le calendrier de connexion")]
        case .stars: [tr("Heroes of the same stars from summons and the bench", "Des héros du même nombre d'étoiles, des invocations et du banc"), tr("Spirits from the campaign and the market", "Des esprits de la campagne et du marché")]
        case .gear: [tr("Campaign stages: any piece", "Étapes de campagne : n'importe quelle pièce"), tr("Dungeons: the pieces of their sets", "Donjons : les pièces de leurs sets"), tr("The Colossus and the trials: trinkets", "Le Colosse et les épreuves : les bijoux")]
        case .ascension: [tr("Keeps, by affinity", "Les sanctuaires, par affinité"), tr("The Colossus's chests", "Les coffres du Colosse")]
        case .masteries: [tr("Scrolls from the labyrinth and the market", "Parchemins du labyrinthe et du marché")]
        case .skills: [tr("Books from the Colossus, the Spire and the tournaments", "Grimoires du Colosse, de la Flèche et des tournois")]
        case .crystals: [tr("First wins of stages, missions, quests, the Arena's week", "Premières victoires d'étapes, missions, quêtes, semaine d'Arène")]
        case .gold: [tr("Every battle, quests, selling gear", "Chaque combat, les quêtes, la vente d'équipement")]
        case .medals: [tr("Every arena fight, more for wins", "Chaque combat d'Arène, plus pour les victoires")]
        default: []
        }
    }
}

/// A topic's symbol in a circle.
struct TopicIcon: View {
    let topic: Topic
    var size: CGFloat = 34

    var body: some View {
        Image(systemName: topic.symbol).font(.system(size: size * 0.44, weight: .semibold)).foregroundStyle(Ink.lantern)
            .frame(width: size, height: size).background(Ink.ledge, in: Circle())
    }
}

/// The "i" next to a word.
struct InfoButton: View {
    let topic: Topic
    @Environment(Navigator.self) private var navigator

    init(_ topic: Topic) { self.topic = topic }

    var body: some View {
        Button { navigator.topic = topic } label: { Image(systemName: "info.circle").font(.system(size: 14, weight: .medium)).foregroundStyle(Ink.ash).frame(width: 22, height: 22).contentShape(Circle()) }
            .buttonStyle(.plain).help(tr("What is this?", "C'est quoi ?")).accessibilityLabel(tr("Explain: \(topic.title)", "Expliquer : \(topic.title)"))
    }
}

/// The explanation, over whatever page asked for it.
struct TopicSheet: View {
    let topic: Topic
    let store: AccountStore
    let close: () -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.6).contentShape(Rectangle()).onTapGesture(perform: close)
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    TopicIcon(topic: topic, size: 46)
                    Text(topic.title).font(Letters.title(24)).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 4)
                    if let owned { Text(owned).font(Letters.heading).foregroundStyle(Ink.lantern) }
                }
                Text(topic.what).font(.system(size: 13.5)).lineSpacing(2.5).fixedSize(horizontal: false, vertical: true)
                if !topic.how.isEmpty {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(tr("Where to get it", "Où en avoir")).font(Letters.display).foregroundStyle(Ink.lantern)
                        ForEach(topic.how, id: \.self) { line in
                            HStack(alignment: .firstTextBaseline, spacing: 8) { Circle().fill(Ink.lantern).frame(width: 4, height: 4).offset(y: -3); Text(line).foregroundStyle(Ink.bone.opacity(0.9)).fixedSize(horizontal: false, vertical: true) }
                        }
                    }
                }
                Button(tr("Got it", "Compris"), action: close).buttonStyle(.stone(.main, wide: true)).keyboardShortcut(.defaultAction)
            }
            .padding(20).padding(.bottom, 4)
            .background(Color(hex: 0x1A1D29), in: UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24, style: .continuous))
        }
        .accessibilityAddTraits(.isModal)
    }

    /// How much of it there is.
    private var owned: String? {
        let wallet = store.account.wallet
        switch topic {
        case .energy: return Numbers.short(store.account.energy)
        case .gold: return Numbers.short(wallet[.gold])
        case .crystals: return Numbers.short(wallet[.crystals])
        case .medals: return Numbers.short(wallet[.medals])
        case .index: return "\(store.account.index.count)/\(Roster.all.count)"
        default: return nil
        }
    }
}

/// Every word of the game, in one place.
struct HelpPage: View {
    @Environment(Navigator.self) private var navigator

    var body: some View {
        PageFrame(title: tr("How it works", "Comment ça marche"), purpose: tr("Every word of the game: touch one to have it explained.", "Tous les mots du jeu : touches-en un pour son explication.")) {
            ForEach(sections, id: \.0) { title, topics in
                KitSection(text: title).padding(.top, 4)
                VStack(spacing: 0) {
                    ForEach(Array(topics.enumerated()), id: \.element) { k, topic in
                        if k > 0 { Divider().opacity(0.5).padding(.leading, 54).padding(.trailing, Kit.padding) }
                        Button { navigator.topic = topic } label: {
                            KitRow(title: topic.title, detail: nil) { KitIcon(symbol: topic.symbol, size: 32) } trail: {
                                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary)
                            }
                            .padding(.horizontal, Kit.padding).padding(.vertical, 8).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .kitCard(padding: 0)
            }
        }
    }

    private var sections: [(String, [Topic])] {
        [
            (tr("The basics", "Les bases"), [.tokens, .energy, .steward, .quests, .missions, .event]),
            (tr("Your heroes", "Tes héros"), [.rarity, .affinity, .role, .faction, .stars, .levels, .training, .ascension, .skills, .masteries, .leader, .index]),
            (tr("Gear", "L'équipement"), [.gear, .sets, .upgrade]),
            (tr("Where to fight", "Où combattre"), [.campaign, .dungeons, .keeps, .colossus, .tower, .trials, .arena]),
            (tr("Summons", "Les invocations"), [.shards, .pity, .fusion]),
            (tr("What you collect", "Ce que tu ramasses"), [.gold, .crystals, .medals, .market, .hall]),
        ]
    }
}
