import SwiftUI

/// A picture of the game, its pixels kept sharp.
struct Pixels: View {
    let image: CGImage?
    var size: CGFloat = 32

    init(_ image: CGImage?, size: CGFloat = 32) {
        self.image = image
        self.size = size
    }

    init(_ name: String, size: CGFloat = 32) { self.init(Art.image(name), size: size) }

    var body: some View {
        Group {
            if let image {
                Image(decorative: Art.enlarged(image, pixels: Int(size * 2)), scale: 2).resizable().aspectRatio(contentMode: .fit)
            } else {
                Color.clear
            }
        }
        .frame(width: size, height: size)
    }
}

/// A white pictogram, in any color.
struct Glyph: View {
    let name: String
    var size: CGFloat = 16
    var color: Color = Ink.bone

    init(_ name: String, size: CGFloat = 16, color: Color = Ink.bone) {
        self.name = name
        self.size = size
        self.color = color
    }

    var body: some View {
        if let image = Art.image("glyph/\(name)") {
            Image(decorative: Art.enlarged(image, pixels: Int(size * 2)), scale: 2).resizable().renderingMode(.template).foregroundStyle(color).frame(width: size, height: size)
        }
    }
}

extension Pixels {
    /// Through another light: a variant's colors, or only the outline.
    func sheen(_ sheen: Sheen) -> Pixels { sheen.dye(Sheen.still).map { dye in Pixels(image.map { Art.dyed($0, dye) }, size: size) } ?? self }
}

/// Where the feet are.
struct GroundShadow: View {
    var width: CGFloat = 120

    var body: some View {
        Circle().fill(RadialGradient(colors: [.black.opacity(0.65), .black.opacity(0.4), .clear], center: .center, startRadius: 0, endRadius: width / 2))
            .frame(width: width, height: width).scaleEffect(x: 1, y: 0.18).frame(width: width, height: width * 0.18).accessibilityHidden(true)
    }
}

/// A painted place filling its frame.
struct Scene: View {
    let name: String

    init(_ name: String) { self.name = name }

    var body: some View {
        GeometryReader { frame in
            if let image = Art.scene(name) {
                Image(decorative: image, scale: 2).resizable().aspectRatio(contentMode: .fill).frame(width: frame.size.width, height: frame.size.height).clipped()
            }
        }
        .accessibilityHidden(true)
    }
}

/// How rare, in stars: read without its color.
struct Stars: View {
    let rarity: Rarity
    var size: CGFloat = 8

    var body: some View {
        HStack(spacing: size * 0.14) {
            ForEach(0..<rarity.pips, id: \.self) { _ in Image(systemName: "star.fill").font(.system(size: size)).foregroundStyle(rarity.color) }
        }
        .accessibilityElement()
        .accessibilityLabel(rarity.name.text)
        .help(rarity.name.text)
    }
}

/// A hero as a card: the face, the rank, the level.
struct HeroCard: View {
    let figure: Figure
    var hero: Hero?
    var width: CGFloat = 96
    var isSelected = false
    /// Not met yet: a black shape and a rank, nothing more. Who it is stays a surprise.
    var isUnknown = false

    var body: some View {
        let height = width * 1.28
        ZStack(alignment: .bottom) {
            figure.rarity.backdrop.opacity(isUnknown ? 0.6 : 1)
            Circle().fill(RadialGradient(colors: [.white.opacity(isUnknown ? 0.2 : 0.34), .clear], center: .center, startRadius: 0, endRadius: width * 0.6)).frame(width: width * 1.2).offset(y: -height * 0.2)
            Pixels(figure.art, size: width * 0.82)
                .sheen(isUnknown ? .shadow : hero.map(Sheen.of) ?? .plain)
                .offset(y: -height * 0.235)
            VStack(spacing: 1) {
                Text(isUnknown ? "???" : figure.name.text).font(Letters.figure(width > 90 ? 15 : 13)).foregroundStyle(isUnknown ? Ink.ash : Ink.bone).lineLimit(1).minimumScaleFactor(0.7)
                Stars(rarity: figure.rarity, size: width > 90 ? 7 : 6)
            }
            .padding(.horizontal, 5).padding(.top, 14).padding(.bottom, 6)
            .frame(maxWidth: .infinity)
            .background(LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom))
        }
        .frame(width: width, height: height)
        .overlay(alignment: .topLeading) {
            Glyph(figure.heroClass.rawValue, size: 16, color: .white.opacity(isUnknown ? 0.4 : 0.9)).padding(6).help(figure.heroClass.name.text)
        }
        .overlay(alignment: .topTrailing) {
            if let hero {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(hero.level)").font(Letters.figure(14)).shadow(color: .black, radius: 1)
                    if hero.stars > 0 { Awakening(stars: hero.stars) }
                    if hero.isPrismatic { PrismBadge(isShort: true) }
                }
                .padding(6)
            }
        }
        .clipShape(Block(radius: width * 0.11))
        .overlay(Block(radius: width * 0.11).strokeBorder(isSelected ? Ink.bone : figure.rarity.color.opacity(isUnknown ? 0.15 : 0.55), lineWidth: isSelected ? 2 : 1))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// How many times a hero has awakened.
