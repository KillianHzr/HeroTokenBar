import SwiftUI

/// The lantern: a flame in, a hero out. Rarely the one hoped for, sometimes.
struct CallPage: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator
    @Environment(\.frozen) private var frozen
    @State private var grade: Flame?
    @State private var strikes = 0

    private var guild: GuildState { store.guild }
    private var chosen: Flame { grade.flatMap { guild.count($0) > 0 ? $0 : nil } ?? Flame.allCases.last { guild.count($0) > 0 } ?? .plain }

    /// The wish, or the mythic hero of the day: someone to look at.
    private var star: Figure {
        if let wish = guild.calls.wish.flatMap({ Cast.byID[$0] }) { return wish }
        let mythics = Cast.of(.mythic)
        return mythics[Int(store.now.timeIntervalSinceReferenceDate / 86_400) % mythics.count]
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Ink.pit
            Scene(star.origin.scene).frame(height: 520).frame(maxHeight: .infinity, alignment: .top)
            LinearGradient(stops: [.init(color: Ink.pit.opacity(0.45), location: 0), .init(color: Ink.pit.opacity(0.05), location: 0.25), .init(color: Ink.pit.opacity(0.3), location: needsRoom ? 0.4 : 0.48), .init(color: Ink.pit.opacity(0.95), location: needsRoom ? 0.55 : 0.68), .init(color: Ink.pit, location: needsRoom ? 0.6 : 0.72)], startPoint: .top, endPoint: .bottom)
            LinearGradient(colors: [Ink.pit.opacity(0.6), .clear], startPoint: .topLeading, endPoint: .center)
            // Each holds its own edge of the panel: neither can push the other out.
            banner.offset(y: needsRoom ? -44 : 0).frame(maxHeight: .infinity, alignment: .top)
            desk
        }
        .frame(width: PanelView.size.width, height: PanelView.size.height)
    }

    /// The way to the next flames takes more room than a button: the hero steps up a little.
    private var needsRoom: Bool { guild.flameTotal == 0 && guild.calls.unseen.isEmpty }

    private var banner: some View {
        let star = star, isWish = guild.calls.wish != nil, isOwned = guild.heroes.contains { $0.cast == star.id }
        return ZStack(alignment: .topLeading) {
            Circle().fill(RadialGradient(colors: [star.rarity.color.opacity(0.6), star.rarity.color.opacity(0.12), .clear], center: .center, startRadius: 0, endRadius: 190)).frame(width: 380, height: 380).offset(x: 100, y: 40)
            Button { strikes += 1 } label: {
                Performer(name: star.art, scale: 4, cue: strikes, frozen: frozen).frame(width: 330, height: 360, alignment: .bottom).contentShape(Rectangle())
            }
            .buttonStyle(.plain).frame(maxWidth: .infinity, alignment: .trailing).offset(x: 20, y: 38)
            VStack(alignment: .leading, spacing: 6) {
                Text(isWish ? tr("Your wish", "Ton vœu") : tr("Who might answer", "Qui pourrait répondre")).font(Letters.figure(16)).foregroundStyle(Ink.bone.opacity(0.85))
                Stars(rarity: star.rarity, size: 13)
                Text(star.name.text).font(Letters.title(40)).lineLimit(1).minimumScaleFactor(0.6)
                Text(star.title.text.prefix(1).uppercased() + star.title.text.dropFirst()).font(Letters.title(16)).frame(maxWidth: 190, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                Button { navigator.open(.wish) } label: { HStack(spacing: 5) { Image(systemName: "star.circle.fill"); Text(isWish ? tr("Change", "Changer") : tr("Make a wish", "Faire un vœu")) } }.buttonStyle(.stone).padding(.top, 4)
                if isOwned { Text(tr("Already yours: they would awaken", "Déjà à toi : ce serait un éveil")).font(Letters.small).foregroundStyle(Ink.ash) }
            }
            .shadow(color: .black.opacity(0.7), radius: 6, y: 1)
            .padding(.horizontal, 20).padding(.top, 20).offset(y: needsRoom ? 44 : 0)
        }
        .frame(height: 400)
    }

    private var desk: some View {
        let tavern = guild.level(.tavern), total = guild.flameTotal
        return VStack(spacing: 14) {
            HStack(spacing: 8) {
                ForEach(Flame.allCases, id: \.self) { flame($0) }
            }
            if !guild.calls.unseen.isEmpty {
                Button { store.greetNext() } label: { HStack(spacing: 8) { Image(systemName: "sparkles"); Text(guild.calls.unseen.count == 1 ? tr("Someone has answered", "Quelqu'un a répondu") : tr("\(guild.calls.unseen.count) have answered", "\(guild.calls.unseen.count) ont répondu")) } }.buttonStyle(.stone(.main, wide: true))
            } else if total > 0 {
                HStack(spacing: 8) {
                    Button { store.call(chosen) } label: { HStack(spacing: 8) { Image(systemName: "flame.fill"); Text(tr("Summon a hero", "Invoquer un héros")) } }.buttonStyle(.stone(.main, wide: true)).keyboardShortcut(.defaultAction)
                    if total > 1 { Button(tr("All \(total)", "Les \(total)")) { store.callAll() }.buttonStyle(.stone(.plain, wide: true)).frame(width: 96) }
                }
            } else {
                NextFlames(store: store)
            }
            HStack(spacing: 14) {
                promise(tr("Epic", "Épique"), .epic, left: Calling.epicPatience - guild.calls.sinceEpic, of: Calling.epicPatience)
                promise(tr("Legendary", "Légendaire"), .legendary, left: Calling.legendaryPatience(tavern: tavern) - guild.calls.sinceLegendary, of: Calling.legendaryPatience(tavern: tavern))
                Button { navigator.open(.odds) } label: { Image(systemName: "info.circle").font(.system(size: 17)).foregroundStyle(Ink.ash) }.buttonStyle(.plain).help(tr("Flames, odds and past summons", "Flammes, chances et invocations passées"))
            }
        }
        .padding(.horizontal, 20).padding(.bottom, TabBar.height + 16)
    }

    private func flame(_ each: Flame) -> some View {
        let held = guild.count(each), isOn = held > 0 && chosen == each
        return Button { grade = each } label: {
            HStack(spacing: 4) {
                FlameIcon(grade: each, size: 36).opacity(held > 0 ? 1 : 0.3)
                VStack(alignment: .leading, spacing: -1) {
                    Text("\(held)").font(Letters.figure(22))
                    Text(each.name.text).font(Letters.figure(12)).foregroundStyle(Ink.ash).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity).slab(isOn ? Ink.ledge : Ink.slab, edge: isOn ? Ink.lantern : .clear, padding: 6).opacity(held > 0 ? 1 : 0.6)
        }
        .buttonStyle(.block).disabled(held == 0)
    }

    /// What the lantern owes, at the latest.
    private func promise(_ name: String, _ rarity: Rarity, left: Int, of total: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(tr("\(name) within \(max(1, left))", "\(name) d'ici \(max(1, left))")).font(Letters.figure(14)).foregroundStyle(rarity.color)
            Gauge(value: Double(total - left) / Double(total), color: rarity.color, height: 4)
        }
        .help(tr("At the latest after \(max(1, left)) more summons", "Au plus tard après \(max(1, left)) invocations de plus"))
    }
}

