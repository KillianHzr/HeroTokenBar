import SwiftUI

/// Every word of the game a newcomer may stumble on, explained the same way: what it is for, how to get some.
enum Topic: String, CaseIterable, Identifiable {
    case tokens, boss, revenge, potion, gold, flame, crest, essence
    case power, teamBonus, training, awakening, prismatic, items, relic
    case blessing, path, effects, missions, creatures, rift, rebirth, autopilot

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tokens: tr("Tokens", "Les tokens")
        case .boss: tr("The campaign", "La campagne")
        case .revenge: tr("Revenge", "La revanche")
        case .potion: tr("Potions", "Les potions")
        case .gold: tr("Gold", "L'or")
        case .flame: tr("Flames", "Les flammes")
        case .crest: tr("Crests", "Les écussons")
        case .essence: tr("Essence", "L'essence")
        case .power: tr("Team power", "La puissance de l'équipe")
        case .teamBonus: tr("Team bonus", "Le bonus d'équipe")
        case .training: tr("Training", "L'entraînement")
        case .awakening: tr("Awakening", "L'éveil")
        case .prismatic: tr("Prismatic heroes", "Les héros prismatiques")
        case .items: tr("Items", "Les objets")
        case .relic: tr("Relics", "Les reliques")
        case .blessing: tr("Blessings", "Les bénédictions")
        case .path: tr("Paths", "Les chemins")
        case .effects: tr("Current effects", "Les effets en cours")
        case .missions: tr("Daily missions", "Les missions du jour")
        case .creatures: tr("Bestiary", "Le bestiaire")
        case .rift: tr("The Rift", "La Faille")
        case .rebirth: tr("Rebirth", "La renaissance")
        case .autopilot: tr("Autopilot", "Le pilote automatique")
        }
    }

    /// A picture of the game, or a symbol.
    var picture: String? {
        switch self {
        case .potion: "icon/flask"
        case .gold: "icon/gold"
        case .crest: "icon/crest"
        case .essence: "icon/essence"
        case .items: "item/sword2"
        case .relic: "relic/whetstone"
        case .blessing: "altar/light"
        case .path: "route/garden"
        case .rebirth: "icon/ember"
        case .creatures: "icon/bestiary"
        default: nil
        }
    }

    var symbol: String {
        switch self {
        case .tokens: "terminal.fill"
        case .boss: "map.fill"
        case .revenge: "arrow.counterclockwise"
        case .flame: "flame.fill"
        case .power: "bolt.fill"
        case .teamBonus: "person.2.fill"
        case .training: "figure.martial.arts"
        case .awakening: "flame.fill"
        case .prismatic: "sparkles"
        case .effects: "wand.and.stars"
        case .missions: "checklist"
        case .rift: "hurricane"
        case .autopilot: "gearshape.2.fill"
        default: "questionmark"
        }
    }

    /// What it is, and what for.
    var what: String {
        switch self {
        case .tokens: tr("Your coding tools burn tokens when you work. Each one makes your team move forward: no work, no walk.", "Tes outils de code consomment des tokens quand tu travailles. Chacun fait avancer ton équipe : sans travail, elle attend.")
        case .boss: tr("Thirteen regions to conquer, one after the other. A region is ten steps, and a boss holds the last one. Beat it: the region is yours, with a bonus for good, and the next one opens. After the thirteenth, the campaign starts again, harder.", "Treize régions à conquérir, l'une après l'autre. Une région, c'est dix étapes, et un boss tient la dernière. Bats-le : la région est à toi, avec un bonus pour toujours, et la suivante s'ouvre. Après la treizième, la campagne recommence, en plus dur.")
        case .revenge: tr("When your team loses, it goes back to the camp and starts again, angrier: more damage and more resistance, until the boss of the region falls. So a boss that is too strong ends up falling.", "Quand ton équipe perd, elle retourne au camp et repart plus remontée : plus de dégâts et plus de résistance, jusqu'à ce que le boss de la région tombe. Un boss trop fort finit donc toujours par tomber.")
        case .potion: tr("Heroes drink them on their own when a fight goes badly.", "Les héros les boivent tout seuls quand un combat tourne mal.")
        case .gold: tr("It improves the buildings of your citadel, and their bonuses never go away.", "Il améliore les bâtiments de ta citadelle, dont les bonus restent pour toujours.")
        case .flame: tr("One flame summons one hero. Silver and golden flames bring rarer ones.", "Une flamme invoque un héros. Les flammes d'argent et d'or en amènent de plus rares.")
        case .crest: tr("They awaken a hero you have, or buy one you do not have yet.", "Ils éveillent un héros que tu as, ou achètent un héros que tu n'as pas encore.")
        case .essence: tr("It makes an item stronger, or changes one of its properties. You spend it on the item's page.", "Elle renforce un objet, ou change une de ses propriétés. Tu la dépenses sur la page de l'objet.")
        case .power: tr("One number for how strong your four heroes are together, with their levels and items. The higher it is, the better their chances.", "Un seul chiffre pour dire à quel point tes quatre héros sont forts ensemble, avec leurs niveaux et leurs objets. Plus il est haut, meilleures sont leurs chances.")
        case .teamBonus: tr("Every hero has an origin. With two heroes of the same origin in the team, everyone gets a bonus. With three or four, it grows.", "Chaque héros a une origine. Avec deux héros de la même origine dans l'équipe, tout le monde gagne un bonus. Avec trois ou quatre, il grandit.")
        case .training: tr("Heroes in reserve learn nothing. The one you send there gets a part of the experience your team earns, more with a better Library, but never as much as those who fight.", "Les héros en réserve n'apprennent rien. Celui que tu y envoies gagne une partie de l'expérience de ton équipe, plus avec une meilleure Bibliothèque, mais jamais autant que ceux qui combattent.")
        case .awakening: tr("A hero can awaken six times. Each time, all their stats and personal strengths go up for good.", "Un héros peut s'éveiller six fois. À chaque fois, toutes ses stats et ses points forts augmentent pour de bon.")
        case .prismatic: tr("A hero whose colors never stay still. It is very rare, and all their stats are \(Hero.prismaticBonus)% higher, for good.", "Un héros dont les couleurs changent sans arrêt. C'est très rare, et toutes ses stats sont \(Hero.prismaticBonus) % plus hautes, pour toujours.")
        case .items: tr("Weapons, armor and charms make heroes stronger. They put on what is best by themselves: you only step in if you feel like it.", "Armes, armures et talismans rendent les héros plus forts. Ils mettent le meilleur tout seuls : tu n'interviens que si tu en as envie.")
        case .relic: tr("A relic gives a bonus to the whole team, for as long as it is carried.", "Une relique donne un bonus à toute l'équipe, tant qu'elle est portée.")
        case .blessing: tr("A bonus for the whole team that lasts until the boss of the region falls, or until the team loses. You pick one out of several at the start of each region and after each defeat.", "Un bonus pour toute l'équipe, qui dure jusqu'à ce que le boss de la région tombe, ou que l'équipe perde. Tu en choisis un parmi plusieurs au début de chaque région et après chaque défaite.")
        case .path: tr("Every five steps the way splits. The path you choose changes the enemies, the loot and the rooms of the next five steps.", "Toutes les cinq étapes, la route se sépare. Le chemin choisi change les ennemis, le butin et les salles des cinq étapes suivantes.")
        case .effects: tr("Everything that helps or hinders your team right now, where it comes from and when it ends.", "Tout ce qui aide ou gêne ton équipe en ce moment, d'où ça vient et quand ça s'arrête.")
        case .missions: tr("Three small goals each day. Your team fulfils them just by moving forward.", "Trois petits objectifs par jour. Ton équipe les remplit simplement en avançant.")
        case .creatures: tr("Each creature beaten goes in the book. The better you know one, the more damage you deal to it. Some are very rare, and any of them can show up strange, gilded or prismatic.", "Chaque créature battue entre dans le livre. Mieux tu la connais, plus tu lui fais de dégâts. Certaines sont très rares, et chacune peut apparaître étrange, dorée ou prismatique.")
        case .rift: tr("A challenge apart: fights in a row, harder and harder, until the team falls. Nothing is lost. One try a day, and rewards every five steps.", "Un défi à part : des combats à la suite, de plus en plus durs, jusqu'à ce que l'équipe tombe. Rien n'est perdu. Un essai par jour, et des récompenses tous les cinq paliers.")
        case .rebirth: tr("You start the campaign again from the first region, at level 1, in exchange for embers. Embers buy bonuses that last forever, so each time you go further. Heroes, awakenings, relics, buildings and bestiary stay.", "Tu recommences la campagne à la première région, niveau 1, en échange de braises. Elles achètent des bonus qui durent toujours : à chaque fois, tu vas plus loin. Héros, éveils, reliques, bâtiments et bestiaire restent.")
        case .autopilot: tr("The game never waits for you. If you leave a choice open too long, it picks what it would advise. Flames are the exception: summoning is yours. You set how long in the settings.", "Le jeu ne t'attend jamais. Si tu laisses un choix ouvert trop longtemps, il prend ce qu'il t'aurait conseillé. Sauf les flammes : invoquer, c'est pour toi. Le délai se règle dans les réglages.")
        }
    }

    /// Where more of it comes from.
    var how: [String] {
        switch self {
        case .tokens: [tr("Claude Code, Codex, Cursor and the others are read by themselves", "Claude Code, Codex, Cursor et les autres sont lus tout seuls")]
        case .potion: [tr("Filled up again at each camp", "Remplies à chaque camp"), tr("Some blessings give more of them", "Certaines bénédictions en donnent plus")]
        case .gold: [tr("In every room of the dungeon", "Dans toutes les salles du donjon"), tr("With each daily mission", "Avec chaque mission du jour")]
        case .crest: [tr("Deeds, in the Collection", "Les exploits, dans la Collection"), tr("Rare creatures and their variants", "Les créatures rares et leurs variantes"), tr("Rival teams and bosses already beaten", "Les équipes rivales et les boss déjà battus")]
        case .essence: [tr("In the dungeon, with elites and bosses", "Dans le donjon, avec les élites et les boss"), tr("By recycling items nobody needs", "En recyclant les objets qui ne servent à personne")]
        case .power: [tr("Level up: every fight counts", "Les niveaux : chaque combat compte"), tr("Better items", "De meilleurs objets"), tr("Rarer or awakened heroes", "Des héros plus rares, ou éveillés")]
        case .training: [tr("Nothing to do: they learn while your team fights", "Rien à faire : il apprend pendant que ton équipe se bat"), tr("A second place opens with the Library at level \(Training.secondPlace)", "Une deuxième place s'ouvre avec la Bibliothèque au niveau \(Training.secondPlace)")]
        case .awakening: [tr("Summon the same hero again", "Invoque encore le même héros"), tr("Or pay with crests, on the hero's page", "Ou paie en écussons, sur la page du héros")]
        case .prismatic: [tr("One chance in \(Int(1 / Calling.prismaticOdds)), each time you summon", "Une chance sur \(Int(1 / Calling.prismaticOdds)), à chaque invocation"), tr("A hero you already have can become prismatic when they answer again", "Un héros que tu as déjà peut le devenir en répondant une nouvelle fois")]
        case .items: [tr("Chests, elites and bosses", "Les coffres, les élites et les boss")]
        case .relic: [tr("Each new boss offers three: you keep one", "Chaque nouveau boss en propose trois : tu en gardes une"), tr("The same one again makes it stronger", "La même une deuxième fois la renforce")]
        case .blessing: [tr("Starting a region, after a defeat, or at a shrine", "Au début d'une région, après une défaite, ou sur un autel")]
        case .missions: [tr("Each one gives gold", "Chacune donne de l'or"), tr("All three give a flame, so a hero", "Les trois donnent une flamme, donc un héros")]
        case .creatures: [tr("Complete a page to earn flames, crests and damage", "Complète une page pour gagner flammes, écussons et dégâts"), tr("Hunt in a place to find what you miss there", "Chasse dans un lieu pour trouver ce qui t'y manque")]
        case .rift: [tr("Opens once the first region is conquered", "S'ouvre une fois la première région conquise")]
        case .rebirth: [tr("Opens once the fifth region is conquered", "S'ouvre une fois la cinquième région conquise"), tr("The further you were, the more embers", "Plus tu étais loin, plus tu as de braises")]
        case .boss: [tr("A guardian holds the fifth step: behind it, a camp shortens the way back", "Un gardien tient la cinquième étape : derrière lui, un camp raccourcit le retour"), tr("Not in campaign II and after: the whole region in one go", "Sauf à partir de la campagne II : toute la région d'une traite")]
        case .revenge: [tr("+\(Int(Campaign.revengeDamage))% damage and \(Int(Campaign.revengeToughness))% less damage taken, for each defeat", "+\(Int(Campaign.revengeDamage)) % de dégâts et \(Int(Campaign.revengeToughness)) % de dégâts subis en moins, par défaite")]
        case .flame, .teamBonus, .path, .effects, .autopilot: []
        }
    }
}