struct Awakening: View {
    let stars: Int

    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: "flame.fill").font(.system(size: 8))
            Text("\(stars)").font(Letters.tiny)
        }
        .foregroundStyle(Ink.pit).padding(.horizontal, 4).frame(height: 13).background(Ink.lantern, in: Capsule())
        .help(tr("Awakened \(stars) times", "Éveillé \(stars) fois"))
    }
}

/// An item in its niche.
struct ItemTile: View {
    let item: Item
    var size: CGFloat = 46
    var isSelected = false

    var body: some View {
        ZStack(alignment: .bottom) {
            item.rarity.backdrop
            Pixels(item.icon, size: size * 0.7).frame(maxHeight: .infinity).padding(.bottom, 4)
            Stars(rarity: item.rarity, size: 4.5).padding(.bottom, 3)
        }
        .frame(width: size, height: size)
        .overlay(alignment: .topTrailing) { if item.temper > 0 { Text("+\(item.temper)").font(Letters.tiny).shadow(color: .black, radius: 1).padding(3) } }
        .overlay(alignment: .topLeading) {
            if item.isLocked { Image(systemName: "lock.fill").font(.system(size: 7)).padding(4) } else if item.isNew { Circle().fill(Ink.lantern).frame(width: 6, height: 6).padding(4) }
        }
        .clipShape(Block(radius: 10))
        .overlay(Block(radius: 10).strokeBorder(isSelected ? Ink.bone : item.rarity.color.opacity(0.45), lineWidth: isSelected ? 2 : 1))
        .contentShape(Rectangle())
    }
}

/// An empty niche.
struct EmptyTile: View {
    var glyph: String?
    var size: CGFloat = 46

    var body: some View {
        Block(radius: 10).fill(Ink.slab).frame(width: size, height: size).overlay { if let glyph { Glyph(glyph, size: size * 0.5, color: .white.opacity(0.22)) } }
    }
}

/// How full something is.
struct Gauge: View {
    let value: Double
    var color: Color = Ink.lantern
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { frame in
            Capsule().fill(.black.opacity(0.35)).overlay(alignment: .leading) {
                Capsule().fill(color).frame(width: value <= 0 ? 0 : max(height, min(1, value) * frame.size.width))
            }
        }
        .frame(height: height)
        .accessibilityValue(Numbers.percent(value * 100))
    }
}

/// A currency and how much of it. Touched, it says what it is for.
struct Purse: View {
    enum Kind: String { case gold, essence, ember, crest, flask }
    let kind: Kind
    let amount: Double
    var isShort = false
    @Environment(Navigator.self) private var navigator

    private var topic: Topic { [.gold: .gold, .essence: .essence, .ember: .rebirth, .crest: .crest, .flask: .potion][kind]! }

