import SwiftUI

/// Home: where the team is, what it is after, and everything asked of the player, in that order.
struct DescentPage: View {
    let store: GameStore
    let stage: StageModel
    let settings: AppSettings
    let meter: TokenMeter
    let limits: LimitKeeper
    var updater = Updater()
    @Environment(Navigator.self) private var navigator
    @Environment(\.frozen) private var frozen

    private var guild: GuildState { store.guild }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                StageView(store: store, model: stage, frozen: frozen)
                StageHUD(store: store, stage: stage)
            }
            .frame(height: StageView.size.height)
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 20) {
                    if !settings.knowsTheRopes {
                        WelcomeCard {
                            settings.newsRead = Changelog.all[0].version
                            settings.knowsTheRopes = true
                        }
                    }
                    TokenCard(store: store, meter: meter, limits: limits, settings: settings)
                    UpdateCard(updater: updater)
                    if NewsCard.isDue(settings) { NewsCard(settings: settings) }
                    if let recap = store.recap { RecapCard(recap: recap) { store.dismissRecap() } }
                    if guild.rift.run != nil { RiftCard(store: store) } else if let hunt = guild.hunt { HuntCard(store: store, hunt: hunt) } else { ObjectiveCard(store: store) }
                    DecisionList(store: store)
                    MissionCard(store: store)
                    EffectsRow(store: store)
                    if guild.rift.run == nil { RiftEntry(store: store) }
                    VStack(alignment: .leading, spacing: 6) {
                        Heading(tr("What just happened", "Ce qui vient de se passer")) { Button(tr("See all", "Tout voir")) { navigator.open(.journal) }.buttonStyle(.stone(.quiet)) }
                        ForEach(guild.journal.suffix(4).reversed()) { JournalRow(entry: $0, store: store, stage: stage) }
                    }
                }
                .frame(width: PanelView.size.width - 32, alignment: .leading)
                .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, TabBar.height + 24)
            }
            .scrollIndicators(.never)
        }
        .background(guild.biome.deep)
    }
}

/// What the stage is showing: the place it happens in, which may be a few rooms behind the company.
struct Whereabouts {
    let number: String
    let biome: Biome
    let isRift: Bool
    let line: String
    /// The place, or the boss that holds it.
    let title: String

    @MainActor
    init(_ guild: GuildState, _ stage: StageModel) {
        var floor = guild.delve.floor, place = guild.biome, step = guild.rift.run.map { $0.step + 1 }
        if let run = guild.rift.run { place = Rift.biome(week: guild.rift.week, step: run.step) }
        if let hunt = guild.hunt { (floor, place) = (hunt.depth, hunt.biome) }
        switch stage.scene {
        case .battle(let film): (floor, place, step) = (film.record.floor, film.record.report.biome, film.record.report.rift)
        case .room(let room, let at): (floor, place) = (at, room.biome)
        case .walk: break
        }
        let isHunt = guild.hunt != nil && step == nil
        number = step.map(String.init) ?? (isHunt ? guild.position : Waypoint(floor: floor).text)
        biome = place
        isRift = step != nil
        var boss: Monster?
        if case .battle(let film) = stage.scene, film.record.report.kind == .boss { boss = film.record.report.foes.first.flatMap { Monster.byID[$0] } }
        title = (boss?.name ?? place.name).text
        if boss != nil {
            line = place.name.text
        } else if let hunt = guild.hunt {
            line = tr("Hunt, room \(min(hunt.room + 1, Hunt.length)) of \(Hunt.length)", "Chasse, salle \(min(hunt.room + 1, Hunt.length)) sur \(Hunt.length)")
        } else {
            line = step != nil ? tr("Step of the Rift", "Palier de la Faille") : Waypoint(floor: floor).full
        }
    }
}

/// Over the stage, on one line: how deep, where, and what is in the bag.
struct StageHUD: View {
    let store: GameStore
    let stage: StageModel
    @Environment(Navigator.self) private var navigator

    private var guild: GuildState { store.guild }
    private var isWaiting: Bool { if case .walk = stage.scene { !stage.isMoving } else { false } }

    var body: some View {
        let place = Whereabouts(guild, stage)
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                Text(place.number).font(Letters.figure(place.number.count > 4 ? 30 : 40)).foregroundStyle(place.isRift ? Ink.tide : Ink.bone).fixedSize().frame(height: 36)
                VStack(alignment: .leading, spacing: -1) {
                    Text(isWaiting ? tr("Waiting for your next prompt", "En attente de ton prochain prompt") : place.line).font(Letters.figure(13)).foregroundStyle(isWaiting ? Ink.lantern : Ink.bone.opacity(0.8)).lineLimit(1)
                    Text(place.title).font(Letters.title(18)).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 4)
                Purse(kind: .gold, amount: guild.gold)
                Purse(kind: .flask, amount: Double(max(0, guild.delve.flasks)))
                RoundButton(symbol: "gearshape.fill", label: tr("Settings", "Réglages"), size: 26) { navigator.open(.settings) }
            }
            Spacer(minLength: 0)
            NextRoom(guild: guild)
            RoomTrack(guild: guild)
        }
        .shadow(color: .black.opacity(0.55), radius: 4, y: 1)
        .padding(.horizontal, 16).padding(.top, 9).padding(.bottom, 8)
        .frame(height: StageView.size.height)
    }
}

/// What the next room still asks for, in tokens: the fuel gauge of the game.
struct NextRoom: View {
    let guild: GuildState

