import HeroRules
import SwiftUI

/// The vault: every piece of gear the guild holds, worn or free, as small tiles to sort and open. The steward equips, upgrades
/// and sells by the programme; the player looks, and may lock or sell a piece.
struct GearPage: View {
    enum Worn: Hashable { case all, worn, free }
    enum Order: Hashable { case rarity, level, stars }

    let store: AccountStore
    @Environment(Navigator.self) private var navigator
    @State private var slot: Slot?
    @State private var set: GearSet?
    @State private var rarity: Rarity?
    @State private var worn = Worn.all
    @State private var order = Order.rarity

    private var account: Account { store.account }

    private var shown: [Piece] {
        let pieces = account.pieces.filter { piece in
            (slot == nil || piece.slot == slot) && (set == nil || piece.set == set) && (rarity == nil || piece.rarity == rarity)
                && (worn == .all || (worn == .worn) == (piece.wornBy != nil))
        }
        return pieces.sorted { a, b in
            switch order {
            case .rarity: (a.rarity, a.level, a.stars, a.id) > (b.rarity, b.level, b.stars, b.id)
            case .level: (a.level, a.rarity, a.stars, a.id) > (b.level, b.rarity, b.stars, b.id)
            case .stars: (a.stars, a.rarity, a.level, a.id) > (b.stars, b.rarity, b.level, b.id)
            }
        }
    }

    static let columns = 6

