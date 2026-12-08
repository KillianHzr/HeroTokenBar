import SwiftUI

/// The player's own heroes: the four who fight, then the others.
struct TeamPage: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator
    @Environment(\.frozen) private var frozen
    /// A resting hero waiting for a place to take.
    @State private var replacing: String?
    /// What composing just did.
    @State private var composed: String?

    init(store: GameStore, composed: String? = nil) {
        self.store = store
        _composed = State(initialValue: composed)
    }

    private var guild: GuildState { store.guild }

    var body: some View {
        let company = Company(guild, at: store.now)
        ScrollView(.vertical) {
            VStack(spacing: 16) {
                party(company)
                VStack(alignment: .leading, spacing: 20) {
                    power(company)
                    bonus(company)
                    HStack(spacing: 10) {
                        shelf(.items, "item/sword2", tr("Items", "Objets"), guild.stash.isEmpty ? tr("Worn by your heroes", "Portés par tes héros") : tr("\(guild.stash.count) in reserve", "\(guild.stash.count) en réserve"))
                        shelf(.relics, "relic/whetstone", tr("Relics", "Reliques"), guild.relics.isEmpty ? tr("None yet", "Aucune pour l'instant") : tr("\(guild.carried.count) of \(guild.relicSlots) carried", "\(guild.carried.count) sur \(guild.relicSlots) portées"))
                    }
                    if !guild.resting.isEmpty { TrainingYard(store: store) }
                    reserve
                }
                .frame(width: PanelView.size.width - 32, alignment: .leading)
            }
            .padding(.bottom, TabBar.height + 24)
        }
        .scrollIndicators(.never)
    }

    /// The four on one stage, side by side with nothing around them, each under a light of their rank.
    private func party(_ company: Company) -> some View {
        let star = company.heroes.max { $0.rarity < $1.rarity }
        return ZStack(alignment: .top) {
            Scene(star?.figure.origin.scene ?? "origin/free")
            LinearGradient(stops: [.init(color: Ink.cave.opacity(0.62), location: 0), .init(color: Ink.cave.opacity(0.12), location: 0.28), .init(color: Ink.cave.opacity(0.35), location: 0.52), .init(color: Ink.cave.opacity(0.95), location: 0.74), .init(color: Ink.cave, location: 1)], startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 0) {
                Text(tr("My team", "Mon équipe")).font(Letters.title(27)).accessibilityAddTraits(.isHeader)
                Text(replacing == nil ? tr("The four heroes who fight. Tap one to see more.", "Les quatre héros qui combattent. Touche-les pour les voir.") : tr("Who gives up their place? Tap a hero below.", "Qui laisse sa place ? Touche un héros ci-dessous."))
                    .font(.system(size: 12.5)).foregroundStyle(replacing == nil ? Ink.bone.opacity(0.85) : Ink.lantern)
            }
            .shadow(color: .black.opacity(0.6), radius: 4, y: 1).padding(.horizontal, 16).padding(.top, 14).frame(maxWidth: .infinity, alignment: .leading)
            // Lights first, then those a step behind, then those in front: nobody is cut by a neighbour's edge.
            HStack(spacing: 0) { ForEach(company.heroes) { light($0.rarity) }; ForEach(company.heroes.count..<GuildState.companySize, id: \.self) { _ in Color.clear.frame(maxWidth: .infinity) } }.frame(height: TeamPage.ground + 14)
            ForEach([false, true], id: \.self) { isAhead in
                HStack(spacing: 0) {
                    ForEach(0..<GuildState.companySize, id: \.self) { i in
                        Color.clear.overlay(alignment: .bottom) { if i < company.heroes.count, (i % 2 == 0) == isAhead { body(company.heroes[i], isAhead: isAhead) } }.frame(maxWidth: .infinity)
                    }
                }
                .frame(height: TeamPage.ground + 14)
            }
            .allowsHitTesting(false)
            HStack(alignment: .bottom, spacing: 5) {
                ForEach(company.heroes) { place($0) }
                ForEach(company.heroes.count..<GuildState.companySize, id: \.self) { _ in
                    Button { navigator.go(.call) } label: {
                        VStack(spacing: 5) { Image(systemName: "plus").font(.system(size: 17)); Text(tr("Free place", "Place libre")).font(Letters.display); Text(tr("Summon a hero", "Invoque un héros")).font(Letters.figure(12)) }
                            .multilineTextAlignment(.center).foregroundStyle(Ink.ash).frame(maxWidth: .infinity).frame(height: 76).background(Ink.slab, in: Block(radius: 14))
                    }
                    .buttonStyle(.block)
                }
            }
            .padding(.horizontal, 8).frame(height: TeamPage.height, alignment: .bottom)
        }
        .frame(width: PanelView.size.width, height: TeamPage.height)
        .clipped()
    }

    static let height: CGFloat = 318
    /// Where those in front set their feet.
    static let ground: CGFloat = 220

    /// Light falling on someone, in the color of their rank: brighter the rarer.
    private func light(_ rarity: Rarity) -> some View {
        let force = [0.2, 0.2, 0.34, 0.5, 0.66, 0.8][rarity.rawValue]
        return ZStack(alignment: .bottom) {
            Path { path in
                path.move(to: CGPoint(x: 42, y: 0))
                path.addLine(to: CGPoint(x: 68, y: 0))
                path.addLine(to: CGPoint(x: 112, y: TeamPage.ground))
                path.addLine(to: CGPoint(x: -2, y: TeamPage.ground))
                path.closeSubpath()
            }
            .fill(LinearGradient(colors: [rarity.color.opacity(0), rarity.color.opacity(force * 0.4), rarity.color.opacity(force)], startPoint: .top, endPoint: .bottom))
            .mask(LinearGradient(colors: [.clear, .black, .clear], startPoint: .leading, endPoint: .trailing))
            Circle().fill(RadialGradient(colors: [rarity.color.opacity(min(1, force + 0.2)), rarity.color.opacity(force * 0.4), .clear], center: .center, startRadius: 0, endRadius: 58)).frame(width: 116, height: 116).scaleEffect(x: 1, y: 0.24).frame(height: 28)
        }
        .frame(width: 110).blendMode(.plusLighter).allowsHitTesting(false)
    }

    /// As large as their place allows: the small ones are brought closer, the huge ones a step back.
    static func scale(_ hero: Hero) -> CGFloat {
        guard let body = Art.unit(hero.figure.art)?.bounds else { return 2 }
        return [3, 2.5, 2].first { body.width * $0 <= 128 && body.height * $0 <= 150 } ?? 1.5
    }

    private func body(_ hero: Hero, isAhead: Bool) -> some View {
        ZStack(alignment: .bottom) {
            GroundShadow(width: 96)
            Performer(name: hero.figure.art, scale: TeamPage.scale(hero), sheen: Sheen.of(hero), frozen: frozen).opacity(hero.isDown ? 0.45 : 1)
        }
        .fixedSize().offset(y: isAhead ? -10 : -24)
    }

    /// Their name and where they stand, under their feet. The whole column can be touched.
    private func place(_ hero: Hero) -> some View {
        Button {
            if let other = replacing { withAnimation { store.march(other, insteadOf: hero.id); replacing = nil } } else { navigator.heroPart = hero.openTiers.isEmpty ? .summary : .talents; navigator.open(.hero(hero.cast)) }
        } label: {
            VStack(spacing: 0) {
                Color.clear.contentShape(Rectangle())
                VStack(spacing: 3) {
                    Text(hero.name).font(Letters.title(16)).lineLimit(1).minimumScaleFactor(0.65)
                    Stars(rarity: hero.rarity, size: 8)
                    HStack(spacing: 4) { Glyph(hero.heroClass.rawValue, size: 13, color: Ink.ash); Text(tr("Lv \(hero.level)", "Niv. \(hero.level)")).font(Letters.figure(14)); if hero.stars > 0 { Awakening(stars: hero.stars) }; if hero.isPrismatic { PrismBadge(isShort: true) } }
                    Gauge(value: hero.levelProgress, color: Ink.gold, height: 3).help(tr("Experience to the next level", "Expérience jusqu'au niveau suivant"))
                }
                .padding(.horizontal, 8).padding(.vertical, 8)
                .background(LinearGradient(colors: [hero.rarity.color.opacity(0.36), hero.rarity.color.opacity(0.1)], startPoint: .top, endPoint: .bottom), in: Block(radius: 14))
                .overlay(Block(radius: 14).strokeBorder(replacing != nil ? Ink.lantern : hero.rarity.color.opacity(0.4), lineWidth: replacing != nil ? 2 : 1))
                .overlay(alignment: .topTrailing) {
                    if !hero.openTiers.isEmpty { Image(systemName: "exclamationmark.circle.fill").font(.system(size: 17)).foregroundStyle(Ink.lantern).background(Circle().fill(Ink.pit).padding(2)).offset(x: 4, y: -7).help(tr("A talent to choose", "Un talent à choisir")) }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.block)
        .accessibilityLabel(hero.fullName)
    }

    private func power(_ company: Company) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: -2) {
                    HStack(spacing: 2) { Text(tr("Team power", "Puissance de l'équipe")).font(Letters.figure(14)).foregroundStyle(Ink.ash); InfoButton(.power) }
                    Text(Numbers.short(company.rating)).font(Letters.figure(32))
                }
                Spacer(minLength: 8)
                Button { compose() } label: { HStack(spacing: 6) { Image(systemName: "wand.and.stars"); Text(tr("Best team", "Meilleure équipe")) } }.buttonStyle(.stone(.main))
            }
            Text(composed ?? tr("\"Best team\" picks your four strongest heroes and gives them your best items.", "\"Meilleure équipe\" prend tes quatre héros les plus forts et leur donne tes meilleurs objets."))
                .font(.system(size: 12)).foregroundStyle(composed == nil ? Ink.ash : Ink.lantern).fixedSize(horizontal: false, vertical: true)
        }
        .slab(padding: 14)
    }

    /// What heroes of the same origin give one another.
    private func bonus(_ company: Company) -> some View {
        let resonances = Origin.resonances(company.heroes)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 2) { Text(tr("Team bonus", "Bonus d'équipe")).font(Letters.heading); InfoButton(.teamBonus) }
            if resonances.isEmpty { Text(tr("None. Put two heroes of the same origin in the team to get one.", "Aucun. Mets deux héros de la même origine dans l'équipe pour en avoir un.")).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true) }
            ForEach(resonances, id: \.origin) { origin, count in
                HStack(alignment: .top, spacing: 11) {
                    Image(systemName: origin.symbol).font(.system(size: 14)).foregroundStyle(origin.color).frame(width: 34, height: 34).background(Ink.ledge, in: Circle())
                    VStack(alignment: .leading, spacing: 3) {
                        Text(tr("\(count) heroes from: \(origin.name.en)", "\(count) héros de la même origine : \(origin.name.fr)")).font(Letters.figure(15)).fixedSize(horizontal: false, vertical: true)
                        ForEach(Array(origin.resonance(count).enumerated()), id: \.offset) { PerkLine(perk: $1) }
                    }
                }
            }
        }
    }

    private func shelf(_ page: Page, _ icon: String, _ title: String, _ line: String) -> some View {
        let isCalling = page == .relics && !guild.relicOffers.isEmpty
        return Button { navigator.open(page) } label: {
            HStack(spacing: 10) {
                Pixels(icon, size: 34)
                VStack(alignment: .leading, spacing: 1) { Text(title).font(Letters.display); Text(isCalling ? tr("One to choose", "Une à choisir") : line).font(.system(size: 11)).foregroundStyle(isCalling ? Ink.lantern : Ink.ash).lineLimit(1).minimumScaleFactor(0.8) }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(Ink.dust)
            }
            .slab(edge: isCalling ? Ink.lantern : .clear, padding: 10)
        }
        .buttonStyle(.block)
    }

    private func compose() {
        let before = guild
        store.composeForMe()
        withAnimation { composed = TeamPage.verdict(before, guild, at: store.now) }
    }

    /// What composing changed, in a sentence or two.
    static func verdict(_ before: GuildState, _ after: GuildState, at date: Date) -> String {
        [outcome(before, after, at: date), absent(after)].compactMap { $0 }.joined(separator: " ")
    }

    /// Someone at home would be better than one of the four, once trained: the player wonders why they stay.
    private static func absent(_ guild: GuildState) -> String? {
        let team = guild.marching, level = team.map(\.level).max() ?? 1
        guard let hero = guild.resting.filter({ $0.level < level && !StewardMind.outgrown(by: $0, team).isEmpty }).max(by: { ($0.rarity, $0.level) < ($1.rarity, $1.level) }) else { return nil }
        return tr("\(hero.name) stays in reserve for now: level \(hero.level) against \(level).", "\(hero.name) reste en réserve pour l'instant : niveau \(hero.level) contre \(level).")
    }

    /// "Brannok et Cendra".
    static func names(_ heroes: [Hero]) -> String {
        let all = heroes.map(\.name)
        return all.count < 2 ? all.joined() : all.dropLast().joined(separator: ", ") + tr(" and ", " et ") + all.last!
    }

    private static func outcome(_ before: GuildState, _ after: GuildState, at date: Date) -> String {
        let isSame = Set(before.company) == Set(after.company)
        if isSame, before.company.allSatisfy({ before.hero($0)?.gear == after.hero($0)?.gear }) {
            return tr("Nothing to change: these four, with these items, are already your best team.", "Rien à changer : ces quatre-là, avec ces objets, sont déjà ta meilleure équipe.")
        }
        let what = isSame ? tr("Same four, better gear.", "Mêmes héros, meilleur équipement.") : tr("New team, dressed in your best gear.", "Nouvelle équipe, avec tes meilleurs objets.")
        let was = Numbers.short(Company(before, at: date).rating), now = Numbers.short(Company(after, at: date).rating)
        return what + " " + tr("Power: \(was), now \(now).", "Puissance : \(was), maintenant \(now).")
    }

    @ViewBuilder private var reserve: some View {
        let resting = guild.resting.sorted { ($0.rarity, StewardMind.promise($0), $0.id) > ($1.rarity, StewardMind.promise($1), $1.id) }
        VStack(alignment: .leading, spacing: 8) {
            Heading(tr("In reserve", "En réserve")) {
                if replacing != nil { Button(tr("Cancel", "Annuler")) { withAnimation { replacing = nil } }.buttonStyle(.stone) } else if !resting.isEmpty { Text("\(resting.count)").font(Letters.display).foregroundStyle(Ink.ash) }
            }
            if resting.isEmpty {
                EmptyState(symbol: "person.badge.plus", title: tr("All your heroes are in the team", "Tous tes héros sont dans l'équipe"), line: tr("The next ones you summon will wait here, ready to take a place.", "Les prochains que tu invoques attendront ici, prêts à prendre une place."),
                           action: guild.flameTotal > 0 ? (tr("Summon a hero", "Invoquer un héros"), { navigator.go(.call) }) : nil)
            } else {
                Text(tr("They do not fight, but still get \(Numbers.percent(Hall.benchShare(guild.level(.library)) * 100)) of the experience.", "Ils ne combattent pas, mais gagnent quand même \(Numbers.percent(Hall.benchShare(guild.level(.library)) * 100)) de l'expérience.")).font(.system(size: 12)).foregroundStyle(Ink.ash)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 10) {
                    ForEach(resting) { hero in
                        VStack(spacing: 5) {
                            Button { navigator.heroPart = .summary; navigator.open(.hero(hero.cast)) } label: { HeroCard(figure: hero.figure, hero: hero, width: 96, isSelected: replacing == hero.id) }.buttonStyle(.block)
                                .overlay(alignment: .bottomTrailing) { if guild.training.contains(hero.id) { Image(systemName: "figure.martial.arts").font(.system(size: 11, weight: .bold)).foregroundStyle(Ink.pit).frame(width: 22, height: 22).background(Ink.tide, in: Circle()).offset(x: 3, y: 3).help(tr("In training", "À l'entraînement")) } }
                            Button(tr("Add", "Ajouter")) {
                                if guild.company.count < GuildState.companySize { store.march(hero.id) } else { withAnimation { replacing = replacing == hero.id ? nil : hero.id } }
                            }
                            .buttonStyle(.stone).help(tr("Put in the team", "Mettre dans l'équipe"))
                        }
                    }
                }
            }
        }
    }
}