    var body: some View {
        let (paid, cost) = guild.rift.run.map { ($0.tokens, $0.cost) } ?? guild.hunt.map { ($0.tokens, $0.cost) } ?? (guild.delve.tokens, guild.delve.cost), left = max(0, cost - paid)
        HStack(spacing: 5) {
            Image(systemName: "flame.fill").font(.system(size: 9)).foregroundStyle(Ink.lantern)
            Text(tr("Next room in \(Numbers.short(left)) tokens", "Prochaine salle dans \(Numbers.short(left)) tokens")).font(Letters.figure(13.5)).monospacedDigit()
            Spacer(minLength: 0)
        }
        .padding(.bottom, 4).opacity(cost > 0 ? 1 : 0)
    }
}

/// The floor's rooms: crossed, under way, ahead.
struct RoomTrack: View {
    let guild: GuildState

    var body: some View {
        let delve = guild.delve
        HStack(spacing: 4) {
            if let run = guild.rift.run {
                Gauge(value: Double(run.tokens) / Double(max(1, run.cost)), color: Ink.tide, height: 4)
            } else if let hunt = guild.hunt {
                ForEach(0..<Hunt.length, id: \.self) { room in
                    Gauge(value: room < hunt.room ? 1 : room == hunt.room ? Double(hunt.tokens) / Double(max(1, hunt.cost)) : 0, color: room == Hunt.length - 1 ? Ink.coal : Ink.lantern, height: 4)
                }
            } else {
                ForEach(0..<DelveRules.rooms, id: \.self) { room in
                    let kind = Delver.roomKind(guild, floor: delve.floor, room: room), isFoe = kind == .boss || kind == .guardian
                    HStack(spacing: 5) {
                        Gauge(value: room < delve.room ? 1 : room == delve.room ? Double(delve.tokens) / Double(max(1, delve.cost)) : 0, color: isFoe ? Ink.coal : Ink.bone, height: 4)
                        if isFoe { Image(systemName: kind == .boss ? "crown.fill" : "shield.fill").font(.system(size: 9)).foregroundStyle(Ink.coal) }
                    }
                    .help(room < delve.room || isFoe ? kind.name.text : tr("Unknown room", "Salle inconnue"))
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(tr("Room \(delve.room + 1) of \(DelveRules.rooms)", "Salle \(delve.room + 1) sur \(DelveRules.rooms)"))
    }
}

/// Where the team is in its campaign: the region, the road to its boss, what beating it gives, and whether it should fall.
struct ObjectiveCard: View {
    let store: GameStore
    @Environment(\.frozen) private var frozen
    @Environment(Navigator.self) private var navigator

    private var guild: GuildState { store.guild }

    var body: some View {
        let monster = Delver.boss(guild), here = guild.waypoint, left = Biome.floors - here.step
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 2) { Text((here.campaign > 1 ? tr("Campaign \(Waypoint.roman(here.campaign)), region", "Campagne \(Waypoint.roman(here.campaign)), région") : tr("Region", "Région")) + tr(" \(here.region) of \(Biome.allCases.count)", " \(here.region) sur \(Biome.allCases.count)")).font(Letters.display).foregroundStyle(Ink.lantern); InfoButton(.boss) }
                    Text(here.biome.name.text).font(Letters.title(21)).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
                Button { navigator.open(.map) } label: { HStack(spacing: 6) { Image(systemName: "map.fill").font(.system(size: 11)); Text(tr("See the map", "Voir la carte")) } }.buttonStyle(.stone(.main)).fixedSize()
            }
            HStack(spacing: 8) {
                RegionRoad(guild: guild)
                ZStack(alignment: .bottom) {
                    Circle().fill(RadialGradient(colors: [guild.biome.light.opacity(0.5), guild.biome.light.opacity(0.08)], center: .center, startRadius: 4, endRadius: 36))
                    Performer(name: monster.art, scale: 1.25, flipped: true, frozen: frozen).offset(y: -5).frame(width: 68, height: 68, alignment: .bottom).clipShape(Circle())
                }
                .frame(width: 68, height: 68).overlay(Circle().strokeBorder(Ink.coal.opacity(0.8), lineWidth: 2))
                .overlay(alignment: .top) { Image(systemName: "crown.fill").font(.system(size: 13)).foregroundStyle(Ink.coal).shadow(color: .black, radius: 2).offset(y: -9) }
            }
            Text(left == 0 ? tr("\(monster.called.en.prefix(1).uppercased() + monster.called.en.dropFirst()) waits at the end of this step.", "\(monster.called.fr.prefix(1).uppercased() + monster.called.fr.dropFirst()) attend à la fin de cette étape.") : tr("\(left) more step\(left > 1 ? "s" : "") to \(monster.called.en), the boss.", "Encore \(left) étape\(left > 1 ? "s" : "") avant \(monster.called.fr), le boss."))
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: 18) {
                fact(tr("Chance to conquer it", "Chances de la conquérir")) { Text(store.forecast.map { Numbers.percent($0.camp * 100) } ?? "...") }
                if let worst = monster.family.affinities.max(by: { ($0.value, $1.key.rawValue) < ($1.value, $0.key.rawValue) }), worst.value > 0 {
                    fact(tr("Boss weak against", "Point faible du boss")) { HStack(spacing: 4) { Glyph(worst.key.rawValue, size: 15, color: worst.key.color); Text(worst.key.name.text) } }
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 7) { Image(systemName: "flag.fill").font(.system(size: 11)).foregroundStyle(Ink.gold); Text(tr("To win, for good: \(Campaign.prize(guild.bossFloor))", "À gagner, pour toujours : \(Campaign.prize(guild.bossFloor))")).foregroundStyle(Ink.gold).fixedSize(horizontal: false, vertical: true) }
            if guild.delve.setbacks > 0 {
                HStack(spacing: 2) {
                    Text(tr("Revenge after \(guild.delve.setbacks) defeat\(guild.delve.setbacks > 1 ? "s" : ""): +\(Int(Campaign.revengeDamage) * guild.delve.setbacks)% damage", "Revanche après \(guild.delve.setbacks) défaite\(guild.delve.setbacks > 1 ? "s" : "") : +\(Int(Campaign.revengeDamage) * guild.delve.setbacks) % de dégâts")).foregroundStyle(Ink.tide)
                    InfoButton(.revenge)
                }
            } else if guild.company.count < GuildState.companySize, guild.flameTotal > 0 {
                Text(tr("Only \(guild.company.count) in the team for now: summon heroes to fill it, and the odds go up.", "Ils ne sont que \(guild.company.count) pour l'instant : invoque des héros pour compléter l'équipe, et les chances montent.")).font(.system(size: 12)).foregroundStyle(Ink.lantern).fixedSize(horizontal: false, vertical: true)
            } else if let odds = store.forecast?.camp, odds < 0.5 {
                HStack(spacing: 2) {
                    Text(tr("A hard one. Make your team stronger, or let it try: each defeat makes it more dangerous.", "Il est coriace. Renforce ton équipe, ou laisse-la essayer : chaque défaite la rend plus dangereuse.")).font(.system(size: 12)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                    InfoButton(.revenge)
                }
            }
        }
        .slab(padding: 14)
    }

    private func fact(_ name: String, @ViewBuilder _ value: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 1) { Text(name).font(Letters.figure(13)).foregroundStyle(Ink.ash); value().font(Letters.display) }
    }
}