struct TopicIcon: View {
    let topic: Topic
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            Circle().fill(Ink.ledge)
            if let picture = topic.picture { Pixels(picture, size: size * 0.66) } else { Image(systemName: topic.symbol).font(.system(size: size * 0.42)).foregroundStyle(Ink.lantern) }
        }
        .frame(width: size, height: size)
    }
}

/// The small "i" beside a title: what is this?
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
    let store: GameStore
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
                if topic == .flame { FlameGuide(store: store) } else if !topic.how.isEmpty {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(heading).font(Letters.display).foregroundStyle(Ink.lantern)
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

    private var heading: String {
        switch topic {
        case .tokens: tr("Good to know", "Bon à savoir")
        case .rift, .rebirth: tr("When", "Quand")
        case .missions, .creatures: tr("What you win", "Ce que tu gagnes")
        case .power, .awakening: tr("How to raise it", "Comment l'augmenter")
        default: tr("How to get some", "Comment en avoir")
        }
    }

    /// How much of it there is.
    private var owned: String? {
        let guild = store.guild
        switch topic {
        case .gold: return Numbers.short(guild.gold)
        case .essence: return Numbers.short(guild.essence)
        case .crest: return Numbers.short(Double(guild.crests))
        case .flame: return "\(guild.flameTotal)"
        case .potion: return "\(max(0, guild.delve.flasks))"
        case .rebirth: return guild.embers > 0 ? "\(guild.embers)" : nil
        default: return nil
        }
    }
}

