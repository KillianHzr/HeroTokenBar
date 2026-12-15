import HeroRules
import SwiftUI

/// The look of the panel, in one place: Tokedex's kit, a little richer. System type (rounded for titles and figures), soft cards
/// with a hairline, one blue for actions, color only where the game has it (a place's hue, a rarity's). No ornament.
/// Every part keeps a place for each of its pieces: nothing is drawn over anything else.
enum Kit {
    static let ground = Color(hex: 0x141416)
    static let card = Color.white.opacity(0.05)
    static let raised = Color.white.opacity(0.08)
    static let hairline = Color.white.opacity(0.08)
    static let radius: CGFloat = 14
    static let padding: CGFloat = 12
    static let gap: CGFloat = 10
    /// Buttons, selections, progress: one color, as in Tokedex.
    static let action = Color(.sRGB, red: 0.27, green: 0.52, blue: 0.98)
    /// Better and worse: never alone, always with a sign or a word.
    static let better = Color(hex: 0x5AA9FF)
    static let worse = Color(hex: 0xFF9A3C)
    static let gold = Color(hex: 0xFFD66B)

    static func title(_ size: CGFloat = 17) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    static func figure(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded).monospacedDigit() }
    static let caps = Font.system(size: 10.5, weight: .semibold, design: .rounded)
    static let body = Font.system(size: 13, weight: .medium)
    static let strong = Font.system(size: 13, weight: .semibold)
    static let small = Font.system(size: 11.5)

    /// A rarity's own color: always shown with its stars or its name too.
    static func rarity(_ rarity: Rarity) -> Color {
        switch rarity {
        case .common: Color(hex: 0x9AA0AE)
        case .uncommon: Color(hex: 0x4CC38A)
        case .rare: Color(hex: 0x4C9DFF)
        case .epic: Color(hex: 0xA06BFF)
        case .legendary: Color(hex: 0xF5B83D)
        case .mythic: Color(hex: 0xFF6FA8)
        }
    }
}

extension View {
    /// A soft card: a faint fill and a hairline.
    func kitCard(padding: CGFloat = Kit.padding) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Kit.radius, style: .continuous).fill(Kit.card))
            .overlay(RoundedRectangle(cornerRadius: Kit.radius, style: .continuous).strokeBorder(Kit.hairline))
    }

    /// A card washed with a color, strongest at the top left: the expedition, a place, a hero's sheet.
    func kitTinted(_ color: Color, padding: CGFloat = Kit.padding) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                let shape = RoundedRectangle(cornerRadius: Kit.radius + 2, style: .continuous)
                shape.fill(LinearGradient(colors: [color.opacity(0.26), color.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(shape.strokeBorder(color.opacity(0.35)))
            }
    }
}

/// A small caps title over a block, and what it counts on the right.
struct KitSection: View {
    let text: String
    var trailing: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(text.uppercased()).font(Kit.caps).kerning(0.6).foregroundStyle(.secondary).lineLimit(1)
            Spacer(minLength: 8)
            if let trailing { Text(trailing).font(Kit.small).foregroundStyle(.tertiary).lineLimit(1) }
        }
    }
}

/// A button: the one action of a block in blue, the others quiet.
struct KitButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary }
    var kind = Kind.primary
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .semibold))
            .lineLimit(1)
            .foregroundStyle(kind == .primary ? Color.white : Color.primary)
            .padding(.horizontal, 12).frame(height: 28)
            .background(Capsule().fill(kind == .primary ? Kit.action : Kit.raised))
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
            .fixedSize()
            .contentShape(Capsule())
    }
}

extension ButtonStyle where Self == KitButtonStyle {
    static var kit: KitButtonStyle { KitButtonStyle() }
    static var kitQuiet: KitButtonStyle { KitButtonStyle(kind: .secondary) }
}

/// A choice among a few, as capsules.
struct KitChip: View {
    let text: String
    var isOn = false
    var body: some View {
        Text(text).font(.system(size: 11, weight: .semibold)).lineLimit(1).fixedSize()
            .foregroundStyle(isOn ? Color.white : Color.secondary)
            .padding(.horizontal, 10).frame(height: 24)
            .background(Capsule().fill(isOn ? Kit.action : Kit.card))
    }
}

/// How far, as a thin bar.
struct KitBar: View {
    let share: Double
    var color = Kit.action
    var height: CGFloat = 5

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.1))
                if share > 0 { Capsule().fill(color).frame(width: max(height, g.size.width * min(1, share))) }
            }
        }
        .frame(height: height)
    }
}