/// The ten steps of the region in a row: behind, under way, ahead, with the camps and the guardian.
struct RegionRoad: View {
    let guild: GuildState

    var body: some View {
        let step = guild.waypoint.step, share = (Double(guild.delve.room) + Double(guild.delve.tokens) / Double(max(1, guild.delve.cost))) / Double(DelveRules.rooms)
        Canvas { context, size in
            let gap = (size.width - 24) / Double(Biome.floors), top = size.height / 2 - 6
            func spot(_ k: Double) -> CGPoint { CGPoint(x: 13 + gap * k, y: top + 9 * sin(k * 1.15)) }
            func road(_ from: Double, _ to: Double) -> Path {
                var path = Path()
                path.move(to: spot(from))
                for t in stride(from: from, through: to, by: 0.1) { path.addLine(to: spot(t)) }
                path.addLine(to: spot(to))
                return path
            }
            let now = Double(step - 1) + share
            context.stroke(road(0, Double(Biome.floors)), with: .color(Ink.ledge), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            if now > 0 { context.stroke(road(0, now), with: .color(Ink.gold), style: StrokeStyle(lineWidth: 4, lineCap: .round)) }
            for k in 0..<Biome.floors {
                let place = spot(Double(k)), isPast = k + 1 < step, isHere = k + 1 == step, side: Double = isHere ? 20 : 13
                let box = CGRect(x: place.x - side / 2, y: place.y - side / 2, width: side, height: side)
                context.fill(Path(ellipseIn: box), with: .color(isPast ? Ink.gold : isHere ? Ink.lantern : Color(hex: 0x3A4052)))
                context.draw(Text("\(k + 1)").font(isHere ? Letters.figure(14) : Letters.tiny).foregroundStyle(isPast || isHere ? Ink.pit : Ink.ash), at: place)
                let symbol: String? = k == Campaign.bivouac - 1 ? "shield.fill" : k == 0 || (k == Campaign.bivouac && guild.waypoint.campaign == 1) ? "tent.fill" : nil
                if let symbol { context.draw(Text(Image(systemName: symbol)).font(.system(size: 9)).foregroundStyle(k == Campaign.bivouac - 1 ? Ink.coal : Ink.ash), at: CGPoint(x: place.x, y: place.y + (isHere ? 18 : 15))) }
            }
        }
        .frame(height: 62)
        .accessibilityElement().accessibilityLabel(guild.waypoint.full)
        .help(tr("Shield: the guardian. Tents: where the team comes back after a defeat.", "Bouclier : le gardien. Tentes : là où l'équipe revient après une défaite."))
    }
}

/// Everything that waits for the player, one line each, and where to go for it.
struct DecisionList: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let guild = store.guild, open = Decision.open(guild), waiting = open.filter(\.isWaiting).count
        VStack(alignment: .leading, spacing: 8) {
            Heading(tr("Your call", "À toi de décider")) {
                if waiting > 0 { Text("\(waiting)").font(Letters.display).foregroundStyle(Ink.pit).frame(minWidth: 22).frame(height: 22).background(Ink.lantern, in: Capsule()) }
            }
            if open.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 18)).foregroundStyle(Ink.tide)
                    Text(tr("Nothing to decide. Your team goes on by itself, come back later.", "Rien à décider. Ton équipe avance toute seule, reviens plus tard.")).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                }
                .slab()
            }
            ForEach(open) { decision in
                let look = look(decision, guild)
                Button { navigator.decide(decision, guild) } label: {
                    HStack(spacing: 12) {
                        look.icon.frame(width: 42, height: 42)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(look.title).font(Letters.display).lineLimit(1).minimumScaleFactor(0.8)
                            Text(look.line).font(.system(size: 11.5)).foregroundStyle(Ink.ash).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(decision.isWaiting ? Ink.lantern : Ink.dust)
                    }
                    .slab(decision.isWaiting ? Ink.ledge : Ink.slab, padding: 10)
                }
                .buttonStyle(.block)
            }
            // Already answered, still time to change.
            if guild.hunt == nil, guild.rift.run == nil, let fork = guild.delve.fork, let route = fork.choice.flatMap({ Route.byID[$0] }) {
                Button { navigator.open(.path) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 17)).foregroundStyle(Ink.tide).frame(width: 42)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("Next path: \(route.name.en)", "Prochain chemin : \(route.name.fr)")).font(Letters.display).lineLimit(1).minimumScaleFactor(0.8)
                            Text(tr("Chosen for \(Waypoint(floor: fork.floor).stretch(Route.length))", "Choisi pour les \(Waypoint(floor: fork.floor).stretch(Route.length))")).font(.system(size: 11.5)).foregroundStyle(Ink.ash)
                        }
                        Spacer(minLength: 4)
                        Text(tr("Change", "Modifier")).font(Letters.figure(14)).foregroundStyle(Ink.ash)
                    }
                    .slab(padding: 10)
                }
                .buttonStyle(.block)
            }
            if waiting > 0, guild.steward.decides {
                HStack(spacing: 2) { Text(tr("Too busy? The game ends up choosing for you.", "Pas le temps ? Le jeu finit par choisir pour toi.")).font(Letters.small).foregroundStyle(Ink.dust); InfoButton(.autopilot) }
            }
        }
    }

    private func look(_ decision: Decision, _ guild: GuildState) -> (icon: AnyView, title: String, line: String) {
        switch decision {
        case .greet(let n): return (AnyView(TopicIcon(topic: .awakening, size: 42)), n == 1 ? tr("A hero has come", "Un héros est arrivé") : tr("\(n) heroes have come", "\(n) héros sont arrivés"), tr("Discover who answered your flame", "Découvre qui a répondu à ta flamme"))
        case .summon(let n): return (AnyView(FlameIcon(grade: Flame.allCases.last { guild.count($0) > 0 } ?? .plain, size: 42)), tr("Summon a hero", "Invoquer un héros"), n == 1 ? tr("You have a flame: it brings one hero", "Tu as une flamme : elle amène un héros") : tr("You have \(n) flames: each brings one hero", "Tu as \(n) flammes : chacune amène un héros"))
        case .blessing: return (AnyView(TopicIcon(topic: .blessing, size: 42)), tr("Choose a blessing", "Choisir une bénédiction"), tr("A bonus for the whole team, for this region", "Un bonus pour toute l'équipe, pour cette région"))
        case .path(let floor): return (AnyView(TopicIcon(topic: .path, size: 42)), tr("Choose the next path", "Choisir le prochain chemin"), tr("For \(Waypoint(floor: floor).stretch(Route.length)): safer, or richer?", "Pour les \(Waypoint(floor: floor).stretch(Route.length)) : plus sûr, ou plus riche ?"))
        case .relic: return (AnyView(TopicIcon(topic: .relic, size: 42)), tr("Choose a relic", "Choisir une relique"), tr("Three found on a boss, you keep one", "Trois trouvées sur un boss, tu en gardes une"))
        case .talent(let id):
            let hero = guild.hero(id)
            return (AnyView(hero.map { Portrait(figure: $0.figure, size: 42) }), tr("Choose a talent for \(hero?.name ?? "")", "Choisir un talent pour \(hero?.name ?? "")"), tr("New level reached: one strength out of three", "Nouveau palier atteint : un atout parmi trois"))
        case .training:
            let next = guild.promising.first
            return (AnyView(TopicIcon(topic: .training, size: 42)), tr("Choose who trains", "Choisir qui s'entraîne"), next.map { tr("\($0.hero.name) would be worth it", "\($0.hero.name) vaudrait le coup") } ?? "")
        case .building(let building): return (AnyView(Pixels(building.icon, size: 36)), tr("Improve a building", "Améliorer un bâtiment"), tr("You have enough gold for: \(building.name.en)", "Tu as assez d'or pour : \(building.name.fr)"))
        }
    }
}