/// No flame left: where the next ones are.
struct NextFlames: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let guild = store.guild, done = guild.board.bounties.filter(\.isDone).count
        VStack(alignment: .leading, spacing: 9) {
            Text(tr("The next flames", "Les prochaines flammes")).font(Letters.title(18))
            if !guild.board.isBonusPaid { row("checklist", tr("Finish today's three missions", "Finir les trois missions du jour"), "\(done) / \(max(3, guild.board.bounties.count))", Double(done) / 3) { navigator.go(.descent) } } else { row("checklist", tr("The next daily missions", "Les prochaines missions du jour"), tr("Tomorrow", "Demain"), nil) { navigator.go(.descent) } }
            if let floor = NextFlames.floor(after: guild.delve.record) { row("map.fill", tr("Conquer region \(Waypoint(floor: floor).region)", "Conquérir la région \(Waypoint(floor: floor).region)"), guild.waypoint.text, Double(guild.delve.floor) / Double(floor)) { navigator.go(.descent, .map) } }
            if let (biome, goal, have) = NextFlames.page(guild) {
                let all = Bestiary.creatures(of: biome).count
                row("book.closed.fill", tr("Bestiary: \(goal == .met ? "meet everyone in" : "master everyone in") \(biome.name.en)", "Bestiaire : \(goal == .met ? "tout croiser" : "tout maîtriser") (\(biome.name.fr))"), "\(have) / \(all)", Double(have) / Double(all)) { navigator.go(.collection, .bestiary(biome)) }
            }
        }
        .slab(padding: 14)
    }

    private func row(_ symbol: String, _ text: String, _ count: String, _ share: Double?, _ go: @escaping () -> Void) -> some View {
        Button(action: go) {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.system(size: 13)).foregroundStyle(Ink.lantern).frame(width: 18)
                VStack(alignment: .leading, spacing: 3) {
                    HStack { Text(text).lineLimit(1).minimumScaleFactor(0.8); Spacer(); Text(count).font(Letters.display).foregroundStyle(Ink.ash) }
                    if let share { Gauge(value: share, height: 3) }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The next floor whose boss carries a flame.
    static func floor(after record: Int) -> Int? {
        let first = (max(0, record - 1) / Biome.floors + 1) * Biome.floors
        return stride(from: first, through: first + 100, by: Biome.floors).first { DelveRules.flame(floor: $0) != nil }
    }

    /// The bestiary page closest to giving one.
    static func page(_ guild: GuildState) -> (Biome, Bestiary.Goal, Int)? {
        var best: (Biome, Bestiary.Goal, Int)?
        for biome in Biome.allCases {
            for goal in [Bestiary.Goal.met, .mastered] where !guild.tally.pages.contains(Bestiary.key(biome, goal)) {
                let have = Bestiary.progress(goal, of: biome, in: guild.tally)
                if have > best?.2 ?? 0 { best = (biome, goal, have) }
            }
        }
        return best
    }
}

struct OddsPage: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let guild = store.guild, tavern = guild.level(.tavern)
        PageFrame(title: tr("Flames and odds", "Flammes et chances"), scene: "call", purpose: tr("What each flame can bring, and how to get one.", "Ce que chaque flamme peut amener, et comment en avoir.")) {
            ForEach(Flame.allCases, id: \.self) { grade in
                VStack(alignment: .leading, spacing: 11) {
                    HStack(spacing: 10) { FlameIcon(grade: grade, size: 44); VStack(alignment: .leading, spacing: 5) { Text(grade.name.text).font(Letters.display); FlameOdds(grade: grade, tavern: tavern) } }
                    Text(tr("How to get one", "Comment en avoir une")).font(Letters.display).foregroundStyle(Ink.lantern)
                    FlameSources(store: store, grade: grade)
                }
                .slab(padding: 14)
            }
            VStack(alignment: .leading, spacing: 7) {
                rule(tr("An epic hero at the latest every \(Calling.epicPatience) summons.", "Un héros épique au plus tard toutes les \(Calling.epicPatience) invocations."))
                rule(tr("A legendary or mythic hero at the latest every \(Calling.legendaryPatience(tavern: tavern)) summons. The Summoning Room, in your citadel, shortens the wait.", "Un héros légendaire ou mythique au plus tard toutes les \(Calling.legendaryPatience(tavern: tavern)) invocations. La Salle d'invocation, dans ta citadelle, raccourcit l'attente."))
                rule(tr("If it is not your wish, the next one of that rank will be.", "Si ce n'est pas ton vœu, le prochain de ce rang le sera."))
                rule(tr("Someone you already have awakens and grows stronger, six times at most. Then they leave crests.", "Un héros que tu as déjà s'éveille et devient plus fort, six fois au plus. Ensuite il laisse des écussons."))
                rule(tr("One hero in \(Int(1 / Calling.prismaticOdds)) arrives prismatic: their colors never stay still, and they are \(Hero.prismaticBonus)% stronger.", "Un héros sur \(Int(1 / Calling.prismaticOdds)) arrive prismatique : ses couleurs changent sans arrêt, et il est \(Hero.prismaticBonus) % plus fort."))
            }
            .slab(padding: 14)
            if !guild.calls.history.isEmpty {
                Heading(tr("My past summons", "Mes invocations passées")) { Text(tr("\(guild.calls.total) in all", "\(guild.calls.total) en tout")).font(Letters.figure(14)).foregroundStyle(Ink.ash) }
                ForEach(guild.calls.history) { called in
                    Button { navigator.open(.hero(called.figure)) } label: {
                        HStack(spacing: 10) {
                            ZStack { Circle().fill(called.who.rarity.backdrop); Pixels(called.who.art, size: 32).sheen(called.isPrismatic ? .prismatic : .plain) }.frame(width: 38, height: 38)
                            VStack(alignment: .leading, spacing: 2) { Text(called.who.name.text).font(Letters.display); Stars(rarity: called.who.rarity, size: 6) }
                            if called.isPrismatic { PrismBadge() }
                            Spacer()
                            Text(called.isNew ? tr("New", "Nouveau") : (called.crests > 0 ? tr("\(called.crests) crests", "\(called.crests) écussons") : tr("Awakening \(called.stars)", "Éveil \(called.stars)"))).font(Letters.figure(14)).foregroundStyle(called.isNew ? Ink.tide : Ink.lantern)
                        }
                    }
                    .buttonStyle(.block)
                }
            }
        }
    }

    private func rule(_ text: String) -> some View { RuleLine(text: text) }
}