/// A figure in a tile: what it counts, its symbol, the figure; signed and colored when it is a gain or a loss.
struct KitTile: View {
    let label: String
    let value: String
    var symbol: String?
    var tone: Color?

    var body: some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                if let symbol { Image(systemName: symbol).font(.system(size: 10, weight: .semibold)).foregroundStyle(tone ?? Color.secondary) }
                Text(label.uppercased()).font(Kit.caps).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }
            Text(value).font(Kit.figure(18)).foregroundStyle(tone ?? Color.primary).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 7).padding(.horizontal, 4)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Kit.card))
    }
}

/// An icon in a rounded square, at the head of a row.
struct KitIcon: View {
    let symbol: String
    var color = Kit.action
    var size: CGFloat = 36

    var body: some View {
        Image(systemName: symbol).font(.system(size: size * 0.42, weight: .semibold)).foregroundStyle(color)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.25, style: .continuous).fill(color.opacity(0.15)))
    }
}

/// A row: something at its head, a title and a line, and on the right a button, a figure or a chevron.
struct KitRow<Lead: View, Trail: View>: View {
    let title: String
    var detail: String?
    @ViewBuilder let lead: () -> Lead
    @ViewBuilder let trail: () -> Trail

    var body: some View {
        HStack(spacing: 10) {
            lead()
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(Kit.strong).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                if let detail { Text(detail).font(Kit.small).foregroundStyle(.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trail()
        }
    }
}

/// A hero as a card: the sprite whole in its own space, washed with its rarity's color; under it, never over it, a band with
/// its affinity, level and stars; the name under the card if asked. A count of stars too long for the band is written "5★".
struct HeroCard: View {
    let data: HeroData
    /// The player's own copy; nil for someone of the roster (the index, a reward): then the band shows the rarity's pips.
    var hero: Hero?
    var width: CGFloat = 86
    var showsName = true
    /// A word pinned above the card's top edge, outside the sprite's space ("9-3": it answers that wall).
    var badge: String?
    var isSelected = false
    /// Never owned: a black shape, no name.
    var isUnknown = false

    init(hero: Hero, width: CGFloat = 86, showsName: Bool = true, badge: String? = nil, isSelected: Bool = false, isUnknown: Bool = false) {
        self.init(data: hero.data, hero: hero, width: width, showsName: showsName, badge: badge, isSelected: isSelected, isUnknown: isUnknown)
    }

    init(data: HeroData, hero: Hero? = nil, width: CGFloat = 86, showsName: Bool = true, badge: String? = nil, isSelected: Bool = false, isUnknown: Bool = false) {
        self.data = data
        self.hero = hero
        self.width = width
        self.showsName = showsName
        self.badge = badge
        self.isSelected = isSelected
        self.isUnknown = isUnknown
    }

    static let band: CGFloat = 20
    /// Below this width the band keeps only the level and the stars in figures.
    static let narrow: CGFloat = 80
    /// Below this width the name is not written under the card: it would break inside a word.
    static let named: CGFloat = 72
    /// Below this width there is no band at all.
    static let banded: CGFloat = 52

    private func pill(_ text: String) -> some View {
        Text(text).font(.system(size: 10, weight: .bold, design: .rounded)).foregroundStyle(.white).lineLimit(1).fixedSize()
            .padding(.horizontal, 6).frame(height: 16).background(Capsule(style: .circular).fill(Kit.action))
    }

    /// Under the sprite: affinity, level and stars when there is room; the level and "5★" when the card is small.
    @ViewBuilder private func band(_ data: HeroData) -> some View {
        if let badge {
            // A badge takes the band's right side, never the sprite: "Leader", "Prize 5", "9-3".
            HStack(spacing: 3) {
                if let hero { Text("\(hero.level)").font(Kit.figure(width < HeroCard.narrow ? 10.5 : 11.5)).foregroundStyle(.white).fixedSize() }
                Spacer(minLength: 1)
                pill(badge)
            }
            .padding(.horizontal, 3)
        } else if let hero { band(data, hero) } else {
            // Someone not owned: the rarity, in its pips.
            HStack(spacing: 2) {
                ForEach(0..<data.rarity.pips, id: \.self) { _ in Image(systemName: "diamond.fill").font(.system(size: width < HeroCard.narrow ? 5 : 6)) }
            }
            .foregroundStyle(Kit.rarity(data.rarity))
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private func band(_ data: HeroData, _ hero: Hero) -> some View {
        if width < HeroCard.narrow {
            HStack(spacing: 2) {
                Text("\(hero.level)").font(Kit.figure(10.5)).foregroundStyle(.white)
                Spacer(minLength: 1)
                Text("\(hero.stars)★").font(Kit.figure(10.5)).foregroundStyle(Kit.gold)
            }
            .padding(.horizontal, 5)
        } else {
            HStack(spacing: 4) {
                Image(systemName: data.affinity.symbol).font(.system(size: 8.5, weight: .bold)).foregroundStyle(data.affinity.color).fixedSize()
                Text("\(hero.level)").font(Kit.figure(11.5)).foregroundStyle(.white).fixedSize().layoutPriority(2)
                Spacer(minLength: 2)
                // Always "5★": the same writing on every card of a grid.
                Text("\(hero.stars)★").font(Kit.figure(11)).foregroundStyle(Kit.gold).fixedSize()
            }
            .padding(.horizontal, 6)
        }
    }

    var body: some View {
        let color = Kit.rarity(data.rarity), shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let art = (width * 0.92).rounded()
        VStack(spacing: 5) {
            VStack(spacing: 0) {
                ZStack {
                    LinearGradient(colors: [color.opacity(isUnknown ? 0.12 : 0.32), color.opacity(0.08)], startPoint: .top, endPoint: .bottom)
                    RadialGradient(colors: [color.opacity(isUnknown ? 0.1 : 0.32), .clear], center: .center, startRadius: 2, endRadius: art * 0.55)
                    Face(kind: data.id, size: art - 8, isUnknown: isUnknown).frame(width: art - 8, height: art - 8)
                }
                .frame(width: width, height: art)
                // Too small for a band: the sprite and its rarity's frame say enough; the row around it says the rest.
                if width >= HeroCard.banded { band(data).frame(width: width, height: HeroCard.band).background(Color.black.opacity(0.35)) }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(isSelected ? Kit.action : color.opacity(0.55), lineWidth: isSelected ? 2 : 1))
            // The name under the card, in a space of the same height for every card: names stay in line.
            if showsName && width >= HeroCard.named {
                Text(isUnknown ? " " : data.shortName).font(.system(size: 11, weight: .medium)).lineLimit(2).minimumScaleFactor(0.9)
                    .multilineTextAlignment(.center)
                    .frame(width: width, height: 30, alignment: .top)
            } else if let badge, width < HeroCard.banded {
                pill(badge).frame(height: 16)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isUnknown ? tr("Unknown hero", "Héros inconnu") : "\(data.name.text), \(data.rarity.name.text)" + (hero.map { ", \(tr("level", "niveau")) \($0.level), \($0.stars) ★" } ?? ""))
    }
}

/// The five ways, on top as in Tokedex; a count where something waits for the player.
struct KitTabs: View {
    @Environment(Navigator.self) private var navigator
    var badges: [Tab: Int] = [:]

    static let height: CGFloat = 52

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Tab.allCases, id: \.self) { tab in
                let isOn = navigator.tab == tab
                Button { navigator.tab = tab; navigator.path = [] } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.symbol).font(.system(size: 14, weight: .semibold))
                            .overlay(alignment: .topTrailing) {
                                if let n = badges[tab], n > 0 {
                                    Text(n > 99 ? "99+" : "\(n)").font(.system(size: 9, weight: .bold, design: .rounded)).foregroundStyle(.white).fixedSize()
                                        .padding(.horizontal, 3.5).frame(minWidth: 15, minHeight: 15).background(Capsule(style: .circular).fill(Kit.action))
                                        .overlay(Capsule(style: .circular).strokeBorder(Kit.ground, lineWidth: 1.5)).fixedSize().offset(x: 16, y: -5)
                                }
                            }
                        Text(tab.name).font(.system(size: 10.5, weight: .medium)).lineLimit(1).minimumScaleFactor(0.85)
                    }
                    .foregroundStyle(isOn ? Kit.action : Color.secondary)
                    .frame(maxWidth: .infinity).frame(height: 44)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(isOn ? Kit.action.opacity(0.15) : Color.clear))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Kit.card))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(Kit.hairline))
    }
}

extension HeroData {
    /// The name as cards and sentences say it: before a comma's title ("Purgatos" for "Purgatos, the Realmkeeper"), with
    /// hyphens that never break a line ("Bouclier-Rouge" stays whole).
    var shortName: String {
        let name = self.name.text
        let head = name.components(separatedBy: ", ").first ?? name
        return head.replacingOccurrences(of: "-", with: "\u{2011}")
    }
}