/// The day's three goals, and the flame behind them.
struct MissionCard: View {
    let store: GameStore

    var body: some View {
        let guild = store.guild, done = guild.board.bounties.filter(\.isPaid).count, gold = Numbers.short(Delver.bountyGold(guild))
        if !guild.board.bounties.isEmpty {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 2) { Text(tr("Today's missions", "Missions du jour")).font(Letters.heading); InfoButton(.missions); Spacer(); Text("\(done) / \(guild.board.bounties.count)").font(Letters.display).foregroundStyle(Ink.ash) }
                ForEach(guild.board.bounties) { bounty in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 7) {
                            Image(systemName: bounty.isPaid ? "checkmark.circle.fill" : "circle").font(.system(size: 14)).foregroundStyle(bounty.isPaid ? Ink.tide : Ink.dust)
                            Text(bounty.text).foregroundStyle(bounty.isPaid ? Ink.ash : Ink.bone)
                            Spacer()
                            if bounty.isPaid { Text(tr("Done", "Faite")).font(Letters.figure(14)).foregroundStyle(Ink.tide) } else { Text("\(Numbers.short(bounty.progress)) / \(Numbers.short(bounty.target))").font(Letters.figure(15)).foregroundStyle(Ink.ash); Amount(icon: "icon/gold", text: "+\(gold)", color: Ink.gold) }
                        }
                        if !bounty.isPaid { Gauge(value: Double(bounty.progress) / Double(max(1, bounty.target)), height: 4).padding(.leading, 21) }
                    }
                }
                HStack(spacing: 8) {
                    FlameIcon(grade: .plain, size: 32)
                    Text(guild.board.isBonusPaid ? tr("All done: flame received. New missions tomorrow.", "Tout est fait : flamme reçue. Nouvelles missions demain.") : tr("Finish all three: a flame, so a hero to summon.", "Finis les trois : une flamme, donc un héros à invoquer."))
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.lantern).fixedSize(horizontal: false, vertical: true)
                }
            }
            .slab(padding: 14)
        }
    }
}