/// The three flames: what each one brings, every way to get it, and how far the guild is.
struct FlameGuide: View {
    let store: GameStore
    @State private var grade: Flame

    init(store: GameStore, grade: Flame = .silver) {
        self.store = store
        _grade = State(initialValue: grade)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            Choice(options: [(Flame.plain, tr("Plain", "Normale")), (.silver, tr("Silver", "Argent")), (.gold, tr("Gold", "Or"))], selection: $grade)
            HStack(spacing: 10) {
                FlameIcon(grade: grade, size: 42)
                FlameOdds(grade: grade, tavern: store.guild.level(.tavern))
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 1) { Text(tr("You have", "Tu en as")).font(Letters.figure(13)).foregroundStyle(Ink.ash); Text("\(store.guild.count(grade))").font(Letters.display) }
            }
            FlameSources(store: store, grade: grade)
        }
    }
}

/// The chance of each rank, for one flame.
struct FlameOdds: View {
    let grade: Flame
    let tavern: Int

    var body: some View {
        HStack(spacing: 16) {
            ForEach(Calling.odds(grade, tavern: tavern).filter { $0.1 > 0 }, id: \.0) { rarity, share in
                VStack(alignment: .leading, spacing: 1) { Text(rarity.name.text).font(Letters.figure(13)).foregroundStyle(Ink.ash); Text(Numbers.percent(share, digits: share < 1 ? 2 : share < 10 ? 1 : 0)).font(Letters.display).foregroundStyle(rarity.color) }
            }
        }
    }
}