/// Who trains, how far they are, and who else would be worth it.
struct TrainingYard: View {
    let store: GameStore
    @Environment(\.frozen) private var frozen

    private var guild: GuildState { store.guild }

    var body: some View {
        let trainees = guild.training.compactMap(guild.hero), free = guild.trainingPlaces - trainees.count, promising = guild.promising, goal = guild.trainingGoal
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 2) { Text(tr("Training", "Entraînement")).font(Letters.heading); InfoButton(.training); Spacer(); Text("\(trainees.count) / \(guild.trainingPlaces)").font(Letters.display).foregroundStyle(Ink.ash) }
            ForEach(trainees) { hero in
                HStack(spacing: 12) {
                    ZStack(alignment: .bottom) {
                        hero.rarity.backdrop
                        Performer(name: hero.figure.art, scale: 1.25, sheen: Sheen.of(hero), frozen: frozen).offset(y: -4).frame(width: 78, height: 78, alignment: .bottom)
                    }
                    .frame(width: 78, height: 78).clipShape(Block(radius: 12))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(hero.name).font(Letters.title(17)).lineLimit(1)
                        Text(tr("Level \(hero.level), your team is at \(goal)", "Niveau \(hero.level), ton équipe est au \(goal)")).foregroundStyle(Ink.ash)
                        Gauge(value: (Double(hero.level) + hero.levelProgress) / Double(max(1, goal)), color: Ink.tide, height: 5)
                        Text(tr("Learns \(Int(Training.factor)) times faster", "Apprend \(Int(Training.factor)) fois plus vite")).font(Letters.figure(13)).foregroundStyle(Ink.tide)
                    }
                    Spacer(minLength: 0)
                    Button(tr("Stop", "Arrêter")) { withAnimation { store.stopTraining(hero.id) } }.buttonStyle(.stone)
                }
                .slab(padding: 10)
            }
            if free > 0 {
                Text(promising.isEmpty ? tr("A free place. Nobody in reserve would be stronger than your four for now, but you can train anyone from their page.", "Une place libre. Personne dans ta réserve ne serait plus fort que tes quatre pour l'instant, mais tu peux entraîner qui tu veux depuis sa page.")
                    : tr("A free place: the hero you send there learns \(Int(Training.factor)) times faster, until they catch up with your team.", "Une place libre : le héros que tu y envoies apprend \(Int(Training.factor)) fois plus vite, jusqu'à rattraper ton équipe."))
                    .font(.system(size: 12)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                ForEach(promising.prefix(3), id: \.hero.id) { hero, weaker in
                    HStack(spacing: 11) {
                        Portrait(figure: hero.figure, size: 42, sheen: Sheen.of(hero))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("\(hero.name), level \(hero.level)", "\(hero.name), niveau \(hero.level)")).font(Letters.display)
                            Text(tr("At the same level, stronger than \(TeamPage.names(weaker)).", "À niveau égal, plus fort que \(TeamPage.names(weaker)).")).font(.system(size: 12)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 4)
                        Button(tr("Train", "Entraîner")) { withAnimation { store.train(hero.id) } }.buttonStyle(.stone(.main)).fixedSize()
                    }
                    .slab(padding: 10)
                }
            }
            if guild.trainingPlaces < 2 { HStack(spacing: 6) { Image(systemName: "lock.fill").font(.system(size: 9)); Text(tr("Second place: Library at level \(Training.secondPlace) (now \(guild.level(.library)))", "Deuxième place : Bibliothèque au niveau \(Training.secondPlace) (\(guild.level(.library)) aujourd'hui)")) }.font(Letters.small).foregroundStyle(Ink.dust) }
        }
    }
}
