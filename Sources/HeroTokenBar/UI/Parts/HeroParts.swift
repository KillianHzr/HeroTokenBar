import HeroRules
import SwiftUI

/// Someone of the roster as they stand, their pixels kept sharp. Not met yet: a black shape.
struct Face: View {
    let kind: String
    var size: CGFloat = 64
    var isUnknown = false

    var body: some View {
        let still = Art.image("u/\(kind)")
        Pixels(isUnknown ? still.map { Art.dyed($0, .shadow) } : still, size: size)
            .accessibilityLabel(isUnknown ? tr("Unknown hero", "Héros inconnu") : Roster.byID[kind]?.name.text ?? kind)
    }
}

/// Someone as a portrait: the top of a standing figure, the whole of a beast. Not met yet: a black shape.
struct Bust: View {
    let kind: String
    var size: CGFloat = 64
    var isUnknown = false

    var body: some View {
        let still = Art.bust("u/\(kind)")
        Pixels(isUnknown ? still.map { Art.dyed($0, .shadow) } : still, size: size)
            .accessibilityLabel(isUnknown ? tr("Unknown hero", "Héros inconnu") : Roster.byID[kind]?.name.text ?? kind)
    }
}

/// Stars of a hero: gold for its rank, the ascended ones in a lighter hue. Read without color: they are counted.
struct StarRow: View {
    let stars: Int
    var ascension = 0
    var size: CGFloat = 8

