import SwiftUI

/// The guild's citadel. What shines can be improved; touch a building to see what it does.
struct GuildPage: View {
    enum Spot: Hashable { case building(Building), rebirth }

    let store: GameStore
    @Environment(Navigator.self) private var navigator
    @Environment(\.frozen) private var frozen
    @State private var chosen: Spot?
    /// The building just raised, and when: it is celebrated.
    @State private var raised: (building: Building, date: Date)?

    init(store: GameStore, chosen: Spot? = nil) {
        self.store = store
        _chosen = State(initialValue: chosen)
    }

    private var guild: GuildState { store.guild }
    private var payable: [Building] { Building.allCases.filter { guild.gold >= $0.cost(level: guild.level($0)) } }

    var body: some View {
        let looks = Dictionary(uniqueKeysWithValues: Building.allCases.map { ($0, Town.look(guild.level($0))) }), bright = Set(payable)
        ZStack(alignment: .top) {
            ZStack(alignment: .topLeading) {
                CitadelView(looks: looks, bright: bright, raised: raised, frozen: frozen)
                    .contentShape(Rectangle()).onTapGesture { choose(nil) }
                ForEach(Town.order, id: \.self) { building in touch(building, Town.shape(building, look: looks[building] ?? 0)) }
                ForEach(Building.allCases, id: \.self) { building in plate(building, isPayable: bright.contains(building)).position(GuildPage.plates[building]!) }
                skyPlate.position(x: 372, y: 128)
            }
            .frame(width: PanelView.size.width, height: PanelView.size.height, alignment: .topLeading)
            .offset(y: -lift).animation(.spring(duration: 0.45, bounce: 0.12), value: chosen)
            header
            card.padding(.horizontal, 12).padding(.bottom, TabBar.height + 8).frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(width: PanelView.size.width, height: PanelView.size.height, alignment: .top)
        .background(Color(hex: 0x07071F))
        .onAppear {
            if let building = navigator.building { chosen = .building(building) }
            navigator.building = nil
        }
    }

    // MARK: The citadel

    /// Under each building, where its name stands.
    static let plates: [Building: CGPoint] = [
        .tavern: CGPoint(x: 220, y: 246), .library: CGPoint(x: 108, y: 322), .watchtower: CGPoint(x: 324, y: 322), .chapel: CGPoint(x: 118, y: 420),
        .reliquary: CGPoint(x: 322, y: 420), .vault: CGPoint(x: 220, y: 486), .forge: CGPoint(x: 104, y: 552), .infirmary: CGPoint(x: 336, y: 552),
    ]

    /// The card covers the bottom: what is there comes up with it.
    private var lift: CGFloat {
        guard case .building(let building) = chosen, let y = GuildPage.plates[building]?.y else { return chosen == nil ? 6 : 0 }
        return min(190, max(0, y - 330))
    }

    private func choose(_ spot: Spot?) { chosen = chosen == spot ? nil : spot }

    private func touch(_ building: Building, _ shape: CGRect) -> some View {
        Button { choose(.building(building)) } label: { Color.clear.contentShape(Rectangle()) }
            .buttonStyle(.plain).frame(width: max(60, shape.width), height: max(50, shape.height)).position(x: shape.midX, y: shape.midY).accessibilityHidden(true)
    }

    /// The name and the level; the price too when it can be paid.
    private func plate(_ building: Building, isPayable: Bool) -> some View {
        let level = guild.level(building), isChosen = chosen == .building(building)
        return Button { choose(.building(building)) } label: {
            VStack(spacing: 3) {
                HStack(spacing: 5) {
                    Text(building.name.text).font(Letters.figure(13.5)).lineLimit(1)
                    Text(level == 0 ? tr("to build", "à bâtir") : "\(level)").font(Letters.figure(13.5)).foregroundStyle(Ink.gold)
                }
                .foregroundStyle(isPayable || isChosen ? Ink.bone : Ink.bone.opacity(0.75)).padding(.horizontal, 9).frame(height: 22)
                .background(Ink.pit.opacity(0.72), in: Capsule()).overlay(Capsule().strokeBorder(isChosen ? Ink.bone : isPayable ? Ink.lantern : .white.opacity(0.14), lineWidth: isChosen || isPayable ? 1.5 : 1))
                if isPayable {
                    HStack(spacing: 4) { Image(systemName: "arrow.up").font(.system(size: 9, weight: .black)); Pixels("icon/gold", size: 14); Text(Numbers.short(building.cost(level: level))).font(Letters.figure(14)) }
                        .foregroundStyle(Ink.pit).padding(.horizontal, 9).frame(height: 20).background(LinearGradient(colors: [Color(hex: 0xFFE7B0), Ink.lantern], startPoint: .top, endPoint: .bottom), in: Capsule())
                        .shadow(color: Ink.lantern.opacity(0.8), radius: 7)
                }
            }
            .fixedSize().contentShape(Rectangle())
        }
        .buttonStyle(.block)
        .accessibilityLabel("\(building.name.text), " + (level == 0 ? tr("not built yet", "pas encore construit") : tr("level \(level)", "niveau \(level)")) + (isPayable ? tr(", can be improved", ", peut être amélioré") : ""))
    }

    /// Rebirth is written in the sky.
    private var skyPlate: some View {
        let isOpen = guild.age > 1 || Delver.embers(record: guild.delve.record) > 0
        return Button { choose(.rebirth) } label: {
            HStack(spacing: 5) { Image(systemName: isOpen ? "sparkles" : "lock.fill").font(.system(size: 10, weight: .bold)).foregroundStyle(isOpen ? Ink.gold : Ink.ash); Text(tr("Rebirth", "Renaissance")).font(Letters.figure(13.5)) }
                .foregroundStyle(isOpen ? Ink.bone : Ink.bone.opacity(0.75)).padding(.horizontal, 9).frame(height: 22)
                .background(Ink.pit.opacity(0.6), in: Capsule()).overlay(Capsule().strokeBorder(chosen == .rebirth ? Ink.bone : .white.opacity(0.14), lineWidth: 1)).fixedSize()
        }
        .buttonStyle(.block)
    }

    // MARK: Words

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 7) {
                Text(guild.name).font(Letters.title(27)).lineLimit(1).minimumScaleFactor(0.5).frame(maxWidth: 170, alignment: .leading).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                RoundButton(symbol: "text.book.closed.fill", label: tr("Journal", "Journal")) { navigator.open(.journal) }
                RoundButton(symbol: "chart.bar.fill", label: tr("My token use", "Ma consommation de jetons")) { navigator.open(.ledger) }
                RoundButton(symbol: "questionmark", label: tr("How it works", "Comment ça marche")) { navigator.open(.help) }
                RoundButton(symbol: "gearshape.fill", label: tr("Settings", "Réglages")) { navigator.open(.settings) }
            }
            Purse(kind: .gold, amount: guild.gold)
        }
        .shadow(color: .black.opacity(0.7), radius: 5, y: 1)
        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 24)
        .background(LinearGradient(colors: [Ink.pit.opacity(0.8), Ink.pit.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom).allowsHitTesting(false))
    }

    @ViewBuilder private var card: some View {
        Group {
            switch chosen {
            case .building(let building): BuildingCard(store: store, building: building, close: { choose(nil) }) { raise(building) }
            case .rebirth: RebirthCard(store: store) { choose(nil) }
            case nil: purseCard
            }
        }
        .padding(.horizontal, 14).padding(.vertical, chosen == nil ? 9 : 14).background(Color(hex: 0x11132B).opacity(0.96), in: Block(radius: 18)).overlay(Block(radius: 18).strokeBorder(.white.opacity(0.14)))
        .shadow(color: .black.opacity(0.5), radius: 12, y: 4)
        .id(chosen).transition(.move(edge: .bottom).combined(with: .opacity))
        .animation(.spring(duration: 0.35, bounce: 0.1), value: chosen)
    }

    /// Nothing chosen: what the gold can do now, or what it is being saved for.
    private var purseCard: some View {
        let ready = payable, next = Building.allCases.min { $0.cost(level: guild.level($0)) < $1.cost(level: guild.level($1)) }!, cost = next.cost(level: guild.level(next))
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                if ready.isEmpty {
                    HStack { Text(tr("Next: \(next.name.en)", "Prochain : \(next.name.fr)")).font(Letters.display); Spacer(); Text("\(Numbers.short(guild.gold)) / \(Numbers.short(cost))").font(Letters.figure(14)).foregroundStyle(Ink.ash) }
                    Gauge(value: guild.gold / cost, color: Ink.gold, height: 4)
                    Text(tr("Your team finds gold in every fight.", "Ton équipe trouve de l'or à chaque combat.")).font(.system(size: 12)).foregroundStyle(Ink.ash).lineLimit(1)
                } else {
                    Text(ready.count == 1 ? tr("One building to improve", "Un bâtiment à améliorer") : tr("\(ready.count) buildings to improve", "\(ready.count) bâtiments à améliorer")).font(Letters.display).foregroundStyle(Ink.lantern).lineLimit(1)
                    Text(tr("Those that shine. Touch one.", "Ceux qui brillent. Touche-les.")).font(.system(size: 12)).foregroundStyle(Ink.ash).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if !ready.isEmpty {
                Button(tr("Spend for me", "Dépenser pour moi")) { let first = ready.min { $0.cost(level: guild.level($0)) < $1.cost(level: guild.level($1)) }!; store.invest(); raised = (first, Date()) }.buttonStyle(.stone(.main)).fixedSize()
                    .help(tr("Improves the cheapest buildings, then strengthens the team's items", "Améliore les bâtiments les moins chers, puis renforce les objets de l'équipe"))
            }
        }
    }

    private func raise(_ building: Building) {
        store.raise(building)
        raised = (building, Date())
    }
}