/// Every way to a flame, the closest first. A touch goes there.
struct FlameSources: View {
    let store: GameStore
    let grade: Flame
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let sources = FlameSource.of(grade, store.guild)
        VStack(alignment: .leading, spacing: 9) {
            ForEach(Array(sources.enumerated()), id: \.element.id) { i, source in
                let isNext = i == 0 && source.share != nil
                Button { go(source.place) } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: symbol(source.place)).font(.system(size: 13)).foregroundStyle(isNext ? Ink.lantern : Ink.ash).frame(width: 18, height: 17)
                        VStack(alignment: .leading, spacing: 3) {
                            if isNext { Text(tr("The closest", "La plus proche")).font(Letters.figure(13)).foregroundStyle(Ink.lantern) }
                            HStack(alignment: .firstTextBaseline, spacing: 8) { Text(source.text).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 4); Text(source.count).font(Letters.figure(14)).foregroundStyle(Ink.ash).fixedSize() }
                            if let share = source.share { Gauge(value: share, color: isNext ? Ink.lantern : Ink.ash, height: 3) }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func symbol(_ place: FlameSource.Place) -> String {
        switch place {
        case .missions: "checklist"
        case .map: "map.fill"
        case .rift: "hurricane"
        case .bestiary: "book.closed.fill"
        }
    }

    private func go(_ place: FlameSource.Place) {
        switch place {
        case .missions, .rift: navigator.go(.descent)
        case .map: navigator.go(.descent, .map)
        case .bestiary(let biome): navigator.go(.collection, .bestiary(biome))
        }
    }
}

/// Every word of the game, in one place.
struct HelpPage: View {
    @Environment(Navigator.self) private var navigator

