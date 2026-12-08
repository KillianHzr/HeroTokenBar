import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// Night, and what a lantern finds in it. Good news is blue, bad news is orange, and neither goes without a sign or a
/// word: no meaning rests on red against green.
enum Ink {
    static let pit = Color(hex: 0x07080D)
    static let cave = Color(hex: 0x0D0F17)
    /// What lies on the dark: glass, not stone.
    static let slab = Color.white.opacity(0.065)
    static let ledge = Color.white.opacity(0.13)
    static let seam = Color.white.opacity(0.16)
    static let bone = Color(hex: 0xF6F4EE)
    static let ash = Color(hex: 0xB4B9C9)
    static let dust = Color(hex: 0x8289A0)
    static let lantern = Color(hex: 0xFFCB7A)
    static let coal = Color(hex: 0xFF9466)
    static let tide = Color(hex: 0x79D2FF)
    static let gold = Color(hex: 0xFFD98A)
    static let essence = Color(hex: 0xC9A8FF)
}

extension Rarity {
    var color: Color {
        switch self {
        case .common: Color(hex: 0xA3AABB)
        case .fine: Color(hex: 0x8FD6CE)
        case .rare: Color(hex: 0x5AAEFF)
        case .epic: Color(hex: 0xB98AFF)
        case .legendary: Color(hex: 0xFFC44F)
        case .mythic: Color(hex: 0xFF6B8E)
        }
    }

    /// What stands behind something this rare, from the bottom up.
    var backdrop: LinearGradient {
        let (low, high): (UInt32, UInt32) = switch self {
        case .common: (0x3A4152, 0x1B1F2A)
        case .fine: (0x2C5A5C, 0x18262C)
        case .rare: (0x2A63B0, 0x14233F)
        case .epic: (0x6A3FB8, 0x231744)
        case .legendary: (0xC27A1E, 0x3B2410)
        case .mythic: (0xC2264F, 0x35102F)
        }
        return LinearGradient(colors: [Color(hex: low), Color(hex: high)], startPoint: .bottom, endPoint: .top)
    }
}

extension Element {
    var color: Color {
        switch self {
        case .physical: Color(hex: 0xE9E6DF)
        case .fire: Color(hex: 0xFF9450)
        case .frost: Color(hex: 0x8FE0FF)
        case .storm: Color(hex: 0xA9B4FF)
        case .venom: Color(hex: 0xD3E05A)
        case .shadow: Color(hex: 0xC08CF2)
        case .light: Color(hex: 0xFFE89A)
        }
    }

    var glyph: String { "glyph/\(rawValue)" }
}

extension Origin {
    var color: Color {
        switch self {
        case .crown: Color(hex: 0xFFD27A)
        case .road: Color(hex: 0xFF7F73)
        case .sands: Color(hex: 0xF2B56B)
        case .moonless: Color(hex: 0xC08CF2)
        case .winter: Color(hex: 0x8FD8FF)
        case .wilds: Color(hex: 0x8FE3C0)
        case .free: Color(hex: 0xD5DBEA)
        }
    }

    var symbol: String {
        switch self {
        case .crown: "sun.max.fill"
        case .road: "flag.fill"
        case .sands: "hourglass"
        case .moonless: "moonphase.new.moon"
        case .winter: "snowflake"
        case .wilds: "leaf.fill"
        case .free: "bolt.horizontal.fill"
        }
    }

    var scene: String { "origin/\(rawValue)" }
}

extension Biome {
    /// The light of the place, and the color of its dark.
    var light: Color {
        switch self {
        case .cellars: Color(hex: 0xD9B8E0)
        case .warrens: Color(hex: 0x6FE3DC)
        case .mines: Color(hex: 0xFFC56E)
        case .drowned: Color(hex: 0x63DCE0)
        case .catacombs: Color(hex: 0x8DEBDD)
        case .silk: Color(hex: 0xF5B5C4)
        case .forge: Color(hex: 0xFFB45E)
        case .frozen: Color(hex: 0x9DE3F5)
        case .vaults: Color(hex: 0xD9A0FF)
        case .court: Color(hex: 0xB79BFF)
        case .hoard: Color(hex: 0x8FE8BE)
        case .infernal: Color(hex: 0xFF8E7E)
        case .abyss: Color(hex: 0xFF86A6)
        }
    }

    var deep: Color {
        switch self {
        case .cellars: Color(hex: 0x120D1B)
        case .warrens: Color(hex: 0x07171E)
        case .mines: Color(hex: 0x150F0B)
        case .drowned: Color(hex: 0x05161C)
        case .catacombs: Color(hex: 0x08161A)
        case .silk: Color(hex: 0x14121E)
        case .forge: Color(hex: 0x0E0F1E)
        case .frozen: Color(hex: 0x0A1220)
        case .vaults: Color(hex: 0x140B1C)
        case .court: Color(hex: 0x0C0A20)
        case .hoard: Color(hex: 0x0A1714)
        case .infernal: Color(hex: 0x1A090D)
        case .abyss: Color(hex: 0x150A14)
        }
    }

    var scene: String { "place/\(rawValue)" }
}

/// Three voices: carved letters for names, narrow ones for figures and labels, the system's own for what is read.
enum Letters {
    /// Names of people and places.
    static func title(_ size: CGFloat = 24) -> Font { make("Marcellus-Regular", size) }
    static func figure(_ size: CGFloat) -> Font { make("BarlowCondensed-SemiBold", size) }

    static let heading = make("BarlowCondensed-SemiBold", 21)
    static let display = make("BarlowCondensed-SemiBold", 17)
    static let depth = make("BarlowCondensed-Bold", 58)
    static let number = make("BarlowCondensed-Bold", 21)
    static let tiny = make("BarlowCondensed-Bold", 10.5)
    static let body = Font.system(size: 12.5, weight: .medium)
    static let small = Font.system(size: 11)

    private static func make(_ name: String, _ size: CGFloat) -> Font {
        _ = Resources.fonts
        return .custom(name, fixedSize: size)
    }
}

/// The shape of everything that can be touched.
struct Block: InsettableShape {
    var radius: CGFloat = 13
    var inset: CGFloat = 0

    func path(in frame: CGRect) -> Path {
        Path(roundedRect: frame.insetBy(dx: inset, dy: inset), cornerRadius: max(0, radius - inset), style: .continuous)
    }

    func inset(by amount: CGFloat) -> Block { Block(radius: radius, inset: inset + amount) }
}

struct SlabStyle: ViewModifier {
    var fill: Color = Ink.slab
    var edge: Color = .clear
    var padding: CGFloat = 12

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fill, in: Block())
            .overlay(Block().strokeBorder(edge, lineWidth: 1.5))
    }
}

extension View {
    /// A pane of glass to write on.
    func slab(_ fill: Color = Ink.slab, edge: Color = .clear, padding: CGFloat = 12) -> some View {
        modifier(SlabStyle(fill: fill, edge: edge, padding: padding))
    }
}
