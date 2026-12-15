import HeroRules
import SwiftUI

/// One piece of gear: its head card, its main stat and sub-stats as rows, its set, the forge's odds and price, who wears it.
/// The steward does the forge's work; lock and sell stay at hand, quietly.
struct PiecePage: View {
    struct Outcome: Equatable {
        var text: String
        var isGood: Bool
    }

    let store: AccountStore
    let id: String
    @Environment(Navigator.self) private var navigator
    @State private var outcome: Outcome?
    @State private var isSelling = false

    private var account: Account { store.account }

    var body: some View {
        if let piece = store.piece(id) {
            PageFrame(title: PiecePage.name(piece),
                      purpose: tr("A piece of gear: what it gives, how far the forge can take it, and who wears it.", "Une pièce d'équipement : ce qu'elle donne, jusqu'où la forge peut l'emmener, et qui la porte."),
                      topic: .gear, trailing: AnyView(ItemAmount(item: .gold, amount: account.wallet[.gold], size: 14))) {
                head(piece)
                stats(piece)
                family(piece)
                forge(piece)
                wearer(piece)
                actions(piece)
            }
        } else {
            PageFrame(title: Topic.gear.title) {
                VStack(alignment: .leading, spacing: 10) {
                    KitRow(title: tr("This piece is gone", "Cette pièce n'est plus là"), detail: tr("It was sold. The vault holds the others.", "Elle a été vendue. Le coffre garde les autres.")) {
                        KitIcon(symbol: "shippingbox", color: .secondary)
                    } trail: {
                        Button(tr("Vault", "Coffre")) { navigator.back() }.buttonStyle(.kitQuiet)
                    }
                }
                .kitCard()
            }
        }
    }

    /// "Epic boots".
    static func name(_ piece: Piece) -> String {
        tr("\(piece.rarity.name.en) \(piece.slot.name.en.lowercased())", "\(piece.slot.name.fr) \(PiecePage.agreed(piece.rarity, piece.slot))")
    }

    /// French adjectives follow the noun's gender and number.
    private static func agreed(_ rarity: Rarity, _ slot: Slot) -> String {
        let word = rarity.name.fr.lowercased(), feminine = [Slot.weapon, .amulet, .banner].contains(slot), plural = [Slot.gloves, .boots].contains(slot)
        guard rarity == .common || rarity == .uncommon else { return word + (plural ? "s" : "") }
        let base = rarity == .common ? (feminine || slot == .boots ? "commune" : "commun") : (feminine || slot == .boots ? "peu commune" : "peu commun")
        return base + (plural ? "s" : "")
    }

    // MARK: What it is