/// The picture, the lights that breathe, and the sparks.
struct CitadelView: View {
    let looks: [Building: Int]
    let bright: Set<Building>
    var raised: (building: Building, date: Date)?
    var frozen: Date?

    var body: some View {
        let size = PanelView.size
        ZStack(alignment: .topLeading) {
            if let picture = Town.picture(looks, bright: bright) {
                Image(decorative: picture, scale: 2).resizable().frame(width: size.width, height: size.height).id(ObjectIdentifier(picture)).transition(.opacity)
            }
            TimelineView(.animation(minimumInterval: 1 / 20, paused: frozen != nil)) { timeline in
                Canvas { context, _ in
                    let date = frozen ?? timeline.date, time = date.timeIntervalSinceReferenceDate
                    breathe(context, time)
                    embers(context, time)
                    for building in Town.order where bright.contains(building) { glints(context, time, Town.shape(building, look: looks[building] ?? 0), seed: building) }
                    if let raised { celebrate(context, date.timeIntervalSince(raised.date), Town.shape(raised.building, look: looks[raised.building] ?? 0)) }
                }
            }
            // Light on the picture: black adds nothing.
            .frame(width: size.width, height: size.height).blendMode(.screen).allowsHitTesting(false)
        }
        .frame(width: size.width, height: size.height)
        .animation(.easeInOut(duration: 0.6), value: looks).animation(.easeInOut(duration: 0.4), value: bright)
    }