    var body: some View {
        PageFrame(title: tr("How it works", "Comment ça marche"), scene: "book") {
            Text(tr("Tap a word to have it explained.", "Touche un mot pour avoir son explication.")).foregroundStyle(Ink.ash)
            ForEach(sections, id: \.0) { title, topics in
                Heading(title)
                VStack(spacing: 0) {
                    ForEach(topics) { topic in
                        Button { navigator.topic = topic } label: {
                            HStack(spacing: 11) { TopicIcon(topic: topic, size: 34); Text(topic.title).font(Letters.display); Spacer(); Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(Ink.dust) }
                                .padding(.horizontal, 12).padding(.vertical, 7).contentShape(Rectangle())
                        }
                        .buttonStyle(.block)
                    }
                }
                .background(Ink.slab, in: Block())
            }
        }
    }

    private var sections: [(String, [Topic])] {
        [
            (tr("The adventure", "L'aventure"), [.tokens, .boss, .revenge, .path, .blessing, .effects, .missions, .rift]),
            (tr("Your heroes", "Tes héros"), [.flame, .power, .teamBonus, .training, .awakening, .prismatic, .items, .relic]),
            (tr("What you collect", "Ce que tu ramasses"), [.gold, .essence, .crest, .potion, .creatures]),
            (tr("The long run", "Sur la durée"), [.rebirth, .autopilot]),
        ]
    }
}