    var body: some View {
        HStack(spacing: size * 0.12) {
            ForEach(0..<max(1, stars), id: \.self) { i in
                Image(systemName: "star.fill").font(.system(size: size)).foregroundStyle(i < ascension ? Color(hex: 0xFFE9BD) : Ink.gold)
                    .overlay { if i < ascension { Image(systemName: "star").font(.system(size: size)).foregroundStyle(Color(hex: 0xC27A1E)) } }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(tr("\(stars) stars, ascended \(ascension) times", "\(stars) étoiles, \(ascension) ascensions"))
    }
}

/// An affinity: its symbol in its color, never the color alone.
struct AffinityBadge: View {
    let affinity: Affinity
    var size: CGFloat = 12

    var body: some View {
        Image(systemName: affinity.symbol).font(.system(size: size, weight: .bold)).foregroundStyle(affinity.color)
            .frame(width: size * 1.7, height: size * 1.7).background(.black.opacity(0.45), in: Circle())
            .help(affinity.name.text).accessibilityLabel(affinity.name.text)
    }
}

struct RoleBadge: View {
    let role: Role
    var size: CGFloat = 11

    var body: some View {
        Image(systemName: role.symbol).font(.system(size: size, weight: .bold)).foregroundStyle(Ink.bone)
            .frame(width: size * 1.8, height: size * 1.8).background(.black.opacity(0.45), in: Circle())
            .help(role.name.text).accessibilityLabel(role.name.text)
    }
}

struct FactionBadge: View {
    let faction: String
    var size: CGFloat = 11
    var showsName = false

    var body: some View {
        let f = Faction.byID[faction]
        HStack(spacing: 4) {
            Image(systemName: f?.symbol ?? "questionmark").font(.system(size: size, weight: .semibold)).foregroundStyle(f?.color ?? Ink.ash)
            if showsName { Text(f?.name.text ?? faction).font(Letters.figure(size + 2)).foregroundStyle(Ink.bone) }
        }
        .help(f?.name.text ?? faction)
    }
}

/// A hero as the games show them: a square portrait in a frame of its rarity, the stars on top, the level in a corner,
/// the affinity in another, the name under it. Not met yet: a black shape, no name.
struct HeroTile: View {
    let data: HeroData
    var hero: Hero?
    var width: CGFloat = 92
    var isSelected = false
    var isUnknown = false
    /// A word over the card: "Team", "Training"...
    var tag: String?

    var body: some View {
        HeroCard(data: data, hero: hero, width: width, badge: tag, isSelected: isSelected, isUnknown: isUnknown)
    }
}

/// A face in a circle, for lists and teams.
struct Portrait: View {
    let data: HeroData
    var size: CGFloat = 38
    var isUnknown = false

    var body: some View {
        ZStack { Circle().fill(data.rarity.backdrop); Bust(kind: data.id, size: size * 0.95, isUnknown: isUnknown).offset(y: size * 0.04) }
            .frame(width: size, height: size).clipShape(Circle()).overlay(Circle().strokeBorder(data.rarity.color.opacity(0.65), lineWidth: 1))
    }
}

extension Item {
    /// A symbol for things that have no picture of their own.
    var symbol: String {
        switch self {
        case .gold: "circle.hexagongrid.fill"
        case .crystals: "suit.diamond.fill"
        case .medals: "medal.fill"
        case .shard: "seal.fill"
        case .book: "book.closed.fill"
        case .scroll: "scroll.fill"
        case .potion: "flask.fill"
        case .spirit: "sparkle"
        case .key(let k):
            switch k {
            case .colossus: "key.fill"
            case .tower: "key.horizontal.fill"
            case .trial: "key.radiowaves.forward.fill"
            case .arena: "ticket.fill"
            }
        case .fragment: "puzzlepiece.fill"
        }
    }

    var color: Color {
        switch self {
        case .gold: Ink.gold
        case .crystals: Color(hex: 0x8FE3FF)
        case .medals: Color(hex: 0xE8C27A)
        case .shard(let k):
            switch k {
            case .common: Color(hex: 0xA9E8C8)
            case .ancient: Color(hex: 0x6FB5FF)
            case .void: Color(hex: 0xC6A6FF)
            case .sacred: Color(hex: 0xFFC44F)
            case .primal: Color(hex: 0xFF6B8E)
            }
        case .book(let r): r.color
        case .scroll(let s): s == .plain ? Ink.ash : s == .advanced ? Color(hex: 0x6FB5FF) : Ink.gold
        case .potion(let a, _): a.color
        case .spirit: Color(hex: 0xFFE9BD)
        case .key: Ink.lantern
        case .fragment: Rarity.mythic.color
        }
    }
}

/// An item's symbol, in its color.
struct ItemIcon: View {
    let item: Item
    var size: CGFloat = 16

    var body: some View {
        Group {
            if item == .gold, let image = Art.image("icon/gold") { Pixels(image, size: size) } else {
                Image(systemName: item.symbol).font(.system(size: size * 0.8, weight: .semibold)).foregroundStyle(item.color).frame(width: size, height: size)
            }
        }
        .help(item.name.text)
        .accessibilityLabel(item.name.text)
    }
}

/// An item and how much of it.
struct ItemAmount: View {
    let item: Item
    let amount: Double
    var size: CGFloat = 15
    var isShort = false

    var body: some View {
        HStack(spacing: 3) {
            ItemIcon(item: item, size: size)
            Text(Numbers.short(amount)).font(Letters.figure(size)).foregroundStyle(isShort ? Ink.coal : Ink.bone).monospacedDigit()
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// What a loot holds, side by side.
struct LootRow: View {
    let loot: Loot

    var body: some View {
        let items = loot.items.compactMap { id, amount in Item(id: id).map { ($0, amount) } }.sorted { $0.0.id < $1.0.id }
        HStack(spacing: 10) {
            if loot.xp > 0 { Chip { Text("XP +\(Numbers.short(loot.xp))") } }
            ForEach(items, id: \.0.id) { item, amount in ItemAmount(item: item, amount: amount) }
            ForEach(loot.pieces) { piece in PieceTile(piece: piece, size: 26) }
            ForEach(loot.heroes, id: \.self) { kind in if let data = Roster.byID[kind] { Portrait(data: data, size: 24) } }
        }
    }
}

/// A piece of gear in its niche: its slot, its stars, its level, its set.
struct PieceTile: View {
    let piece: Piece
    var size: CGFloat = 46
    var isSelected = false

    var body: some View {
        let band = max(12, (size * 0.3).rounded())
        VStack(spacing: 0) {
            ZStack {
                piece.rarity.backdrop
                Image(systemName: piece.slot.symbol).font(.system(size: size * 0.34, weight: .semibold)).foregroundStyle(.white.opacity(0.9))
            }
            .frame(width: size, height: size - band)
            .overlay(alignment: .topLeading) { if piece.isLocked { Image(systemName: "lock.fill").font(.system(size: 7)).foregroundStyle(.white.opacity(0.85)).padding(3) } }
            // Under the symbol, never over it: the level and the stars.
            HStack(spacing: 1) {
                if piece.level > 0 { Text("+\(piece.level)").font(.system(size: band * 0.72, weight: .bold, design: .rounded)).foregroundStyle(.white).fixedSize() }
                Spacer(minLength: 0)
                Text("\(piece.stars)★").font(.system(size: band * 0.72, weight: .bold, design: .rounded)).foregroundStyle(Kit.gold).fixedSize()
            }
            .padding(.horizontal, 3)
            .frame(width: size, height: band)
            .background(Color.black.opacity(0.35))
        }
        .clipShape(RoundedRectangle(cornerRadius: max(6, size * 0.2), style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: max(6, size * 0.2), style: .continuous).strokeBorder(isSelected ? Kit.action : piece.rarity.color.opacity(0.55), lineWidth: isSelected ? 2 : 1))
        .contentShape(Rectangle())
        .help("\(piece.slot.name.text), \(piece.rarity.name.text)\(piece.set.map { ", " + $0.name.text } ?? "")")
    }
}

extension Slot {
    var symbol: String {
        switch self {
        case .weapon: "hammer.fill"
        case .helmet: "crown.fill"
        case .shield: "shield.fill"
        case .gloves: "hand.raised.fill"
        case .chest: "tshirt.fill"
        case .boots: "shoeprints.fill"
        case .ring: "circle.circle"
        case .amulet: "drop.circle.fill"
        case .banner: "flag.fill"
        }
    }
}

extension Bonus {
    /// "ATK +12%", "SPD +18".
    var text: String {
        switch kind {
        case .share(let stat): "\(stat.name.text) +\(Numbers.plain(value))\(Lang.current == .fr ? "\u{00A0}%" : "%")"
        case .flat(let stat): stat.isPercent ? "\(stat.name.text) +\(Numbers.plain(value))\(Lang.current == .fr ? "\u{00A0}%" : "%")" : "\(stat.name.text) +\(Numbers.plain(value))"
        }
    }
}

/// A hero's stats, two by two.
struct StatGrid: View {
    let stats: Stats
    var compared: Stats?

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
            ForEach(Array(stride(from: 0, to: Stat.allCases.count, by: 2)), id: \.self) { i in
                GridRow {
                    cell(Stat.allCases[i])
                    if i + 1 < Stat.allCases.count { cell(Stat.allCases[i + 1]) }
                }
            }
        }
    }

    private func cell(_ stat: Stat) -> some View {
        HStack(spacing: 6) {
            Text(stat.name.text).font(Letters.figure(13)).foregroundStyle(Ink.ash).frame(width: 62, alignment: .leading)
            Text(stat.isPercent ? Numbers.percent(stats[stat]) : Numbers.plain(stats[stat])).font(Letters.figure(15)).foregroundStyle(Ink.bone).monospacedDigit()
            if let compared, abs(compared[stat] - stats[stat]) >= 0.5 { GainLabel(gain: (compared[stat] - stats[stat]) / max(1, stats[stat])) }
        }
    }
}

extension EffectKind {
    /// The small picture of the effect over a fighter.
    var symbol: String {
        switch self {
        case .attackUp, .attackDown: "bolt.fill"
        case .defenseUp, .defenseDown: "shield.fill"
        case .speedUp, .speedDown: "hare.fill"
        case .critRateUp, .critRateDown, .critDamageUp, .critDamageDown: "scope"
        case .accuracyUp, .accuracyDown: "target"
        case .resistanceUp, .resistanceDown: "circle.dotted"
        case .shield: "shield.lefthalf.filled"
        case .blockDamage: "xmark.shield.fill"
        case .unkillable: "infinity"
        case .counterattack: "arrow.uturn.left"
        case .protection: "person.2.fill"
        case .regeneration: "cross.fill"
        case .reflect: "arrow.triangle.swap"
        case .blockDebuffs: "nosign"
        case .strengthen: "figure.strengthtraining.traditional"
        case .veil: "eye.slash.fill"
        case .weaken: "heart.slash.fill"
        case .poison: "drop.fill"
        case .burn: "flame.fill"
        case .stun: "star.fill"
        case .freeze: "snowflake"
        case .sleep: "moon.zzz.fill"
        case .provoke: "exclamationmark"
        case .fear: "exclamationmark.triangle.fill"
        case .blockBuffs: "slash.circle"
        case .silence: "speaker.slash.fill"
        case .healReduction: "bandage.fill"
        case .leech: "drop.triangle.fill"
        case .hex: "sparkle"
        case .bomb: "circle.circle.fill"
        }
    }
}