    /// What can be improved glows and fades, slowly, each in turn; the great flame flickers.
    private func breathe(_ context: GraphicsContext, _ time: Double) {
        var light = context
        light.blendMode = .screen
        for (i, building) in Town.order.enumerated() {
            let isFlame = building == .tavern
            guard bright.contains(building) || isFlame, let glow = Town.glow(building, look: looks[building] ?? 0) else { continue }
            let wave = bright.contains(building) ? 0.32 + 0.32 * sin(time * 2.4 + Double(i) * 0.8) : 0.1 + 0.07 * sin(time * 7) + 0.05 * sin(time * 12.7)
            light.opacity = max(0, wave)
            light.draw(Image(decorative: glow.image, scale: 2), in: glow.rect)
        }
    }

    /// Sparks leaving the flame at the top.
    private func embers(_ context: GraphicsContext, _ time: Double) {
        let look = looks[.tavern] ?? 0
        guard look > 0 else { return }
        let flame = Town.shape(.tavern, look: look)
        for i in 0..<(8 + 6 * look) {
            let seed = Dice.mix(UInt64(i) &* 733), speed = 0.16 + Double(seed % 40) / 260, life = (time * speed + Double(seed % 89) / 89).truncatingRemainder(dividingBy: 1), side = (1.2 + Double(seed % 3)) * (1 - life * 0.6)
            let x = flame.midX + (Double(seed / 89 % 100) / 100 - 0.5) * 46 + 16 * sin(time * 1.3 + Double(i) * 2) * life, y = flame.minY + 58 - life * 130
            context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: side, height: side)), with: .color((i % 3 == 0 ? Ink.lantern : Ink.coal).opacity(sin(life * .pi))))
        }
    }

    /// Golden glints going up from what can be improved.
    private func glints(_ context: GraphicsContext, _ time: Double, _ shape: CGRect, seed building: Building) {
        for i in 0..<9 {
            let seed = Dice.mix(Dice.hash(building.rawValue) &+ UInt64(i) &* 331), life = (time * (0.3 + Double(seed % 30) / 150) + Double(seed % 71) / 71).truncatingRemainder(dividingBy: 1), side = 3.4 * sin(life * .pi)
            let x = shape.minX + shape.width * Double(seed / 71 % 100) / 100, y = shape.maxY - 8 - life * (shape.height * 0.8 + 20)
            var star = Path()
            star.move(to: CGPoint(x: x, y: y - side))
            for (dx, dy) in [(0.24, -0.24), (1, 0), (0.24, 0.24), (0, 1), (-0.24, 0.24), (-1, 0), (-0.24, -0.24)] { star.addLine(to: CGPoint(x: x + dx * side, y: y + dy * side)) }
            star.closeSubpath()
            context.fill(star, with: .color(Color(hex: 0xFFEFC2).opacity(0.95)))
        }
    }

    /// A building has just been raised: a ring on the ground, a column of light, sparks.
    private func celebrate(_ context: GraphicsContext, _ age: Double, _ shape: CGRect) {
        guard age >= 0, age < 1.6 else { return }
        var light = context
        light.blendMode = .plusLighter
        let fade = 1 - age / 1.6, foot = CGPoint(x: shape.midX, y: shape.maxY - 8), reach = 30 + 130 * (1 - pow(fade, 2))
        light.stroke(Path(ellipseIn: CGRect(x: foot.x - reach, y: foot.y - reach * 0.4, width: reach * 2, height: reach * 0.8)), with: .color(Ink.lantern.opacity(fade)), lineWidth: 2 + 7 * fade)
        let half = shape.width * 0.5 * (0.6 + 0.4 * fade), column = CGRect(x: foot.x - half, y: foot.y - 230, width: half * 2, height: 230)
        light.fill(Path(column), with: .linearGradient(Gradient(colors: [.clear, Ink.lantern.opacity(0.6 * fade * fade)]), startPoint: CGPoint(x: foot.x, y: column.minY), endPoint: CGPoint(x: foot.x, y: column.maxY)))
        for i in 0..<34 {
            let seed = Dice.mix(UInt64(i) &* 977), angle = Double(seed % 628) / 100, far = (30 + Double(seed / 628 % 90)) * (1 - pow(1 - min(1, age / 1.2), 2)), side = (1.5 + Double(seed % 3)) * fade
            light.fill(Path(ellipseIn: CGRect(x: shape.midX + cos(angle) * far, y: shape.midY + sin(angle) * far * 0.8 - 40 * age, width: side * 1.6, height: side * 1.6)), with: .color((i % 3 == 0 ? .white : Ink.lantern).opacity(fade)))
        }
    }
}