/// How many things weigh on the team, and the way to them.
struct EffectsRow: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let effects = ActiveEffect.current(store.guild, at: store.now), good = effects.flatMap(\.facts).filter(\.isGood).count, bad = effects.flatMap(\.facts).count - good
        Button { navigator.open(.effects) } label: {
            HStack(spacing: 12) {
                TopicIcon(topic: .effects, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("Current effects", "Effets en cours")).font(Letters.display)
                    HStack(spacing: 4) {
                        Mark(isGood: true); Text(tr("\(good) help your team", good > 1 ? "\(good) aident ton équipe" : "\(good) aide ton équipe"))
                        if bad > 0 { Mark(isGood: false).padding(.leading, 6); Text(tr("\(bad) hinder it", bad > 1 ? "\(bad) la gênent" : "\(bad) la gêne")) }
                    }
                    .font(.system(size: 11.5)).foregroundStyle(Ink.ash)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(Ink.dust)
            }
            .slab(padding: 10)
        }
        .buttonStyle(.block)
    }
}

/// One thing that weighs on the team: where it comes from, what it does, until when.
struct ActiveEffect: Identifiable {
    let id: String
    let source: String
    let name: String
    let until: String
    let facts: [(isGood: Bool, text: String)]

    static func facts(_ perks: [Perk]) -> [(isGood: Bool, text: String)] { perks.map { ($0.isBoon, $0.text()) } }

    static func current(_ guild: GuildState, at date: Date) -> [ActiveEffect] {
        var out: [ActiveEffect] = []
        for omen in Omen.pair(week: Omen.week(of: date)) {
            out.append(ActiveEffect(id: "omen." + omen.id, source: tr("This week, for every player", "Cette semaine, pour tous les joueurs"), name: omen.name.text, until: tr("Until Sunday", "Jusqu'à dimanche"), facts: facts(omen.perks)))
        }
        if guild.rift.run != nil {
            out.append(ActiveEffect(id: "rift", source: tr("The Rift's rules", "Les règles de la Faille"), name: tr("The Rift", "La Faille"), until: tr("Until the team leaves", "Jusqu'à la sortie"), facts: facts(Rift.twists(week: Omen.week(of: date)))))
            return out
        }
        if let route = guild.delve.route.flatMap({ Route.byID[$0] }), let end = guild.delve.fork?.floor {
            out.append(ActiveEffect(id: "route", source: tr("Path you are on", "Chemin suivi"), name: route.name.text, until: tr("Until step \(Waypoint(floor: end - 1).step)", "Jusqu'à l'étape \(Waypoint(floor: end - 1).step)"), facts: route.facts))
        }
        if guild.delve.setbacks > 0 {
            out.append(ActiveEffect(id: "revenge", source: tr("After \(guild.delve.setbacks) defeat\(guild.delve.setbacks > 1 ? "s" : "")", "Après \(guild.delve.setbacks) défaite\(guild.delve.setbacks > 1 ? "s" : "")"), name: tr("Revenge", "Revanche"), until: tr("Until the boss falls", "Jusqu'à la chute du boss"), facts: facts(Campaign.revenge(setbacks: guild.delve.setbacks))))
        }
        let faith = Hall.boonFactor(guild.level(.chapel))
        for (i, boon) in guild.delve.boons.compactMap({ Boon.byID[$0] }).enumerated() {
            out.append(ActiveEffect(id: "boon\(i)", source: tr("Blessing", "Bénédiction"), name: boon.name.text, until: tr("Until the boss falls", "Jusqu'à la chute du boss"), facts: facts(boon.perks.map { $0.scaled(faith) })))
        }
        return out
    }
}

struct EffectsPage: View {
    let store: GameStore

    var body: some View {
        PageFrame(title: tr("Current effects", "Effets en cours"), scene: store.guild.biome.scene, purpose: tr("What helps or hinders your team right now. Relics, items and buildings count too: they are always on.", "Ce qui aide ou gêne ton équipe en ce moment. Les reliques, les objets et les bâtiments comptent en plus : eux agissent toujours.")) {
            ForEach(ActiveEffect.current(store.guild, at: store.now)) { effect in
                VStack(alignment: .leading, spacing: 6) {
                    HStack { Text(effect.source).font(Letters.figure(13)).foregroundStyle(Ink.lantern); Spacer(); Text(effect.until).font(Letters.figure(13)).foregroundStyle(Ink.ash) }
                    Text(effect.name).font(Letters.title(18))
                    ForEach(Array(effect.facts.enumerated()), id: \.offset) { FactLine(isGood: $1.isGood, text: $1.text) }
                }
                .slab(padding: 14)
            }
        }
    }
}