    /// The piece big, its rarity in pips and word, its slot and stars, how far the forge has taken it.
    private func head(_ piece: Piece) -> some View {
        let color = Kit.rarity(piece.rarity)
        return HStack(alignment: .center, spacing: 14) {
            VaultTile(piece: piece, width: 84)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    GearPage.pips(piece.rarity, size: 7)
                    Text(piece.rarity.name.text).font(Kit.strong).foregroundStyle(color).lineLimit(1)
                    InfoButton(.rarity)
                }
                HStack(spacing: 6) {
                    Image(systemName: piece.slot.symbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                    Text(piece.slot.name.text).font(Kit.body).foregroundStyle(.secondary).lineLimit(1)
                    Text("·").foregroundStyle(.tertiary)
                    Text(tr("\(piece.stars) stars", "\(piece.stars) étoiles")).font(Kit.body).foregroundStyle(.secondary).lineLimit(1)
                    if piece.isLocked {
                        Text("·").foregroundStyle(.tertiary)
                        Image(systemName: "lock.fill").font(.system(size: 10)).foregroundStyle(.secondary)
                        Text(tr("locked", "verrouillée")).font(Kit.body).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                HStack(spacing: 8) {
                    KitBar(share: Double(piece.level) / Double(GearRules.maxLevel), color: Kit.action, height: 5)
                    Text("+\(piece.level)/\(GearRules.maxLevel)").font(Kit.figure(13)).fixedSize()
                }
            }
        }
        .kitTinted(color)
    }

    /// The main stat in big, then the sub-stats as rows: what each gives, how many times the forge raised it.
    private func stats(_ piece: Piece) -> some View {
        let next = (piece.level / 4 + 1) * 4, top = GearRules.main(piece.main, stars: piece.stars, level: GearRules.maxLevel)
        return VStack(alignment: .leading, spacing: 8) {
            KitSection(text: tr("What it gives", "Ce qu'elle donne"))
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Bonus(piece.main, piece.mainValue).text).font(Kit.figure(19)).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 6)
                    if piece.level < GearRules.maxLevel {
                        Text(tr("\(Bonus(piece.main, top).text) at +16", "\(Bonus(piece.main, top).text) à +16")).font(Kit.small).foregroundStyle(.secondary).lineLimit(1).fixedSize()
                    } else {
                        Text(tr("main stat, at its best", "stat principale, au plus haut")).font(Kit.small).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .padding(.horizontal, Kit.padding).frame(height: 44)
                ForEach(Array(piece.subs.enumerated()), id: \.offset) { _, sub in
                    Divider().opacity(0.5).padding(.leading, Kit.padding).padding(.trailing, Kit.padding)
                    HStack(spacing: 8) {
                        Text(sub.text).font(Kit.body).lineLimit(1)
                        Spacer(minLength: 6)
                        if sub.rolls > 0 {
                            HStack(spacing: 2) {
                                Image(systemName: "arrowtriangle.up.fill").font(.system(size: 7))
                                Text(tr("raised \(sub.rolls)×", "montée \(sub.rolls) ×")).font(Kit.small)
                            }
                            .foregroundStyle(Kit.better).fixedSize()
                        }
                    }
                    .padding(.horizontal, Kit.padding).frame(height: 36)
                }
                ForEach(piece.subs.count..<4, id: \.self) { k in
                    let at = next + (k - piece.subs.count) * 4
                    if at <= GearRules.maxLevel {
                        Divider().opacity(0.5).padding(.leading, Kit.padding).padding(.trailing, Kit.padding)
                        HStack(spacing: 6) {
                            Image(systemName: "lock.fill").font(.system(size: 10)).foregroundStyle(.tertiary)
                            Text(tr("A new sub-stat at +\(at)", "Une nouvelle sous-stat à +\(at)")).font(Kit.body).foregroundStyle(.secondary).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, Kit.padding).frame(height: 36)
                    }
                }
                if piece.level < GearRules.maxLevel, piece.subs.count >= 4 {
                    Divider().opacity(0.5).padding(.leading, Kit.padding).padding(.trailing, Kit.padding)
                    HStack(spacing: 6) {
                        Image(systemName: "arrowtriangle.up").font(.system(size: 8)).foregroundStyle(.secondary)
                        Text(tr("At +\(next), one of them is raised", "À +\(next), l'une d'elles monte")).font(Kit.small).foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, Kit.padding).frame(height: 32)
                }
            }
            .kitCard(padding: 0)
        }
    }

    /// Its set and what it does, or the faction that may wear a trinket.
    @ViewBuilder private func family(_ piece: Piece) -> some View {
        if let set = piece.set {
            let wearer = piece.wornBy.flatMap { store.hero($0) }, same = wearer.map { hero in account.gear(of: hero).filter { $0.set == set }.count } ?? 0, on = same >= set.pieces
            VStack(alignment: .leading, spacing: 8) {
                KitSection(text: tr("Set", "Set"))
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(set.name.text).font(Kit.title(15)).lineLimit(1)
                        InfoButton(.sets)
                        Spacer(minLength: 4)
                        if wearer != nil {
                            HStack(spacing: 4) {
                                Image(systemName: on ? "checkmark.circle.fill" : "circle.dashed").font(.system(size: 11, weight: .semibold))
                                Text(on ? tr("on, \(same)/\(set.pieces) worn", "actif, \(same)/\(set.pieces) portées") : tr("off, \(same)/\(set.pieces) worn", "inactif, \(same)/\(set.pieces) portées"))
                                    .font(Kit.small)
                            }
                            .foregroundStyle(on ? Kit.better : Kit.worse).fixedSize()
                        } else {
                            Text(tr("\(set.pieces) pieces", "\(set.pieces) pièces")).font(Kit.small).foregroundStyle(.secondary).fixedSize()
                        }
                    }
                    Text(set.effect.text.prefix(1).uppercased() + set.effect.text.dropFirst()).font(Kit.body).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .kitCard()
            }
        } else if let faction = piece.faction {
            HStack(spacing: 8) {
                FactionBadge(faction: faction, size: 13, showsName: true)
                InfoButton(.faction)
                Spacer(minLength: 4)
                Text(tr("its heroes only", "ses héros seulement")).font(Kit.small).foregroundStyle(.secondary)
            }
            .kitCard()
        }
    }

    // MARK: The forge

    private func forge(_ piece: Piece) -> some View {
        let isTop = piece.level >= GearRules.maxLevel, chance = GearRules.upgradeChance(from: piece.level, rarity: piece.rarity)
        let cost = GearRules.upgradeCost(from: piece.level, stars: piece.stars, rarity: piece.rarity), canPay = account.wallet.has(.gold, cost)
        return VStack(alignment: .leading, spacing: 8) {
            InfoSection(text: tr("The forge", "La forge"), topic: .upgrade)
            VStack(alignment: .leading, spacing: 10) {
                if isTop {
                    KitRow(title: tr("+16: nothing more to forge", "+16 : plus rien à forger"), detail: nil) {
                        KitIcon(symbol: "checkmark.seal.fill", color: Kit.better, size: 30)
                    } trail: { EmptyView() }
                } else {
                    HStack(spacing: 6) {
                        KitTile(label: tr("Next", "Prochain"), value: "+\(piece.level + 1)", symbol: "arrow.up")
                        KitTile(label: tr("Chance", "Réussite"), value: Numbers.percent(chance * 100), symbol: "percent")
                        price(cost)
                    }
                    HStack(spacing: 10) {
                        Text(tr("The steward upgrades the teams' pieces up to +12 when the gold is over 150K.", "L'intendant améliore les pièces des équipes jusqu'à +12 quand l'or dépasse 150K."))
                            .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        Button(tr("Upgrade", "Améliorer")) { once(piece) }.buttonStyle(.kitQuiet).disabled(!canPay)
                            .help(canPay ? tr("One try, for \(Numbers.short(cost)) gold", "Un essai, pour \(Numbers.short(cost)) d'or") : tr("Not enough gold", "Pas assez d'or"))
                    }
                }
                if let outcome {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: outcome.isGood ? "checkmark.circle.fill" : "xmark.circle.fill").font(.system(size: 11)).foregroundStyle(outcome.isGood ? Kit.better : Kit.worse)
                        Text(outcome.text).font(Kit.small).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .kitCard()
        }
    }

    /// The price of a try, as a tile with the gold coin itself.
    private func price(_ cost: Double) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                ItemIcon(item: .gold, size: 11)
                Text(tr("Price", "Prix").uppercased()).font(Kit.caps).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }
            Text(Numbers.short(cost)).font(Kit.figure(18)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 7).padding(.horizontal, 4)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Kit.card))
    }

    private func once(_ piece: Piece) {
        let cost = GearRules.upgradeCost(from: piece.level, stars: piece.stars, rarity: piece.rarity)
        switch store.upgrade(id) {
        case true?: outcome = Outcome(text: tr("Success: now +\(piece.level + 1).", "Réussi : maintenant +\(piece.level + 1)."), isGood: true)
        case false?: outcome = Outcome(text: tr("Failed: still +\(piece.level), \(Numbers.short(cost)) gold spent.", "Raté : toujours +\(piece.level), \(Numbers.short(cost)) d'or dépensés."), isGood: false)
        case nil: outcome = Outcome(text: tr("Not enough gold for a try.", "Pas assez d'or pour un essai."), isGood: false)
        }
    }

    // MARK: Who wears it

    private func wearer(_ piece: Piece) -> some View {
        let wearer = piece.wornBy.flatMap { store.hero($0) }
        return VStack(alignment: .leading, spacing: 8) {
            KitSection(text: tr("Worn by", "Portée par"))
            if let wearer {
                Button { navigator.open(.hero(wearer.id)) } label: {
                    KitRow(title: wearer.data.name.text, detail: tr("level \(wearer.level) · \(wearer.stars) stars · placed by the steward", "niveau \(wearer.level) · \(wearer.stars) étoiles · placée par l'intendant")) {
                        HeroCard(hero: wearer, width: 40, showsName: false)
                    } trail: {
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary)
                    }
                    .kitCard(padding: 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                KitRow(title: tr("Nobody", "Personne"), detail: tr("The steward puts it on a hero who needs it", "L'intendant la met sur un héros qui en a besoin")) {
                    KitIcon(symbol: "person.crop.circle.dashed", color: .secondary, size: 34)
                } trail: { EmptyView() }
                .kitCard(padding: 10)
            }
        }
    }

    /// Lock and sell, quietly.
    private func actions(_ piece: Piece) -> some View {
        let price = GearRules.price(piece)
        return HStack(spacing: 8) {
            Button { store.lockPiece(id, !piece.isLocked) } label: {
                Label(piece.isLocked ? tr("Unlock", "Déverrouiller") : tr("Lock", "Verrouiller"), systemImage: piece.isLocked ? "lock.open.fill" : "lock.fill")
            }
            .buttonStyle(.kitQuiet)
            .help(tr("A locked piece is never sold, by you or by the steward.", "Une pièce verrouillée n'est jamais vendue, ni par toi ni par l'intendant."))
            Spacer(minLength: 4)
            if isSelling {
                Button(tr("Cancel", "Annuler")) { isSelling = false }.buttonStyle(.kitQuiet)
            }
            Button {
                if isSelling { store.sell(id); isSelling = false; navigator.back() } else { isSelling = true }
            } label: {
                HStack(spacing: 4) { Text(isSelling ? tr("Sure? Sell", "Sûr ? Vendre") : tr("Sell", "Vendre")); ItemIcon(item: .gold, size: 12); Text("+\(Numbers.short(price))") }
            }
            .buttonStyle(.kitQuiet).disabled(piece.isLocked)
            .help(piece.isLocked ? tr("Unlock it to sell it.", "Déverrouille-la pour la vendre.") : tr("Sold, it does not come back.", "Vendue, elle ne revient pas."))
        }
        .padding(.top, 2)
    }
}