/// One building: what it is for, what it gives, what the next level adds, and the price.
struct BuildingCard: View {
    let store: GameStore
    let building: Building
    let close: () -> Void
    let raise: () -> Void

    var body: some View {
        let guild = store.guild, level = guild.level(building), cost = building.cost(level: level), missing = cost - guild.gold, look = Town.nextLook(after: level)
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Text(building.name.text).font(Letters.title(21)).lineLimit(1).minimumScaleFactor(0.7)
                Text(level == 0 ? tr("Not built yet", "Pas encore construit") : tr("Level \(level)", "Niveau \(level)")).font(Letters.display).foregroundStyle(level == 0 ? Ink.ash : Ink.gold).fixedSize()
                Spacer(minLength: 0)
                RoundButton(symbol: "xmark", label: tr("Close", "Fermer"), size: 24, action: close)
            }
            Text(building.purpose.text + ".").fixedSize(horizontal: false, vertical: true)
            if level > 0 { line(tr("Now", "Aujourd'hui"), building.effects(level: level), Ink.ash, Ink.bone.opacity(0.85)) }
            line(tr("Level \(level + 1)", "Niveau \(level + 1)"), BuildingCard.gained(building, level), Ink.tide, Ink.tide)
            if let look, level > 0 { HStack(spacing: 5) { Image(systemName: "hammer.fill").font(.system(size: 10)); Text(tr("Grows on the citadel at level \(look)", "Grandit sur la citadelle au niveau \(look)")) }.font(Letters.figure(13)).foregroundStyle(Ink.gold) }
            if missing <= 0 {
                Button(action: raise) { HStack(spacing: 6) { Image(systemName: "arrow.up").font(.system(size: 12, weight: .black)); Text(level == 0 ? tr("Build", "Construire") : tr("Improve", "Améliorer")); Pixels("icon/gold", size: 17); Text(Numbers.short(cost)) } }.buttonStyle(.stone(.main, wide: true))
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    HStack { Text(tr("\(Numbers.short(missing.rounded(.up))) gold short", "Il manque \(Numbers.short(missing.rounded(.up))) d'or")).foregroundStyle(Ink.coal); Spacer(); Text("\(Numbers.short(guild.gold)) / \(Numbers.short(cost))").foregroundStyle(Ink.ash) }.font(Letters.figure(14))
                    Gauge(value: guild.gold / cost, color: Ink.gold, height: 5)
                }
            }
        }
    }

    private func line(_ title: String, _ facts: [String], _ color: Color, _ text: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).font(Letters.figure(14)).foregroundStyle(color).frame(width: 72, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) { ForEach(facts, id: \.self) { Text($0).font(.system(size: 12.5, weight: .medium)).foregroundStyle(text).fixedSize(horizontal: false, vertical: true) } }
        }
    }

    /// Only what changes with the next level.
    static func gained(_ building: Building, _ level: Int) -> [String] {
        let now = Set(building.effects(level: level)), next = building.effects(level: level + 1).filter { !now.contains($0) }
        return next.isEmpty ? building.effects(level: level + 1) : next
    }
}