    var body: some View {
        Button { navigator.topic = topic } label: {
            HStack(spacing: 3) {
                Pixels("icon/\(kind.rawValue)", size: 16)
                Text(Numbers.short(amount)).font(Letters.display).foregroundStyle(isShort ? Ink.coal : Ink.bone).monospacedDigit()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .help(topic.title)
        .accessibilityLabel("\(topic.title): \(Numbers.short(amount))")
    }
}

/// What something costs or gives, to read only.
struct Amount: View {
    let icon: String
    let text: String
    var color: Color = Ink.bone

    var body: some View { HStack(spacing: 3) { Pixels(icon, size: 15); Text(text).font(Letters.figure(15)).foregroundStyle(color) }.fixedSize() }
}

/// Nothing here yet: why, and what to do about it.
struct EmptyState: View {
    let symbol: String
    let title: String
    let line: String
    var action: (String, () -> Void)?

    var body: some View {
        VStack(spacing: 9) {
            Image(systemName: symbol).font(.system(size: 26)).foregroundStyle(Ink.dust)
            Text(title).font(Letters.heading).multilineTextAlignment(.center)
            Text(line).foregroundStyle(Ink.ash).multilineTextAlignment(.center).lineSpacing(1.5).fixedSize(horizontal: false, vertical: true)
            if let action { Button(action.0, action: action.1).buttonStyle(.stone(.main)).padding(.top, 4) }
        }
        .frame(maxWidth: .infinity).padding(.vertical, 22).padding(.horizontal, 20).background(Ink.slab, in: Block(radius: 16))
    }
}

/// Not open yet: what it is, and when it will be.
struct LockedRow: View {
    let title: String
    let line: String
    let floor: Int
    let reached: Int
    let topic: Topic

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.fill").font(.system(size: 15)).foregroundStyle(Ink.dust).frame(width: 34, height: 34).background(Ink.slab, in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 2) { Text(title).font(Letters.display).foregroundStyle(Ink.bone.opacity(0.85)); InfoButton(topic) }
                Text(line).font(Letters.small).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                Gauge(value: Double(reached) / Double(floor), color: Ink.ash, height: 3)
            }
            Text(tr("After region \(Waypoint(floor: floor - 1).region)", "Après la région \(Waypoint(floor: floor - 1).region)")).font(Letters.display).foregroundStyle(Ink.ash).fixedSize()
        }
        .slab()
    }
}

/// What the game would pick.
struct AdviceTag: View {
    var body: some View {
        HStack(spacing: 3) { Image(systemName: "star.fill").font(.system(size: 8)); Text(tr("Advised", "Conseillé")).font(Letters.figure(12)) }
            .foregroundStyle(Ink.pit).padding(.horizontal, 7).frame(height: 17).background(Ink.lantern, in: Capsule()).fixedSize()
    }
}

/// How much of something, out of three: told in a word, drawn in dots.
struct Level3: View {
    let name: String
    let word: String
    let value: Int
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).font(Letters.figure(12)).foregroundStyle(Ink.ash)
            HStack(spacing: 5) {
                HStack(spacing: 2) { ForEach(0..<3, id: \.self) { i in Capsule().fill(i < value ? color : Ink.ledge).frame(width: 11, height: 4) } }
                Text(word).font(Letters.figure(14)).foregroundStyle(value == 0 ? Ink.ash : color)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A flame for the lantern.
struct FlameIcon: View {
    let grade: Flame
    var size: CGFloat = 32

    private var colors: (Color, Color, Color) {
        switch grade {
        case .plain: (Color(hex: 0xFFB35C), Color(hex: 0xF2502E), Color(hex: 0xFFE9B0))
        case .silver: (Color(hex: 0xE8F6FF), Color(hex: 0x5C9BE0), .white)
        case .gold: (Color(hex: 0xFFF3B0), Color(hex: 0xE89A12), .white)
        }
    }

    var body: some View {
        let (top, low, heart) = colors
        ZStack {
            Circle().fill(RadialGradient(colors: [low.opacity(0.55), .clear], center: .center, startRadius: 0, endRadius: size * 0.55))
            Image(systemName: "flame.fill").resizable().scaledToFit().frame(height: size * 0.82).foregroundStyle(LinearGradient(colors: [top, low], startPoint: .top, endPoint: .bottom))
            Image(systemName: "flame.fill").resizable().scaledToFit().frame(height: size * 0.36).foregroundStyle(heart).offset(y: size * 0.17)
            if grade == .gold { Image(systemName: "sparkle").font(.system(size: size * 0.26)).foregroundStyle(.white).offset(x: size * 0.28, y: -size * 0.26) }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(grade.name.text)
    }
}

// MARK: Buttons

struct StoneButton: ButtonStyle {
    enum Kind { case main, plain, quiet, danger }
    var kind = Kind.plain
    var isWide = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Letters.display)
            .lineLimit(1)
            .foregroundStyle(kind == .main ? Ink.pit : kind == .danger ? Ink.coal : kind == .quiet ? Ink.ash : Ink.bone)
            .padding(.horizontal, kind == .quiet ? 6 : 14)
            .frame(maxWidth: isWide ? .infinity : nil)
            .frame(height: isWide ? 38 : 30)
            .background { if kind == .main { Capsule().fill(LinearGradient(colors: [Color(hex: 0xFFE9BD), Ink.lantern], startPoint: .top, endPoint: .bottom)) } else if kind != .quiet { Capsule().fill(Ink.ledge) } }
            .brightness(configuration.isPressed ? -0.1 : 0)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .opacity(isEnabled ? 1 : 0.38)
            .contentShape(Capsule())
    }
}

