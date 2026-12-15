import HeroRules
import SwiftUI

/// The painted citadel, the lights that breathe on it and the sparks of its great flame. What can be done now shines.
struct CitadelPainting: View {
    let looks: [Building: Int]
    let bright: Set<Building>
    var frozen: Date?

    /// The picture's own size, whatever the panel's: every building is placed in points of it.
    static let size = CGSize(width: 440, height: 720)

    var body: some View {
        let size = CitadelPainting.size
        ZStack(alignment: .topLeading) {
            if let picture = Town.picture(looks, bright: bright) {
                Image(decorative: picture, scale: 2).resizable().frame(width: size.width, height: size.height)
            }
            TimelineView(.animation(minimumInterval: 1 / 20, paused: frozen != nil)) { timeline in
                Canvas { context, _ in
                    let time = (frozen ?? timeline.date).timeIntervalSinceReferenceDate
                    breathe(context, time)
                    embers(context, time)
                    for building in Town.order where bright.contains(building) { glints(context, time, Town.shape(building, look: looks[building] ?? 0), seed: building) }
                }
            }
            // Light on the picture: black adds nothing.
            .frame(width: size.width, height: size.height).blendMode(.screen).allowsHitTesting(false)
        }
        .frame(width: size.width, height: size.height)
        .accessibilityHidden(true)
    }

    /// What can be done glows and fades, slowly, each in turn; the great flame flickers.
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

    /// Golden glints going up from what can be done.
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
}

/// Everything the guild holds that is not a hero, a piece of gear, a shard or a key: a grid of cells, each touchable for what
/// it is for.
struct CitadelWallet: View {
    let store: AccountStore
    @Environment(Navigator.self) private var navigator

    /// What the treasury shows: the three currencies always, the scrolls and books always, the rest once held.
    static func items(_ wallet: Wallet) -> [Item] {
        let always: [Item] = [.gold, .crystals, .medals] + Mastery.Scroll.allCases.map { .scroll($0) } + [Rarity.rare, .epic, .legendary].map { .book($0) }
        let spirits = (1...6).map { Item.spirit(stars: $0) }.filter { wallet[$0] >= 1 }
        let potions = Affinity.allCases.flatMap { a in (1...3).map { Item.potion(a, size: $0) } }.filter { wallet[$0] >= 1 }
        return always + spirits + potions
    }

    static let columns = 6

    var body: some View {
        let wallet = store.account.wallet, items = CitadelWallet.items(wallet)
        VStack(alignment: .leading, spacing: 8) {
            KitSection(text: tr("Treasury", "Trésor"), trailing: tr("touch one to see what it is for", "touche-en un pour son usage"))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: CitadelWallet.columns), spacing: 6) {
                ForEach(items, id: \.id) { item in
                    Button { navigator.topic = CitadelWallet.topic(item) } label: { TreasureTile(item: item, amount: wallet[item]) }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    /// What explains an item.
    static func topic(_ item: Item) -> Topic {
        switch item {
        case .gold: .gold
        case .crystals: .crystals
        case .medals: .medals
        case .spirit: .stars
        case .potion: .ascension
        case .scroll: .masteries
        case .book: .skills
        case .shard: .shards
        case .key(let k):
            switch k {
            case .colossus: .colossus
            case .tower: .tower
            case .trial: .trials
            case .arena: .arena
            }
        case .fragment: .index
        }
    }
}

/// An item in a cell: what sets it apart from its kin on top (the stars of a spirit, the size of a potion, the rarity of a
/// book), its symbol in its color, how many under it. Each piece has its own line: nothing is drawn over anything.
struct TreasureTile: View {
    let item: Item
    var amount: Double?
    /// The cell's width; it grows to fill its column when a grid gives more.
    var size: CGFloat = 56
    /// "×5" rather than "5": what an offer or a reward gives.
    var isGift = false
    /// What comes with it, written small on top: a prize's second item.
    var also: (Item, Double)?
    /// A height to fill, to stand in line with taller neighbours.
    var height: CGFloat?

    var body: some View {
        let isEmpty = (amount ?? 1) <= 0
        VStack(spacing: 2) {
            Group {
                if let (item, amount) = also {
                    HStack(spacing: 2) { ItemIcon(item: item, size: 9); Text("+" + Numbers.short(amount)).font(Kit.figure(9.5)).foregroundStyle(.secondary) }
                } else { mark }
            }
            .frame(height: 11)
            ItemIcon(item: item, size: (size * 0.4).rounded()).opacity(isEmpty ? 0.45 : 1)
            if let amount {
                Text((isGift ? "×" : "") + Numbers.short(amount)).font(Kit.figure(12.5)).foregroundStyle(isEmpty ? Color.secondary : Color.primary)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .padding(.vertical, 6).padding(.horizontal, 3)
        .frame(minWidth: size, maxWidth: .infinity)
        .frame(height: height)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(item.color.opacity(isEmpty ? 0.05 : 0.12)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(item.color.opacity(isEmpty ? 0.12 : 0.25)))
        .help(item.name.text)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.name.text), \(Numbers.short(amount ?? 0))")
    }

    /// What tells it from its kin, as a small line.
    @ViewBuilder private var mark: some View {
        switch item {
        case .spirit(let stars):
            Text("\(stars)★").font(Kit.figure(9.5)).foregroundStyle(Kit.gold)
        case .potion(let affinity, let size):
            HStack(spacing: 2) {
                Image(systemName: affinity.symbol).font(.system(size: 7.5, weight: .bold)).foregroundStyle(affinity.color)
                Text(["I", "II", "III"][max(0, min(2, size - 1))]).font(Kit.figure(9.5)).foregroundStyle(.secondary)
            }
        case .book(let rarity):
            HStack(spacing: 1.5) { ForEach(0..<rarity.pips, id: \.self) { _ in Image(systemName: "diamond.fill").font(.system(size: 5.5)) } }.foregroundStyle(Kit.rarity(rarity))
        case .scroll(let scroll):
            Text(["I", "II", "III"][Mastery.Scroll.allCases.firstIndex(of: scroll) ?? 0]).font(Kit.figure(9.5)).foregroundStyle(.secondary)
        default:
            Color.clear.frame(width: 1)
        }
    }
}

/// An item's symbol in a rounded square of its color, at the head of a row.
struct ItemSquare: View {
    let item: Item
    var size: CGFloat = 36

    var body: some View {
        ItemIcon(item: item, size: (size * 0.5).rounded())
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.25, style: .continuous).fill(item.color.opacity(0.15)))
    }
}
