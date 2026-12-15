import HeroRules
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

// MARK: Buttons

/// The games' chunky buttons: gold for what matters, blue for the rest, plain words for the least.
struct StoneButton: ButtonStyle {
    enum Kind { case main, plain, quiet, danger }
    var kind = Kind.plain
    var isWide = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: isWide ? 13.5 : 12.5, weight: .semibold))
            .lineLimit(1)
            .foregroundStyle(kind == .main || kind == .danger ? Color.white : kind == .quiet ? Kit.action : Color.primary)
            .padding(.horizontal, kind == .quiet ? 4 : 14)
            .frame(maxWidth: isWide ? .infinity : nil)
            .frame(height: isWide ? 34 : 28)
            .background {
                switch kind {
                case .main: Capsule().fill(Kit.action)
                case .plain: Capsule().fill(Kit.raised)
                case .danger: Capsule().fill(Kit.worse.opacity(0.85))
                case .quiet: Color.clear
                }
            }
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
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
            Image(systemName: symbol).font(.system(size: size * 0.42, weight: .semibold)).foregroundStyle(Ink.bone).frame(width: size, height: size).background(Kit.card, in: Circle()).contentShape(Circle())
        }
        .buttonStyle(.plain).help(label).accessibilityLabel(label)
    }
}

/// A few choices side by side, one lit: tabs, as the games draw them.
struct Choice<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options, id: \.0) { value, label in
                let isOn = selection == value
                Button { withAnimation(.easeOut(duration: 0.16)) { selection = value } } label: {
                    Text(label).font(.system(size: 12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.75)
                        .foregroundStyle(isOn ? Color.white : Color.secondary)
                        .frame(maxWidth: .infinity).frame(height: 26)
                        .background { if isOn { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Kit.action) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Kit.card))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Kit.hairline, lineWidth: 1))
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
            Text(text.uppercased()).font(Kit.caps).kerning(0.6).foregroundStyle(.secondary).lineLimit(1)
            Spacer(minLength: 8)
            trailing
        }
        .padding(.top, 6)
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

/// A small label in a capsule.
struct Chip<Content: View>: View {
    var color = Ink.ledge
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 4) { content }.font(Letters.figure(13)).padding(.horizontal, 9).frame(height: 22).background(color, in: Capsule())
    }
}