extension ButtonStyle where Self == StoneButton {
    static var stone: StoneButton { StoneButton() }
    static func stone(_ kind: StoneButton.Kind, wide: Bool = false) -> StoneButton { StoneButton(kind: kind, isWide: wide) }
}

/// A whole block to press.
struct BlockButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? 0.06 : 0)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

extension ButtonStyle where Self == BlockButton {
    static var block: BlockButton { BlockButton() }
}

/// A round button with a symbol.
struct RoundButton: View {
    let symbol: String
    let label: String
    var size: CGFloat = 30
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size * 0.42, weight: .semibold)).foregroundStyle(Ink.bone).frame(width: size, height: size).background(.black.opacity(0.35), in: Circle()).contentShape(Circle())
        }
        .buttonStyle(.plain).help(label).accessibilityLabel(label)
    }
}

/// A few choices side by side, one lit.
struct Choice<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { value, label in
                Button { withAnimation(.easeOut(duration: 0.16)) { selection = value } } label: {
                    Text(label).font(Letters.display).lineLimit(1).minimumScaleFactor(0.75)
                        .foregroundStyle(selection == value ? Ink.pit : Ink.ash)
                        .frame(maxWidth: .infinity).frame(height: 28)
                        .background { if selection == value { Capsule().fill(Ink.bone) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == value ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Ink.slab, in: Capsule())
    }
}

/// A section's title, with what goes on its right.
struct Heading<Trailing: View>: View {
    let text: String
    @ViewBuilder let trailing: Trailing

    init(_ text: String, @ViewBuilder trailing: () -> Trailing) {
        self.text = text
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(text).font(Letters.heading).foregroundStyle(Ink.bone).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            trailing
        }
        .accessibilityAddTraits(.isHeader)
    }
}

extension Heading where Trailing == EmptyView {
    init(_ text: String) { self.init(text) { EmptyView() } }
}

/// Good for the player in blue with a thumb up, bad in orange with a thumb down. An arrow would fight with the number's own sign.
struct Mark: View {
    let isGood: Bool

    var body: some View {
        Image(systemName: isGood ? "hand.thumbsup.fill" : "hand.thumbsdown.fill").font(.system(size: 9)).foregroundStyle(isGood ? Ink.tide : Ink.coal).frame(width: 13)
            .accessibilityLabel(isGood ? tr("Good", "Bon") : tr("Bad", "Mauvais"))
    }
}

/// How much better or worse something would make a hero.
struct GainLabel: View {
    let gain: Double

    var body: some View {
        if abs(gain) < 0.001 { Text("=").foregroundStyle(Ink.ash) } else {
            HStack(spacing: 3) {
                Image(systemName: gain > 0 ? "arrow.up" : "arrow.down").font(.system(size: 10, weight: .bold)).foregroundStyle(gain > 0 ? Ink.tide : Ink.coal)
                Text(Numbers.percent(abs(gain) * 100, digits: 1)).font(Letters.display).foregroundStyle(gain > 0 ? Ink.tide : Ink.coal)
            }
            .fixedSize()
        }
    }
}

/// Good or bad for the player, then what it is.
struct FactLine: View {
    let isGood: Bool
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) { Mark(isGood: isGood); Text(text).font(.system(size: 12)).foregroundStyle(Ink.bone.opacity(0.85)).fixedSize(horizontal: false, vertical: true) }
    }
}

struct PerkLine: View {
    let perk: Perk
    var kit: [Skill]?

    var body: some View { FactLine(isGood: perk.isBoon, text: perk.text(kit: kit)) }
}

/// A small label in a capsule.
struct Chip<Content: View>: View {
    var color = Ink.ledge
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 4) { content }.font(Letters.figure(13)).padding(.horizontal, 9).frame(height: 22).background(color, in: Capsule())
    }
}

/// A face in a circle.
struct Portrait: View {
    let figure: Figure
    var size: CGFloat = 38
    var sheen = Sheen.plain

    var body: some View {
        ZStack(alignment: .top) { Circle().fill(figure.rarity.backdrop); Pixels(figure.art, size: size * 1.15).sheen(sheen).offset(y: size * 0.02) }
            .frame(width: size, height: size).clipShape(Circle()).overlay(Circle().strokeBorder(figure.rarity.color.opacity(0.6), lineWidth: 1))
    }
}