/// Starting again: what it is, when it opens, what it would give now.
struct RebirthCard: View {
    let store: GameStore
    let close: () -> Void
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let guild = store.guild, embers = Delver.embers(record: guild.delve.record), region = Waypoint(floor: Delver.ageOpensAt - 1).region
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 2) {
                Text(tr("Rebirth", "Renaissance")).font(Letters.title(21))
                InfoButton(.rebirth)
                Spacer()
                if guild.age > 1 { Text(tr("Reborn \(guild.age - 1) time\(guild.age > 2 ? "s" : "")", "Déjà \(guild.age - 1) fois")).font(Letters.display).foregroundStyle(Ink.gold).padding(.trailing, 6) }
                RoundButton(symbol: "xmark", label: tr("Close", "Fermer"), size: 24, action: close)
            }
            if embers > 0 {
                Text(tr("Start again from the top now and earn \(embers) embers, to spend on permanent bonuses. No hurry: the further you go first, the more you earn.", "Recommence du début maintenant et gagne \(embers) braises, à dépenser en bonus permanents. Rien ne presse : plus tu vas loin avant, plus tu en gagnes.")).fixedSize(horizontal: false, vertical: true)
            } else {
                Text(tr("Start the campaign again from the top, in exchange for bonuses that last forever.", "Recommence la campagne du début, en échange de bonus qui durent toujours.")).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) { Image(systemName: "lock.fill").font(.system(size: 11)).foregroundStyle(Ink.ash); Text(tr("Opens once region \(region) is conquered", "S'ouvre une fois la région \(region) conquise")).font(Letters.figure(14)); Spacer(); Text(guild.waypoint.text).font(Letters.figure(14)).foregroundStyle(Ink.ash) }
                Gauge(value: Double(guild.delve.record) / Double(Delver.ageOpensAt), color: Ink.ash, height: 4)
            }
            if embers > 0 || guild.age > 1 {
                HStack {
                    Button { navigator.open(.sky) } label: { HStack(spacing: 5) { Text(tr("Permanent bonuses", "Bonus permanents")); Pixels("icon/ember", size: 16); Text("\(guild.embers)") } }.buttonStyle(.stone)
                    Spacer()
                    Button(tr("Be reborn", "Renaître")) { navigator.open(.newAge) }.buttonStyle(.stone(.main)).disabled(embers == 0)
                }
            }
        }
    }
}

extension View {
    /// A great door of the house: what is behind it shows through.
    func door(_ scene: String, isOpen: Bool) -> some View {
        padding(16).frame(maxWidth: .infinity, alignment: .leading).shadow(color: .black.opacity(0.6), radius: 4, y: 1)
            .background { Scene(scene).overlay(Ink.pit.opacity(isOpen ? 0.6 : 0.8)) }
            .clipShape(Block(radius: 18))
    }
}

struct SkyPage: View {
    let store: GameStore