/// The way to the Rift, or how far it still is.
struct RiftEntry: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let guild = store.guild, rift = guild.rift, next = (rift.rewarded / 5 + 1) * 5
        if guild.bestEver < Rift.opensAt {
            LockedRow(title: tr("Daily challenge: the Rift", "Défi du jour : la Faille"), line: tr("Harder and harder fights, for rewards", "Des combats de plus en plus durs, pour des récompenses"), floor: Rift.opensAt, reached: guild.bestEver, topic: .rift)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 2) { Text(tr("Daily challenge: the Rift", "Défi du jour : la Faille")).font(Letters.title(20)); InfoButton(.rift); Spacer() }
                Text(tr("Harder and harder fights, until your team falls. Nothing is lost.", "Des combats de plus en plus durs, jusqu'à ce que ton équipe tombe. Rien n'est perdu.")).fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("Your best this week: step \(rift.best)", "Ton record cette semaine : palier \(rift.best)")).font(Letters.figure(14)).foregroundStyle(Ink.bone.opacity(0.85))
                        if let reward = Rift.reward(step: next) { Text(tr("Reward at step \(next): ", "Récompense au palier \(next) : ") + RiftEntry.name(reward)).font(Letters.figure(14)).foregroundStyle(Ink.lantern) }
                    }
                    Spacer()
                    Button(store.canEnterRift ? tr("Enter", "Y aller") : guild.hunt != nil ? tr("After the hunt", "Après la chasse") : tr("Tomorrow", "Demain")) { store.enterRift() }.buttonStyle(.stone(.main)).disabled(!store.canEnterRift)
                }
            }
            .door("place/abyss", isOpen: true)
        }
    }

    static func name(_ reward: Rift.Reward) -> String {
        switch reward {
        case .flame(let grade): Perk.lowered(grade.name.text)
        case .relic: tr("a relic to choose", "une relique au choix")
        case .crests(let count): tr("\(count) crests", "\(count) écussons")
        }
    }
}

/// The whole game in three steps, until they are read.
struct WelcomeCard: View {
    let dismiss: () -> Void
    @Environment(Navigator.self) private var navigator

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text(tr("Welcome! The game in three steps", "Bienvenue ! Le jeu en trois étapes")).font(Letters.title(20))
            step(1, tr("You code, they move forward", "Tu codes, ils avancent"), tr("The tokens your tools use move your team along the map, region after region.", "Les tokens de tes outils font avancer ton équipe sur la carte, région après région."))
            step(2, tr("They manage on their own", "Ils se débrouillent seuls"), tr("Fights, loot, items: everything happens by itself, even when this is closed.", "Combats, butin, équipement : tout se fait tout seul, même fenêtre fermée."))
            step(3, tr("You come back to decide", "Tu reviens décider"), tr("What needs you is listed here, under \"Your call\". Start by summoning your first heroes.", "Ce qui a besoin de toi est listé ici, sous \"À toi de décider\". Commence par invoquer tes premiers héros."))
            HStack {
                Button(tr("Summon a hero", "Invoquer un héros")) { dismiss(); navigator.go(.call) }.buttonStyle(.stone(.main))
                Button(tr("Got it", "Compris"), action: dismiss).buttonStyle(.stone)
            }
        }
        .slab(Ink.ledge, padding: 16)
    }

    private func step(_ number: Int, _ title: String, _ line: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Text("\(number)").font(Letters.display).foregroundStyle(Ink.pit).frame(width: 24, height: 24).background(Ink.lantern, in: Circle())
            VStack(alignment: .leading, spacing: 2) { Text(title).font(Letters.display); Text(line).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true) }
        }
    }
}

/// What happened while nobody looked.
struct RecapCard: View {
    let recap: Recap
    let dismiss: () -> Void
    @Environment(Navigator.self) private var navigator

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text(tr("While you were away", "Pendant ton absence")).font(Letters.title(20))
                Spacer()
                RoundButton(symbol: "xmark", label: tr("Close", "Fermer"), size: 24, action: dismiss)
            }
            HStack(alignment: .top, spacing: 20) {
                fact(tr("On the map", "Sur la carte"), recap.to > recap.from ? "\(Waypoint(floor: recap.from).text) → \(Waypoint(floor: recap.to).text)" : Waypoint(floor: recap.to).text)
                fact(tr("Rooms crossed", "Salles traversées"), "\(recap.rooms)")
                if recap.gold > 0 { fact(tr("Gold", "Or"), "+" + Numbers.short(recap.gold)) }
                if recap.defeats > 0 { fact(tr("Defeats", "Défaites"), "\(recap.defeats)", Ink.coal) }
            }
            ForEach(recap.bosses.prefix(2), id: \.self) { boss in if let name = Monster.byID[boss]?.name { line("crown.fill", tr("Boss beaten: \(name.en)", "Boss vaincu : \(name.fr)")) } }
            if let best = recap.levels.max(by: { ($0.value, $1.key) < ($1.value, $0.key) }) { line("arrow.up.circle.fill", tr("\(best.key) is now level \(best.value)", "\(best.key) est maintenant niveau \(best.value)")) }
            if !recap.items.isEmpty {
                Text(tr("Best finds", "Meilleures trouvailles")).font(Letters.figure(13)).foregroundStyle(Ink.ash)
                HStack(spacing: 6) { ForEach(recap.items.prefix(6)) { item in Button { navigator.go(.team, .item(item.id)) } label: { ItemTile(item: item, size: 50) }.buttonStyle(.block).help(item.name) } }
            }
        }
        .slab(Ink.ledge, padding: 16)
    }

    private func fact(_ name: String, _ value: String, _ color: Color = Ink.bone) -> some View {
        VStack(alignment: .leading, spacing: 0) { Text(value).font(Letters.figure(22)).foregroundStyle(color); Text(name).font(Letters.figure(12)).foregroundStyle(Ink.ash) }
    }

    private func line(_ symbol: String, _ text: String) -> some View { HStack(spacing: 8) { Image(systemName: symbol).font(.system(size: 12)).foregroundStyle(Ink.lantern).frame(width: 16); Text(text) } }
}