    var body: some View {
        PageFrame(title: tr("The vault", "Le coffre"),
                  purpose: tr("Every piece of gear you hold, worn or free. The steward equips, upgrades and sells; touch a piece to see it.", "Toutes les pièces d'équipement, portées ou libres. L'intendant équipe, améliore et vend ; touche une pièce pour la voir."),
                  topic: .gear, trailing: AnyView(ItemAmount(item: .gold, amount: account.wallet[.gold], size: 14))) {
            if account.pieces.isEmpty {
                HStack(spacing: 10) {
                    KitIcon(symbol: "shield", color: .secondary)
                    Text(tr("The vault is empty: gear drops in the campaign and the dungeons, and the steward puts it on.", "Le coffre est vide : l'équipement tombe en campagne et dans les donjons, et l'intendant l'enfile."))
                        .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .kitCard()
            } else {
                counts
                steward
                filters
                let pieces = shown
                header(pieces.count)
                if pieces.isEmpty {
                    HStack(spacing: 10) {
                        KitIcon(symbol: "line.3.horizontal.decrease", color: .secondary, size: 30)
                        Text(tr("Nothing matches these filters.", "Rien ne correspond à ces filtres.")).font(Kit.small).foregroundStyle(.secondary)
                        Spacer(minLength: 4)
                        Button(tr("Clear", "Effacer")) { slot = nil; set = nil; rarity = nil; worn = .all }.buttonStyle(.kitQuiet)
                    }
                    .kitCard(padding: 10)
                } else {
                    legend
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: GearPage.columns), spacing: 6) {
                        ForEach(pieces) { piece in
                            Button { navigator.open(.piece(piece.id)) } label: { VaultTile(piece: piece) }.buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    // MARK: Counts

    private var counts: some View {
        let worn = account.pieces.filter { $0.wornBy != nil }.count, best = account.pieces.map(\.level).max() ?? 0
        return HStack(spacing: 6) {
            KitTile(label: tr("Pieces", "Pièces"), value: "\(account.pieces.count)", symbol: "archivebox.fill")
            KitTile(label: tr("Worn", "Portées"), value: "\(worn)", symbol: "person.fill")
            KitTile(label: tr("Best", "Meilleure"), value: "+\(best)", symbol: "hammer.fill")
        }
    }

    private var steward: some View {
        let below = account.programme.sellsBelow
        return HStack(spacing: 10) {
            KitIcon(symbol: "gearshape.2.fill", color: .secondary, size: 30)
            Text(below.map { tr("The steward equips the teams, upgrades their pieces and sells new \(GearPage.under($0, en: true)) pieces. Of the free pieces, it keeps the best \(Play.keptPerSlot) of each kind.", "L'intendant équipe les équipes, améliore leurs pièces et vend les nouvelles pièces \(GearPage.under($0, en: false)). Des pièces libres, il garde les \(Play.keptPerSlot) meilleures de chaque sorte.") }
                 ?? tr("The steward equips the teams and upgrades their pieces. It sells nothing.", "L'intendant équipe les équipes et améliore leurs pièces. Il ne vend rien."))
                .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .kitCard(padding: 10)
    }

    /// The rarities sold, in words: "common", "communes et peu communes".
    static func under(_ below: Rarity, en: Bool) -> String {
        let names = Rarity.allCases.filter { $0 < below }.map { rarity -> String in
            if en { return rarity.name.en.lowercased() }
            return switch rarity {
            case .common: "communes"
            case .uncommon: "peu communes"
            case .rare: "rares"
            case .epic: "épiques"
            case .legendary: "légendaires"
            case .mythic: "mythiques"
            }
        }
        guard let last = names.last else { return "" }
        let head = names.dropLast()
        return head.isEmpty ? last : head.joined(separator: ", ") + (en ? " and " : " et ") + last
    }

    // MARK: Filters

    /// Slots as symbols, rarities as pips, worn or free; the set and the order beside the count.
    private var filters: some View {
        let worn = account.pieces.filter { $0.wornBy != nil }.count
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                chip(isOn: slot == nil, help: tr("Every slot", "Tous les emplacements"), width: GearPage.allWidth, action: { slot = nil }) { Text(tr("All", "Tout")).font(.system(size: 11, weight: .semibold)) }
                ForEach(Slot.allCases, id: \.self) { each in
                    chip(isOn: slot == each, help: each.name.text, action: { slot = each }) { Image(systemName: each.symbol).font(.system(size: 11, weight: .semibold)) }
                }
            }
            HStack(spacing: 4) {
                chip(isOn: rarity == nil, help: tr("Every rarity", "Toutes les raretés"), width: GearPage.allWidth, action: { rarity = nil }) { Text(tr("All", "Tout")).font(.system(size: 11, weight: .semibold)) }
                ForEach(Rarity.allCases, id: \.self) { each in
                    // On the blue of a chosen chip the pips turn white: their count still says the rarity.
                    chip(isOn: rarity == each, help: each.name.text, action: { rarity = each }) { GearPage.pips(each, size: 5, color: rarity == each ? .white : nil) }
                }
            }
            Choice(options: [(Worn.all, tr("All \(account.pieces.count)", "Toutes \(account.pieces.count)")), (.worn, tr("Worn \(worn)", "Portées \(worn)")), (.free, tr("Free \(account.pieces.count - worn)", "Libres \(account.pieces.count - worn)"))], selection: $worn)
        }
    }

    /// A rarity in its pips and its color: read without the color.
    static func pips(_ rarity: Rarity, size: CGFloat, color: Color? = nil) -> some View {
        HStack(spacing: size * 0.3) { ForEach(0..<rarity.pips, id: \.self) { _ in Image(systemName: "diamond.fill").font(.system(size: size)) } }
            .foregroundStyle(color ?? Kit.rarity(rarity)).fixedSize()
    }

    /// The "All" chips of both rows: one width, so that they stand in line.
    static let allWidth: CGFloat = 44

    private func chip<Label: View>(isOn: Bool, help: String, width: CGFloat? = nil, action: @escaping () -> Void, @ViewBuilder label: () -> Label) -> some View {
        Button(action: action) {
            label()
                .foregroundStyle(isOn ? Color.white : Color.secondary)
                .frame(maxWidth: width ?? .infinity).frame(width: width).frame(height: 26)
                .background(Capsule(style: .circular).fill(isOn ? Kit.action : Kit.card))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// How many are shown, the set and the order.
    private func header(_ count: Int) -> some View {
        HStack(spacing: 6) {
            Text(tr("\(count) piece\(count == 1 ? "" : "s")", "\(count) pièce\(count > 1 ? "s" : "")").uppercased()).font(Kit.caps).kerning(0.6).foregroundStyle(.secondary).lineLimit(1)
            Spacer(minLength: 6)
            Menu {
                Button(tr("Every set", "Tous les sets")) { set = nil }
                ForEach(GearSet.allCases, id: \.self) { each in Button("\(each.name.text) (\(each.pieces))") { set = each } }
            } label: { menuLabel(set?.name.text ?? tr("Every set", "Tous les sets"), symbol: "square.grid.2x2", isOn: set != nil) }
                .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
            Menu {
                Button(tr("Rarity", "Rareté")) { order = .rarity }
                Button(tr("Level", "Niveau")) { order = .level }
                Button(tr("Stars", "Étoiles")) { order = .stars }
            } label: { menuLabel(order == .rarity ? tr("Rarity", "Rareté") : order == .level ? tr("Level", "Niveau") : tr("Stars", "Étoiles"), symbol: "arrow.down", isOn: false) }
                .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
        }
        .padding(.top, 2)
    }

    private func menuLabel(_ text: String, symbol: String, isOn: Bool) -> some View {
        HStack(spacing: 4) {
            Text(text).lineLimit(1)
            Image(systemName: symbol).font(.system(size: 9, weight: .bold))
        }
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(isOn ? Color.white : Color.secondary)
        .padding(.horizontal, 10).frame(height: 24)
        .background(Capsule(style: .circular).fill(isOn ? Kit.action : Kit.card))
        .fixedSize()
    }

    private var legend: some View {
        HStack(spacing: 12) {
            HStack(spacing: 4) { Image(systemName: "person.fill").font(.system(size: 9, weight: .bold)); Text(tr("worn", "portée")) }
            HStack(spacing: 4) { Image(systemName: "lock.fill").font(.system(size: 9, weight: .bold)); Text(tr("locked", "verrouillée")) }
            HStack(spacing: 4) { Text("Vi").font(Kit.figure(10)); Text(tr("its set's first letters", "les initiales de son set")) }
            Spacer(minLength: 0)
        }
        .font(Kit.small).foregroundStyle(.secondary).lineLimit(1)
    }
}

/// A piece as a small tile: its slot's symbol washed in its rarity's color with the rarity's pips, its set's first letters and
/// whether it is worn or locked in the top corners, and under it, never over it, a band with its level and its stars.
struct VaultTile: View {
    let piece: Piece
    var width: CGFloat?

    var body: some View {
        let color = Kit.rarity(piece.rarity), shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        VStack(spacing: 0) {
            // The symbol and the rarity's pips sit below the corners' marks.
            VStack(spacing: 4) {
                Image(systemName: piece.slot.symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white.opacity(0.9)).frame(height: 17)
                GearPage.pips(piece.rarity, size: 4.5)
            }
            .padding(.top, 10)
            .frame(maxWidth: .infinity).frame(height: 48)
            .background(LinearGradient(colors: [color.opacity(0.34), color.opacity(0.1)], startPoint: .top, endPoint: .bottom))
            .overlay(alignment: .topLeading) {
                if let set = piece.set { Text(String(set.name.text.prefix(2))).font(Kit.figure(9.5)).foregroundStyle(.white.opacity(0.75)).padding(.leading, 5).padding(.top, 3) }
            }
            .overlay(alignment: .topTrailing) {
                HStack(spacing: 2) {
                    if piece.isLocked { Image(systemName: "lock.fill") }
                    if piece.wornBy != nil { Image(systemName: "person.fill") }
                }
                .font(.system(size: 8, weight: .bold)).foregroundStyle(.white.opacity(0.85)).padding(.trailing, 5).padding(.top, 4)
            }
            HStack(spacing: 2) {
                Text("+\(piece.level)").font(Kit.figure(10.5)).foregroundStyle(.white)
                Spacer(minLength: 1)
                Text("\(piece.stars)★").font(Kit.figure(10.5)).foregroundStyle(Kit.gold)
            }
            .padding(.horizontal, 5)
            .frame(height: 17).background(Color.black.opacity(0.35))
        }
        .frame(maxWidth: width ?? .infinity)
        .frame(width: width)
        .clipShape(shape)
        .overlay(shape.strokeBorder(color.opacity(0.55)))
        .contentShape(shape)
        .help("\(piece.slot.name.text), \(piece.rarity.name.text)\(piece.set.map { ", " + $0.name.text } ?? "")")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(piece.slot.name.text), \(piece.rarity.name.text), +\(piece.level)")
    }
}