    var body: some View {
        PageFrame(title: tr("Permanent bonuses", "Bonus permanents"), scene: "dawn", purpose: tr("Bought with the embers of each rebirth. They never go away.", "Achetés avec les braises de chaque renaissance. Ils ne disparaissent jamais."), topic: .rebirth, trailing: AnyView(Purse(kind: .ember, amount: Double(store.guild.embers)))) {
            ForEach(Constellation.allCases, id: \.self) { star in
                let rank = store.guild.rank(star), cost = star.cost(rank: rank), isDone = star.cap.map { rank >= $0 } ?? false
                HStack(spacing: 12) {
                    Image(systemName: rank > 0 ? "star.fill" : "star").font(.system(size: 20)).foregroundStyle(rank > 0 ? Ink.gold : Ink.dust).frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) { Text(star.name.text).font(Letters.title(17)); if rank > 0 { Text(Item.roman(rank)).font(Letters.display).foregroundStyle(Ink.gold) } }
                        if rank > 0 || star == .hearth { Text(star.effect(rank: rank)).font(Letters.small).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true) }
                        if !isDone { Text(tr("Next: ", "Ensuite : ") + star.effect(rank: rank + 1)).font(Letters.small).foregroundStyle(Ink.tide).fixedSize(horizontal: false, vertical: true) }
                    }
                    Spacer()
                    if isDone { Text(tr("Full", "Complète")).font(Letters.display).foregroundStyle(Ink.ash) } else {
                        Button { store.light(star) } label: { HStack(spacing: 4) { Pixels("icon/ember", size: 16); Text("\(cost)") } }.buttonStyle(.stone(.main)).disabled(store.guild.embers < cost)
                    }
                }
                .slab()
            }
        }
    }
}

struct NewAgePage: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator
    @State private var kept: Set<String> = []
    @State private var isSure = false

    var body: some View {
        let guild = store.guild, allowed = Constellation.heirlooms(guild.rank(.hearth)), embers = Delver.embers(record: guild.delve.record)
        let items = (guild.heroes.flatMap { Array($0.gear.values) } + guild.stash).filter { $0.rarity >= .rare }.sorted { ($0.rarity, $0.level, $0.id) > ($1.rarity, $1.level, $1.id) }
        PageFrame(title: tr("Be reborn", "Renaître"), scene: "dawn", purpose: tr("Your guild starts the campaign again from the first region, stronger than before. Here is what changes.", "Ta guilde recommence la campagne à la première région, plus forte qu'avant. Voici ce qui change."), topic: .rebirth) {
            VStack(alignment: .leading, spacing: 9) {
                row("plus.circle.fill", Ink.tide, tr("You earn \(embers) embers, to spend on permanent bonuses", "Tu gagnes \(embers) braises, à dépenser en bonus permanents"))
                row("equal.circle.fill", Ink.bone, tr("You keep your heroes, awakenings, talents, relics, buildings, bestiary and deeds", "Tu gardes tes héros, leurs éveils, les talents, reliques, bâtiments, bestiaire et exploits"))
                row("minus.circle.fill", Ink.coal, tr("You lose levels, your place on the map, gold, essence, and the items you do not pick below", "Tu perds les niveaux, ta place sur la carte, l'or, l'essence et les objets que tu ne choisis pas ci-dessous"))
            }
            .slab(padding: 14)
            Heading(tr("Items to keep", "Objets à garder")) { Text("\(kept.count) / \(allowed)").font(Letters.display).foregroundStyle(kept.count == allowed ? Ink.lantern : Ink.ash) }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), alignment: .leading, spacing: 6) {
                ForEach(items.prefix(63)) { item in
                    Button { if kept.contains(item.id) { kept.remove(item.id) } else if kept.count < allowed { kept.insert(item.id) } } label: { ItemTile(item: item, size: 52, isSelected: kept.contains(item.id)) }.buttonStyle(.block).help(item.name)
                }
            }
            if isSure {
                HStack {
                    Text(tr("There is no way back.", "Pas de retour en arrière.")).foregroundStyle(Ink.coal)
                    Spacer()
                    Button(tr("Wait", "Attendre")) { isSure = false }.buttonStyle(.stone)
                    Button(tr("Be reborn", "Renaître")) { store.beginAge(keeping: kept); navigator.go(.guild, .sky) }.buttonStyle(.stone(.main))
                }
            } else {
                Button(tr("Be reborn", "Renaître")) { isSure = true }.buttonStyle(.stone(.main, wide: true)).disabled(embers == 0)
            }
        }
    }

    private func row(_ symbol: String, _ color: Color, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) { Image(systemName: symbol).font(.system(size: 13)).foregroundStyle(color); Text(text).fixedSize(horizontal: false, vertical: true) }
    }
}