/// The ways ahead, compared on what matters: how dangerous, how rich.
struct PathPage: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let guild = store.guild
        if let fork = guild.delve.fork {
            let left = fork.floor - guild.delve.floor, advised = StewardMind.route(fork.options, stance: .steady, vigor: 1)
            PageFrame(title: tr("The next path", "Le prochain chemin"), scene: guild.biome.scene,
                      purpose: tr("The way splits at step \(Waypoint(floor: fork.floor).step)\(left > 0 ? ", in \(left) step\(left > 1 ? "s" : "")" : ""). The path you choose lasts \(Route.length) steps.", "La route se sépare à l'étape \(Waypoint(floor: fork.floor).step)\(left > 0 ? ", dans \(left) étape\(left > 1 ? "s" : "")" : ""). Le chemin choisi dure \(Route.length) étapes."), topic: .path) {
                ForEach(fork.options, id: \.self) { id in if let route = Route.byID[id] { card(route, isOn: fork.choice == id, isAdvised: advised == id) } }
                VStack(alignment: .leading, spacing: 8) {
                    Text(tr("If you do not choose, the game takes:", "Si tu ne choisis pas, le jeu prend :")).foregroundStyle(Ink.ash)
                    Choice(options: Stance.allCases.map { ($0, $0.name.text) }, selection: Binding(get: { guild.steward.stance }, set: { stance in store.setSteward { $0.stance = stance } }))
                }
                .padding(.top, 8)
            }
        } else { Color.clear.onAppear { navigator.back() } }
    }

    private func card(_ route: Route, isOn: Bool, isAdvised: Bool) -> some View {
        Button { if !isOn { store.chooseRoute(route.id) }; navigator.back() } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Pixels(route.icon, size: 44)
                    VStack(alignment: .leading, spacing: 3) { Text(route.name.text).font(Letters.title(18)); if isAdvised { AdviceTag() } }
                    Spacer(minLength: 0)
                    Image(systemName: isOn ? "checkmark.circle.fill" : "circle").font(.system(size: 19)).foregroundStyle(isOn ? Ink.lantern : Ink.dust)
                }
                HStack(spacing: 28) {
                    Level3(name: tr("Danger", "Danger"), word: Route.danger(route.risk).text, value: route.risk, color: Ink.coal)
                    Level3(name: tr("Loot", "Butin"), word: Route.loot(route.reward).text, value: route.reward, color: Ink.tide)
                }
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(route.facts.enumerated()), id: \.offset) { FactLine(isGood: $1.isGood, text: $1.text) }
                }
            }
            .slab(isOn ? Ink.ledge : Ink.slab, edge: isOn ? Ink.lantern : .clear, padding: 14)
        }
        .buttonStyle(.block)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// One blessing out of a few.
struct BlessingPage: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let guild = store.guild, offer = guild.delve.boonOffer
        if offer.isEmpty { Color.clear.onAppear { navigator.back() } } else {
            let advised = StewardMind.boon(offer, for: guild), strength = Hall.boonFactor(guild.level(.chapel))
            PageFrame(title: tr("Choose a blessing", "Choisis une bénédiction"), scene: "dawn",
                      purpose: tr("One bonus for the whole team. It lasts until the boss of the region falls, or until the team loses.", "Un bonus pour toute l'équipe. Il dure jusqu'à ce que le boss de la région tombe, ou que l'équipe perde."), topic: .blessing) {
                ForEach(offer, id: \.self) { id in
                    if let boon = Boon.byID[id] {
                        Button { store.chooseBoon(id); navigator.back() } label: {
                            HStack(alignment: .center, spacing: 14) {
                                Pixels(boon.icon, size: 52)
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 8) { Text(boon.name.text).font(Letters.title(18)); if id == advised { AdviceTag() } }
                                    ForEach(Array(boon.perks.enumerated()), id: \.offset) { PerkLine(perk: $1.scaled(strength)) }
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(Ink.dust)
                            }
                            .slab(Ink.ledge, padding: 14)
                        }
                        .buttonStyle(.block)
                    }
                }
            }
        }
    }
}

struct RiftCard: View {
    let store: GameStore

    var body: some View {
        let run = store.guild.rift.run
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 2) { Text(tr("In the Rift", "Dans la Faille")).font(Letters.title(20)); InfoButton(.rift); Spacer(); Button(tr("Leave", "Sortir")) { store.leaveRift() }.buttonStyle(.stone) }
            Text(tr("Step \((run?.step ?? 0) + 1). Best this week: \(store.guild.rift.best).", "Palier \((run?.step ?? 0) + 1). Record de la semaine : \(store.guild.rift.best).")).font(Letters.display).foregroundStyle(Ink.tide)
            Text(tr("Each fight is harder than the last. When your team falls, it goes back to the adventure: nothing is lost.", "Chaque combat est plus dur que le précédent. Quand ton équipe tombe, elle reprend l'aventure : rien n'est perdu.")).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
        }
        .slab(padding: 14)
    }
}

