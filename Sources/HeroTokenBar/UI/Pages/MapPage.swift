import SwiftUI

/// The whole campaign on one long map: thirteen painted regions, a road through them, and the team on it.
struct MapPage: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator

    private var guild: GuildState { store.guild }

    var body: some View {
        let here = guild.waypoint, won = here.region - 1
        ScrollViewReader { reader in
            ScrollView(.vertical) { WorldMap(store: store).padding(.bottom, TabBar.height) }
                .scrollIndicators(.never)
                .onAppear { reader.scrollTo(here.region, anchor: UnitPoint(x: 0.5, y: 0.42)) }
        }
        .overlay(alignment: .top) {
            VStack(spacing: 7) {
                HStack(spacing: 10) {
                    RoundButton(symbol: "chevron.left", label: tr("Back", "Retour")) { navigator.back() }.keyboardShortcut(.cancelAction)
                    Text(tr("Campaign \(Waypoint.roman(here.campaign))", "Campagne \(Waypoint.roman(here.campaign))")).font(Letters.title(27)).accessibilityAddTraits(.isHeader)
                    InfoButton(.boss).padding(.leading, -4)
                    Spacer(minLength: 4)
                    Text(tr("\(won) of \(Biome.allCases.count) conquered", won > 1 ? "\(won) conquises sur \(Biome.allCases.count)" : "\(won) conquise sur \(Biome.allCases.count)")).font(Letters.display).foregroundStyle(Ink.gold)
                }
                Gauge(value: Double((here.region - 1) * Biome.floors + here.step - 1) / Double(Campaign.floors), color: Ink.gold, height: 4)
            }
            .padding(.horizontal, 16).padding(.top, 13).padding(.bottom, 22)
            .background(LinearGradient(stops: [.init(color: Ink.pit.opacity(0.95), location: 0), .init(color: Ink.pit.opacity(0.82), location: 0.6), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
        }
        .background(Ink.pit)
    }
}

/// The regions from the first to the last, each melting into the next.
struct WorldMap: View {
    let store: GameStore

    static let top: CGFloat = 84, end: CGFloat = 96, height = top + CGFloat(Biome.allCases.count) * RegionBand.height + end

    var body: some View {
        let here = store.guild.waypoint
        VStack(spacing: 0) {
            Color.clear.frame(height: WorldMap.top)
            ForEach(1...Biome.allCases.count, id: \.self) { region in RegionBand(store: store, region: region).id(region) }
            VStack(spacing: 4) {
                Image(systemName: "arrow.trianglehead.2.clockwise").font(.system(size: 15, weight: .semibold)).foregroundStyle(Ink.ash)
                Text(tr("Then campaign \(Waypoint.roman(here.campaign + 1)): the same road, harder, and every bonus to win once more.", "Ensuite, la campagne \(Waypoint.roman(here.campaign + 1)) : la même route, en plus dur, et tous les bonus à gagner encore une fois."))
                    .foregroundStyle(Ink.ash).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 50).frame(height: WorldMap.end)
        }
        .frame(width: PanelView.size.width)
        .background(alignment: .top) {
            VStack(spacing: 0) {
                Color.clear.frame(height: WorldMap.top)
                ForEach(1...Biome.allCases.count, id: \.self) { region in ground(region, isOpen: region <= here.region) }
            }
        }
    }

    /// A painted place, wider than its share so that it fades into its neighbours; those ahead lie in the dark.
    private func ground(_ region: Int, isOpen: Bool) -> some View {
        let biome = Biome.allCases[region - 1], bleed: CGFloat = 44, isFirst = region == 1, isLast = region == Biome.allCases.count
        // The first one goes up under the title, the last one down to the end.
        let above = isFirst ? WorldMap.top : bleed, below = isLast ? WorldMap.end : bleed
        return Color.clear.frame(height: RegionBand.height).overlay(alignment: .top) {
            ZStack {
                Scene(biome.scene)
                if !isOpen { biome.deep.opacity(0.62) }
                LinearGradient(colors: [Ink.pit.opacity(0.62), Ink.pit.opacity(0.1), Ink.pit.opacity(0.34)], startPoint: .top, endPoint: .bottom)
            }
            .frame(width: PanelView.size.width, height: RegionBand.height + above + below)
            .mask(LinearGradient(stops: [.init(color: isFirst ? .black : .clear, location: 0), .init(color: .black, location: 0.24), .init(color: .black, location: 0.8), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
            .offset(y: -above)
        }
    }
}

/// One region: its name, what it gives, the ten steps and the boss.
struct RegionBand: View {
    let store: GameStore
    /// From 1.
    let region: Int
    @Environment(Navigator.self) private var navigator
    @Environment(\.frozen) private var frozen

    static let height: CGFloat = 236

    private var guild: GuildState { store.guild }
    private var biome: Biome { Biome.allCases[region - 1] }
    private var here: Waypoint { guild.waypoint }
    private var isWon: Bool { region < here.region }
    private var isHere: Bool { region == here.region }
    /// The last floor of the region, in this campaign.
    private var bossFloor: Int { ((here.campaign - 1) * Biome.allCases.count + region) * Biome.floors }
    /// Every other region is crossed from right to left.
    private var isBack: Bool { region % 2 == 0 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // A shade under the words, whatever was painted there.
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: Ink.pit.opacity(0.55), location: 0.2), .init(color: Ink.pit.opacity(0.5), location: 0.65), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom).frame(height: 118)
            Canvas { context, _ in paintRoad(context) }
            marks
            boss
            title
            if isHere { team }
        }
        .frame(width: PanelView.size.width, height: RegionBand.height)
    }

    // MARK: The road

    /// Where a step is, from 0 to 9, and what is between two of them.
    private func spot(_ k: Double) -> CGPoint {
        let x = 46 + 33.5 * k, y = 122 + 5.4 * k + 13 * sin(k * 1.3)
        return CGPoint(x: isBack ? PanelView.size.width - x : x, y: y)
    }

    private static let bossSpot = 9.0

    private func paintRoad(_ context: GraphicsContext) {
        // On the left, it goes through the number of the region below.
        let edge = isBack ? 31.0 : PanelView.size.width - 31, entry = isBack ? PanelView.size.width - 31 : 31, boss = spot(RegionBand.bossSpot)
        var whole = Path(), done = Path()
        // In from the boss above, out toward the one below.
        if region > 1 {
            whole.move(to: CGPoint(x: entry, y: 0))
            whole.addLine(to: CGPoint(x: entry, y: 80))
            whole.addQuadCurve(to: spot(0), control: CGPoint(x: entry, y: spot(0).y - 8))
            done = whole
        } else {
            whole.move(to: spot(0))
            done.move(to: spot(0))
        }
        let share = (Double(guild.delve.room) + Double(guild.delve.tokens) / Double(max(1, guild.delve.cost))) / Double(DelveRules.rooms), now = isWon ? RegionBand.bossSpot : isHere ? min(RegionBand.bossSpot, Double(here.step - 1) + share) : -1
        for t in stride(from: 0.0, through: RegionBand.bossSpot, by: 0.1) {
            whole.addLine(to: spot(t))
            if t <= now { done.addLine(to: spot(t)) }
        }
        if region < Biome.allCases.count {
            whole.addQuadCurve(to: CGPoint(x: edge, y: RegionBand.height), control: CGPoint(x: edge, y: boss.y + 22))
            if isWon { done.addQuadCurve(to: CGPoint(x: edge, y: RegionBand.height), control: CGPoint(x: edge, y: boss.y + 22)) }
        }
        context.stroke(whole, with: .color(.black.opacity(0.5)), style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
        context.stroke(whole, with: .color(Ink.bone.opacity(isWon || isHere ? 0.5 : 0.22)), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round, dash: [1, 8]))
        if now >= 0 {
            context.stroke(done, with: .color(Ink.gold.opacity(0.35)), style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
            context.stroke(done, with: .color(Ink.gold), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
        }
    }

    private var marks: some View {
        ForEach(0..<(Biome.floors - 1), id: \.self) { k in
            let isPast = isWon || (isHere && k + 1 < here.step), isGuardian = k == Campaign.bivouac - 1, isCamp = k == 0 || (k == Campaign.bivouac && here.campaign == 1), side: CGFloat = isGuardian || isCamp ? 23 : 12
            ZStack {
                Circle().fill(isPast ? Ink.gold : Color(hex: 0x1C2030))
                Circle().strokeBorder(isPast ? Ink.gold : Ink.bone.opacity(isHere ? 0.7 : 0.3), lineWidth: 1.5)
                if isGuardian || isCamp { Image(systemName: isGuardian ? "shield.fill" : "tent.fill").font(.system(size: 10, weight: .bold)).foregroundStyle(isPast ? Ink.pit : Ink.bone.opacity(isHere ? 0.9 : 0.45)) }
            }
            .frame(width: side, height: side)
            .help(isGuardian ? tr("The guardian", "Le gardien") : isCamp ? tr("A camp: the team comes back here after a defeat", "Un camp : l'équipe revient ici après une défaite") : tr("Step \(k + 1)", "Étape \(k + 1)"))
            .position(spot(Double(k)))
        }
    }

    private var boss: some View {
        let monster = Delver.boss(guild, after: bossFloor), known = isWon || isHere, side: CGFloat = 72
        return Button { if known { navigator.open(.creature(monster.id)) } } label: {
            ZStack(alignment: .bottom) {
                Circle().fill(Color(hex: 0x12141F))
                Circle().fill(RadialGradient(colors: [biome.light.opacity(known ? 0.6 : 0.22), .clear], center: .center, startRadius: 2, endRadius: 38))
                Performer(name: monster.art, scale: 1.25, sheen: known ? .plain : .shadow, flipped: !isBack, frozen: frozen, isStill: !isHere).offset(y: -5).frame(width: side, height: side, alignment: .bottom).clipShape(Circle())
                Circle().strokeBorder(isWon ? Ink.gold : isHere ? Ink.coal : Ink.bone.opacity(0.25), lineWidth: isWon || isHere ? 2.5 : 1.5)
            }
            .frame(width: side, height: side)
            .overlay(alignment: .top) { if !isWon { Image(systemName: "crown.fill").font(.system(size: 14)).foregroundStyle(isHere ? Ink.coal : Ink.ash).shadow(color: .black, radius: 2).offset(y: -10) } }
            .overlay(alignment: .bottomTrailing) { if isWon { Image(systemName: "flag.fill").font(.system(size: 12, weight: .bold)).foregroundStyle(Ink.pit).frame(width: 25, height: 25).background(Ink.gold, in: Circle()) } }
            .contentShape(Circle())
        }
        .buttonStyle(.plain).allowsHitTesting(known)
        .help(known ? monster.name.text : tr("Unknown boss", "Boss inconnu")).accessibilityLabel(known ? monster.name.text : tr("Unknown boss", "Boss inconnu"))
        .position(spot(RegionBand.bossSpot))
    }

    // MARK: Words

    private var title: some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(region)").font(Letters.figure(19)).foregroundStyle(isWon || isHere ? Ink.pit : Ink.ash).frame(width: 30, height: 30).background(isWon ? Ink.gold : isHere ? Ink.lantern : Color(hex: 0x262B3B), in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(biome.name.text).font(Letters.title(21)).foregroundStyle(isWon || isHere ? Ink.bone : Ink.bone.opacity(0.7)).lineLimit(1).minimumScaleFactor(0.7)
                if isWon {
                    Text(tr("Conquered. Yours for good: \(bonus)", "Conquise. À toi pour toujours : \(bonus)")).foregroundStyle(Ink.gold)
                } else if isHere {
                    Text(tr("You are here: step \(here.step) of \(Biome.floors)", "Tu es ici : étape \(here.step) sur \(Biome.floors)") + (store.forecast.map { tr(", \(Numbers.percent($0.camp * 100)) chance to conquer it", ", \(Numbers.percent($0.camp * 100)) de chances de la conquérir") } ?? "")).foregroundStyle(Ink.lantern)
                    prize
                } else { prize }
            }
            .font(.system(size: 12, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            if isWon { Button(tr("Hunt", "Chasser")) { navigator.open(.bestiary(biome)) }.buttonStyle(.stone).help(tr("See its creatures, and hunt there", "Voir ses créatures, et y chasser")) }
            if !isWon, !isHere { Image(systemName: "lock.fill").font(.system(size: 12)).foregroundStyle(Ink.ash).frame(width: 30, height: 30).help(tr("Opens after region \(region - 1)", "S'ouvre après la région \(region - 1)")) }
        }
        .shadow(color: .black.opacity(0.8), radius: 4, y: 1)
        // The road comes in on the right every other time: nothing stands on it.
        .padding(.leading, 16).padding(.trailing, isBack ? 62 : 16).padding(.top, 18)
    }

    @ViewBuilder private var prize: some View {
        Text(tr("To win: \(Campaign.prize(bossFloor))", "À gagner : \(Campaign.prize(bossFloor))")).foregroundStyle(isHere ? Ink.gold : Ink.bone.opacity(0.8))
        if here.campaign == 1, let more = Campaign.opening(bossFloor) { Text(more).foregroundStyle(Ink.tide) }
    }

    /// What it gives by now, each conquest counted.
    private var bonus: String { Campaign.bonus(biome, times: max(1, Campaign.conquests(of: biome, bestEver: guild.bestEver))) }

    /// The four on the road, the first one ahead.
    private var team: some View {
        let share = Double(guild.delve.room) / Double(DelveRules.rooms), place = min(RegionBand.bossSpot - 1.25, Double(here.step - 1) + share)
        return ZStack {
            Circle().fill(RadialGradient(colors: [Ink.lantern.opacity(0.75), Ink.lantern.opacity(0.15), .clear], center: .center, startRadius: 0, endRadius: 46)).frame(width: 92, height: 92).position(x: spot(place).x, y: spot(place).y - 8)
            if let hero = guild.marching.first { walker(hero, place) }
        }
        .allowsHitTesting(false)
    }

    private func walker(_ hero: Hero, _ place: Double) -> some View {
        let foot = spot(place), unit = Art.unit(hero.figure.art), height = (unit.map { $0.size.height - Unit.ground + 4 } ?? 60) * 1.5
        return Performer(name: hero.figure.art, scale: 1.5, sheen: Sheen.of(hero), flipped: isBack, frozen: frozen).position(x: foot.x, y: foot.y + 8 - height / 2)
    }
}

/// A region has just been conquered: the moment it is told.
struct ConquestView: View {
    let store: GameStore
    /// Regions conquered in all.
    let count: Int
    var frozen: Date?
    let close: (_ toMap: Bool) -> Void
    @State private var start = Date()

    var body: some View {
        let floor = count * Biome.floors, place = Waypoint(floor: floor), next = Waypoint(floor: floor + 1), guild = store.guild
        TimelineView(.animation(minimumInterval: 1 / 30, paused: frozen != nil)) { timeline in
            let time = frozen == nil ? max(0, timeline.date.timeIntervalSince(start)) : 4
            ZStack(alignment: .bottom) {
                Scene(place.biome.scene).scaleEffect(1.1 - 0.1 * come(time, 0, 2))
                Canvas { context, size in paint(context, size, time, place.biome.light) }
                LinearGradient(stops: [.init(color: Ink.pit.opacity(0.75), location: 0), .init(color: Ink.pit.opacity(0.1), location: 0.3), .init(color: Ink.pit.opacity(0.4), location: 0.55), .init(color: Ink.pit.opacity(0.96), location: 0.8)], startPoint: .top, endPoint: .bottom)
                VStack(spacing: 5) {
                    Text(tr("Region \(place.region) of \(Biome.allCases.count)", "Région \(place.region) sur \(Biome.allCases.count)")).font(Letters.display).foregroundStyle(Ink.bone.opacity(0.85))
                    SplendidText(text: tr("Conquered", "Conquise"), size: 46, rarity: .legendary, time: time).scaleEffect(1 + 0.8 * (1 - come(time, 0.15, 0.3)))
                    Text(place.biome.name.text).font(Letters.title(25))
                }
                .shadow(color: .black.opacity(0.8), radius: 8).opacity(come(time, 0.15, 0.3)).padding(.top, 54).frame(maxHeight: .infinity, alignment: .top)
                VStack(spacing: 15) {
                    HStack(alignment: .bottom, spacing: -34) {
                        ForEach(Array(guild.marching.enumerated()), id: \.element.id) { i, hero in
                            Performer(name: hero.figure.art, scale: 2, sheen: Sheen.of(hero), frozen: frozen, cuedAt: start.addingTimeInterval(0.9 + Double(i) * 0.25)).frame(width: 138, height: 190, alignment: .bottom)
                        }
                    }
                    .frame(width: PanelView.size.width, height: 200, alignment: .bottom)
                    VStack(alignment: .leading, spacing: 11) {
                        line("flag.fill", Ink.gold, tr("Yours for good, for the whole team", "À toi pour toujours, pour toute l'équipe"), Campaign.bonus(place.biome))
                        if let flame = DelveRules.flame(floor: floor) { line("flame.fill", Ink.lantern, tr("And also", "Et aussi"), Campaign.one(flame)) }
                        if place.campaign == 1, let opening = Campaign.opening(floor) { line("lock.open.fill", Ink.tide, tr("New", "Nouveau"), opening) }
                        line("map.fill", Ink.bone, next.region == 1 ? tr("Campaign \(Waypoint.roman(next.campaign)) begins", "La campagne \(Waypoint.roman(next.campaign)) commence") : tr("Next region", "Prochaine région"), next.biome.name.text)
                    }
                    .slab(Ink.ledge, padding: 16).padding(.horizontal, 28).opacity(come(time, 0.8))
                    HStack(spacing: 10) {
                        Button(tr("See the map", "Voir la carte")) { close(true) }.buttonStyle(.stone(.main, wide: true)).keyboardShortcut(.defaultAction)
                        Button(tr("Go on", "Continuer")) { close(false) }.buttonStyle(.stone(.plain, wide: true))
                    }
                    .padding(.horizontal, 28).opacity(come(time, 1.1))
                }
                .padding(.bottom, 30)
            }
        }
        .frame(width: PanelView.size.width, height: PanelView.size.height).background(Ink.pit).clipped()
    }

    private func come(_ time: Double, _ after: Double, _ length: Double = 0.4) -> Double { let x = min(1, max(0, (time - after) / length)); return x * x * (3 - 2 * x) }

    private func line(_ symbol: String, _ color: Color, _ title: String, _ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(color).frame(width: 24)
            VStack(alignment: .leading, spacing: 0) { Text(title).font(Letters.figure(13)).foregroundStyle(Ink.ash); Text(text).font(Letters.display) }
            Spacer(minLength: 0)
        }
    }

    /// Slow rays, and embers going up.
    private func paint(_ context: GraphicsContext, _ size: CGSize, _ time: Double, _ color: Color) {
        let middle = CGPoint(x: size.width / 2, y: size.height * 0.5)
        var light = context
        light.blendMode = .plusLighter
        light.translateBy(x: middle.x, y: middle.y)
        for i in 0..<16 {
            let angle = Double(i) * .pi / 8 + time * 0.1, half = i % 2 == 0 ? 0.09 : 0.045
            var ray = Path()
            ray.move(to: .zero)
            ray.addLine(to: CGPoint(x: cos(angle - half) * 560, y: sin(angle - half) * 560))
            ray.addLine(to: CGPoint(x: cos(angle + half) * 560, y: sin(angle + half) * 560))
            ray.closeSubpath()
            light.fill(ray, with: .radialGradient(Gradient(colors: [Ink.gold.opacity(0.42 * come(time, 0.1, 0.8)), .clear]), center: .zero, startRadius: 10, endRadius: 560))
        }
        for i in 0..<50 {
            let seed = Dice.mix(UInt64(i) &* 613 &+ UInt64(count)), rise = (time * (0.06 + Double(seed % 40) / 500) + Double(seed % 97) / 97).truncatingRemainder(dividingBy: 1), side = 1.5 + Double(seed % 4)
            context.fill(Path(ellipseIn: CGRect(x: Double(seed / 97 % 440) + 14 * sin(time + Double(i)), y: Double(size.height) * (1 - rise), width: side, height: side)), with: .color((i % 3 == 0 ? color : Ink.gold).opacity(0.9 * (1 - rise))))
        }
    }
}
