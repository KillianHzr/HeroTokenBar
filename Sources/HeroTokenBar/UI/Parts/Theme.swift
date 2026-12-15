import HeroRules
import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// The colors every page still names, now Tokedex's: a neutral dark, soft cards, white text in three strengths, blue for
/// better and orange for worse (never alone: always with a sign or a word). `Kit` holds the rest.
enum Ink {
    static let pit = Color(hex: 0x0E0E10)
    static let cave = Kit.ground
    static let slab = Kit.card
    static let ledge = Kit.raised
    static let seam = Color.white.opacity(0.12)
    static let bone = Color(hex: 0xF5F5F7)
    static let ash = Color(hex: 0xAEAEB2)
    static let dust = Color(hex: 0x8E8E93)
    static let lantern = Kit.gold
    static let coal = Kit.worse
    static let tide = Kit.better
    static let gold = Kit.gold
    static let essence = Kit.rarity(.epic)
    static let trim = Kit.hairline
    static let trimDim = Kit.hairline
    static let panelTop = Color(hex: 0x1C1C1F)
    static let panelLow = Color(hex: 0x18181B)
}

extension Rarity {
    var color: Color { Kit.rarity(self) }

    /// What stands behind something this rare: its color, faint.
    var backdrop: LinearGradient {
        LinearGradient(colors: [Kit.rarity(self).opacity(0.3), Kit.rarity(self).opacity(0.08)], startPoint: .top, endPoint: .bottom)
    }
}

extension Affinity {
    /// Never alone: always with its symbol.
    var color: Color {
        switch self {
        case .tide: Color(hex: 0x6FC8FF)
        case .ember: Color(hex: 0xFF9A4D)
        case .grove: Color(hex: 0x7FE0C8)
        case .void: Color(hex: 0xC6A6FF)
        }
    }

    var symbol: String {
        switch self {
        case .tide: "drop.fill"
        case .ember: "flame.fill"
        case .grove: "leaf.fill"
        case .void: "eye.fill"
        }
    }
}

extension Role {
    var symbol: String {
        switch self {
        case .attack: "bolt.fill"
        case .defense: "shield.lefthalf.filled"
        case .health: "heart.fill"
        case .support: "sparkles"
        }
    }
}

extension HeroRules.Faction {
    var color: Color {
        switch id {
        case "sunguard": Color(hex: 0xFFD27A)
        case "mistblades": Color(hex: 0x9FE6D8)
        case "dunes": Color(hex: 0xF2B56B)
        case "abyss": Color(hex: 0xC08CF2)
        case "primal": Color(hex: 0xFF9C6B)
        case "frostborn": Color(hex: 0x8FD8FF)
        case "clockwork": Color(hex: 0xC9CFDA)
        case "stone": Color(hex: 0xB7C29A)
        case "conclave": Color(hex: 0x9DB0FF)
        case "pack": Color(hex: 0xA8E39A)
        case "free": Color(hex: 0xE8C9A0)
        case "wanderers": Color(hex: 0xE0A8D8)
        default: Color(hex: 0xFF8FA8)
        }
    }

    var symbol: String {
        switch id {
        case "sunguard": "sun.max.fill"
        case "mistblades": "wind"
        case "dunes": "hourglass"
        case "abyss": "moon.fill"
        case "primal": "pawprint.fill"
        case "frostborn": "snowflake"
        case "clockwork": "gearshape.fill"
        case "stone": "mountain.2.fill"
        case "conclave": "book.closed.fill"
        case "pack": "hare.fill"
        case "free": "flag.fill"
        case "wanderers": "figure.walk"
        default: "sparkle"
        }
    }

    /// The painted place behind its page.
    var scene: String { Place.of(faction: id).scene }
}

/// The thirteen painted places of the pack, and the light and the dark of each.
enum Place: String, CaseIterable {
    case cellars, warrens, mines, drowned, catacombs, silk, forge, frozen, vaults, court, hoard, infernal, abyss

    var scene: String { "place/\(rawValue)" }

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

    /// A chapter of the campaign, from 1.
    /// A chapter of the road (`StageID.number`, 1 to 48): the scene the rules give it.
    static func of(chapter number: Int) -> Place {
        Place(rawValue: Campaign.places[max(1, min(Campaign.places.count, number)) - 1].scene) ?? .cellars
    }

    static func of(faction: String) -> Place {
        switch faction {
        case "sunguard": .court
        case "mistblades": .silk
        case "dunes": .mines
        case "abyss": .abyss
        case "primal": .infernal
        case "frostborn": .frozen
        case "clockwork": .forge
        case "stone": .catacombs
        case "conclave": .vaults
        case "pack": .hoard
        case "free": .cellars
        case "wanderers": .warrens
        default: .abyss
        }
    }

    static func of(_ venue: Venue) -> Place {
        switch venue {
        case .campaign(let id): of(chapter: id.chapter)
        case .dungeon(let d, _): [.infernal, .frozen, .forge, .silk, .catacombs, .drowned, .infernal, .hoard, .abyss][Dungeon.allCases.firstIndex(of: d) ?? 0]
        case .colossus: .frozen
        case .tower: .vaults
        case .trial(let f, _): of(faction: f)
        case .arena: .court
        }
    }
}

/// The system's type, as Tokedex writes: rounded and bold for titles and figures, plain for what is read.
enum Letters {
    static func title(_ size: CGFloat = 24) -> Font { .system(size: size * 0.85, weight: .bold, design: .rounded) }
    static func figure(_ size: CGFloat) -> Font { .system(size: size * 0.9, weight: .semibold, design: .rounded).monospacedDigit() }

    static let heading = Font.system(size: 17, weight: .bold, design: .rounded)
    static let display = Font.system(size: 15, weight: .semibold, design: .rounded)
    static let depth = Font.system(size: 44, weight: .bold, design: .rounded).monospacedDigit()
    static let number = Font.system(size: 19, weight: .bold, design: .rounded).monospacedDigit()
    static let tiny = Font.system(size: 10, weight: .bold, design: .rounded)
    static let body = Kit.body
    static let small = Kit.small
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

/// A panel as the games draw them: deep blue, a thin gold trim, a light on its top edge.
struct SlabStyle: ViewModifier {
    var fill: Color = Ink.slab
    var edge: Color = .clear
    var padding: CGFloat = 12

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: Kit.radius, style: .continuous).fill(Kit.card)
                    if fill != Ink.slab { RoundedRectangle(cornerRadius: Kit.radius, style: .continuous).fill(fill) }
                }
            }
            .overlay(RoundedRectangle(cornerRadius: Kit.radius, style: .continuous).strokeBorder(edge == .clear ? Kit.hairline : edge, lineWidth: 1))
    }
}

extension View {
    /// A pane of glass to write on.
    func slab(_ fill: Color = Ink.slab, edge: Color = .clear, padding: CGFloat = 12) -> some View {
        modifier(SlabStyle(fill: fill, edge: edge, padding: padding))
    }
}