struct HuntCard: View {
    let store: GameStore
    let hunt: HuntRun

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack { Text(tr("Hunting: \(hunt.biome.name.en)", "En chasse : \(hunt.biome.name.fr)")).font(Letters.title(19)).lineLimit(1).minimumScaleFactor(0.7); Spacer(); Button(tr("Stop", "Arrêter")) { store.leaveHunt() }.buttonStyle(.stone) }
            Text(tr("\(Hunt.length) rooms to fill the bestiary: rare creatures come three times as often. The adventure goes on right after, in \(store.guild.waypoint.text).", "\(Hunt.length) salles pour remplir le bestiaire : les créatures rares viennent trois fois plus souvent. L'aventure reprend juste après, en \(store.guild.waypoint.text)."))
                .foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 6) {
                ForEach(Bestiary.creatures(of: hunt.biome)) { monster in
                    let isKnown = store.guild.tally.kills[monster.id] != nil
                    Pixels(monster.art, size: 46).sheen(isKnown ? .plain : .shadow).opacity(isKnown ? 1 : 0.6)
                }
            }
        }
        .slab(padding: 14)
    }
}

/// One thing that happened: what, with whom, and what it gave.
struct JournalRow: View {
    let entry: LogEntry
    let store: GameStore
    var stage: StageModel?
    var showsFloor = true
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let detail = LogText.detail(entry, guild: store.guild)
        HStack(alignment: .top, spacing: 11) {
            ZStack {
                Circle().fill(Ink.slab)
                if let figure = LogText.who(entry) { Circle().fill(figure.rarity.backdrop) }
                Pixels(LogText.icon(entry), size: 32)
            }
            .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(LogText.title(entry)).font(Letters.display).foregroundStyle(LogText.isBad(entry) ? Ink.coal : Ink.bone)
                    if showsFloor { Text(Waypoint(floor: entry.floor).text).font(Letters.figure(13)).foregroundStyle(Ink.dust) }
                }
                if !detail.isEmpty { Text(detail).font(.system(size: 12)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true) }
                if case .room(let room) = entry.kind { gains(room) }
            }
            Spacer(minLength: 4)
            if let record = store.battles.first(where: { $0.id == entry.id }), let stage {
                Button { navigator.go(.descent); stage.watch(record, store) } label: { HStack(spacing: 4) { Image(systemName: "play.fill").font(.system(size: 8)); Text(tr("Watch", "Revoir")) } }.buttonStyle(.stone(.quiet))
            }
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder private func gains(_ room: RoomReport) -> some View {
        let g = room.gains
        if g.gold > 0 || g.essence > 0 || g.crests > 0 || !g.flames.isEmpty {
            HStack(spacing: 10) {
                if g.gold > 0 { Amount(icon: "icon/gold", text: "+" + Numbers.short(g.gold), color: Ink.gold) }
                if g.essence > 0 { Amount(icon: "icon/essence", text: "+" + Numbers.short(g.essence), color: Ink.essence) }
                if g.crests > 0 { Amount(icon: "icon/crest", text: "+\(g.crests)", color: Ink.tide) }
                ForEach(g.flames, id: \.self) { grade in HStack(spacing: 2) { FlameIcon(grade: Flame(rawValue: grade) ?? .plain, size: 18); Text(Flame(rawValue: grade)?.name.text ?? "").font(Letters.figure(14)).foregroundStyle(Ink.lantern) } }
            }
        }
        ForEach(g.items.prefix(3)) { item in
            HStack(spacing: 5) { Pixels(item.icon, size: 18); Text(item.name).font(Letters.figure(14)).foregroundStyle(item.rarity.color).lineLimit(1); Stars(rarity: item.rarity, size: 6) }
        }
        ForEach(room.variants.sorted { $0.key < $1.key }, id: \.key) { id, variant in Text("\(Monster.byID[id]?.name.text ?? "") (\(Perk.lowered(variant.name.text)))").font(Letters.figure(14)).foregroundStyle(Ink.gold) }
        if !room.levels.isEmpty {
            let who = room.levels.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { "\($0.key) (\($0.value))" }.joined(separator: ", ")
            HStack(alignment: .firstTextBaseline, spacing: 4) { Image(systemName: "arrow.up.circle.fill").font(.system(size: 10)); Text(tr("Level up: \(who)", "Niveau supérieur : \(who)")).font(Letters.figure(14)).fixedSize(horizontal: false, vertical: true) }.foregroundStyle(Ink.tide)
        }
    }
}

/// All that happened, floor by floor.
struct JournalPage: View {
    let store: GameStore
    let stage: StageModel

    /// Entries in a row on the same floor, the latest first.
    private var floors: [(id: Int, floor: Int, entries: [LogEntry])] {
        var out: [(id: Int, floor: Int, entries: [LogEntry])] = []
        for entry in store.guild.journal.reversed() {
            if out.last?.floor == entry.floor { out[out.count - 1].entries.append(entry) } else { out.append((entry.id, entry.floor, [entry])) }
        }
        return out
    }

    var body: some View {
        PageFrame(title: tr("Journal", "Journal"), scene: store.guild.biome.scene, purpose: tr("What your team went through, the latest first.", "Ce que ton équipe a vécu, le plus récent en premier.")) {
            LazyVStack(alignment: .leading, spacing: 4) {
                ForEach(floors, id: \.id) { part in
                    Text(Waypoint(floor: part.floor).full).font(Letters.heading).padding(.top, 8)
                    ForEach(part.entries) { JournalRow(entry: $0, store: store, stage: stage, showsFloor: false) }
                }
            }
        }
    }
}
