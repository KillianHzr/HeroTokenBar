import HeroRules
import SwiftUI

/// What the hero wears, slot by slot, as the steward placed it: each piece with its main stat and its set; an empty slot
/// says where pieces come from. A piece opens its own page (to lock it).
struct HeroGearPart: View {
    let store: AccountStore
    let hero: Hero
    let sheet: Sheet
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let worn = store.account.gear(of: hero)
        let sets = sheet.sets.sorted { $0.key.rawValue < $1.key.rawValue }
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                KitSection(text: tr("Gear", "Équipement"), trailing: tr("the steward equips", "l'intendant équipe"))
                InfoButton(.gear)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(Slot.allCases, id: \.self) { slot in
                    if let piece = worn.first(where: { $0.slot == slot }) { cell(piece) } else { empty(slot) }
                }
            }
            if !sets.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(tr("Sets", "Sets")).font(Kit.small).foregroundStyle(.secondary)
                    Text(sets.map { set, times in set.name.text + (times > 1 ? " ×\(times)" : "") }.joined(separator: " · ")).font(Kit.small)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    InfoButton(.sets).padding(.vertical, -4)
                }
            }
        }
        .kitCard()
    }

    private func cell(_ piece: Piece) -> some View {
        Button { navigator.open(.piece(piece.id)) } label: {
            HStack(spacing: 8) {
                tile(piece)
                VStack(alignment: .leading, spacing: 1) {
                    Text(HeroGearPart.main(piece)).font(.system(size: 12.5, weight: .semibold).monospacedDigit()).lineLimit(1)
                    Text((piece.set?.name.text ?? piece.slot.name.text) + " · \(piece.stars)★" + (piece.level > 0 ? " +\(piece.level)" : ""))
                        .font(Kit.small).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                if piece.isLocked { Image(systemName: "lock.fill").font(.system(size: 9)).foregroundStyle(.tertiary).help(tr("Locked", "Verrouillée")) }
            }
            .padding(6)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Kit.card))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("\(piece.slot.name.text), \(piece.rarity.name.text)")
    }

    /// The main stat: "ATK +16%", "HP +1,426" (thousands apart, as every figure of the page).
    static func main(_ piece: Piece) -> String {
        let stat = piece.main.stat, value = piece.mainValue
        let isShare = { if case .share = piece.main { true } else { false } }() || stat.isPercent
        return "\(stat.name.text) +" + (isShare ? Numbers.percent(value, digits: 1) : Numbers.full(Int(value.rounded())))
    }

    /// The slot's symbol on its rarity's color, the rarity's pips under it.
    private func tile(_ piece: Piece) -> some View {
        let color = Kit.rarity(piece.rarity), shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return VStack(spacing: 3) {
            Image(systemName: piece.slot.symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(0.92))
            HStack(spacing: 1.5) { ForEach(0..<piece.rarity.pips, id: \.self) { _ in Image(systemName: "diamond.fill").font(.system(size: 3.6)) } }
                .foregroundStyle(color)
        }
        .frame(width: 36, height: 36)
        .background(shape.fill(color.opacity(0.2)))
        .overlay(shape.strokeBorder(color.opacity(0.5)))
    }

    private func empty(_ slot: Slot) -> some View {
        HStack(spacing: 8) {
            Image(systemName: slot.symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(.tertiary)
                .frame(width: 36, height: 36)
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.white.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
            VStack(alignment: .leading, spacing: 1) {
                Text(slot.name.text).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(.secondary).lineLimit(1)
                Text(slot.isTrinket ? tr("colossus, trials", "Colosse, épreuves") : tr("campaign, dungeons", "campagne, donjons")).font(Kit.small).foregroundStyle(.tertiary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Kit.card.opacity(0.5)))
        .help(slot.isTrinket ? tr("Empty: the Colossus and trials give trinkets", "Vide : le Colosse et les épreuves donnent des bijoux")
              : tr("Empty: the campaign and dungeons give gear", "Vide : la campagne et les donjons donnent de l'équipement"))
    }
}