/// One rule, told in a line or two.
struct RuleLine: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) { Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(Ink.lantern); Text(text).fixedSize(horizontal: false, vertical: true) }
    }
}

/// Whom to hope for: a rank, a trade and a shape. The one wished for shows on the summoning page.
struct WishPage: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator

    var body: some View {
        PageFrame(title: tr("Make a wish", "Faire un vœu"), scene: "call", purpose: tr("Choose the hero you want most. Pick a shape: you will see who it is on the summoning page.", "Choisis le héros que tu veux le plus. Touche une silhouette : tu verras qui c'est sur la page d'invocation.")) {
            VStack(alignment: .leading, spacing: 7) {
                RuleLine(text: tr("When a hero of the same rank comes, it is your wish one time in two. If not, the next one will be, for sure.", "Quand un héros du même rang arrive, c'est ton vœu une fois sur deux. Sinon, ce sera lui la fois d'après, à coup sûr."))
                RuleLine(text: tr("It decides who comes, not how often: your odds of a legendary or mythic hero stay the same.", "Il décide qui vient, pas quand : tes chances d'avoir un légendaire ou un mythique ne changent pas."))
                RuleLine(text: tr("Legendary heroes come sooner than mythic ones.", "Les légendaires arrivent bien avant les mythiques."))
                RuleLine(text: store.guild.calls.isWishSure ? tr("The next one of that rank is your wish for sure. Changing it now loses that.", "Le prochain de ce rang est ton vœu, à coup sûr. En changer maintenant fait perdre cette garantie.") : tr("It is free, and you can change it now without losing anything.", "C'est gratuit, et tu peux en changer maintenant sans rien perdre."))
            }
            .slab(padding: 14)
            if store.guild.calls.wish != nil { Button(tr("Drop my wish", "Retirer mon vœu")) { store.wish(nil); navigator.back() }.buttonStyle(.stone(.plain, wide: true)) }
            ForEach([Rarity.mythic, .legendary], id: \.self) { rarity in
                Heading(rarity.name.text)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 12) {
                    ForEach(Cast.of(rarity)) { figure in
                        let hero = store.guild.heroes.first { $0.cast == figure.id }
                        Button { store.wish(figure.id); navigator.back() } label: {
                            VStack(spacing: 4) {
                                HeroCard(figure: figure, hero: hero, isSelected: store.guild.calls.wish == figure.id, isUnknown: hero == nil)
                                Text(figure.heroClass.name.text).font(Letters.figure(14)).lineLimit(1).minimumScaleFactor(0.8)
                            }
                        }
                        .buttonStyle(.block).help(figure.heroClass.role.job.text)
                    }
                }
            }
        }
    }
}
