import HeroRules
import SwiftUI

/// Today's offers, for gold or crystals, as rows: what, how many, for what price; what is bought is said so. The steward shops
/// here by its rule; the player may buy too.
struct MarketPage: View {
    let store: AccountStore

    private var account: Account { store.account }

    var body: some View {
        let offers = account.market.offers, left = offers.filter { !$0.bought }.count
        PageFrame(title: Topic.market.title,
                  purpose: tr("Six offers a day: spirits, shards, books, potions, scrolls, tickets. Each can be bought once.", "Six offres par jour : esprits, éclats, grimoires, potions, parchemins, tickets. Chacune s'achète une fois."),
                  topic: .market, trailing: AnyView(purse)) {
            HStack(spacing: 6) {
                KitTile(label: tr("Left", "Restantes"), value: "\(left)/\(offers.count)", symbol: "cart.fill")
                KitTile(label: tr("Bought", "Achetées"), value: "\(offers.count - left)", symbol: "checkmark")
                KitTile(label: tr("Renewed in", "Renouvelé dans"), value: Numbers.duration(MarketPage.renewal(store.now)), symbol: "clock.arrow.circlepath")
            }
            HStack(spacing: 10) {
                KitIcon(symbol: "gearshape.2.fill", color: .secondary, size: 30)
                Text(MarketPage.rule).font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .kitCard(padding: 10)
            KitSection(text: tr("Today's offers", "Offres du jour"), trailing: tr("each once", "une fois chacune"))
            if offers.isEmpty {
                HStack(spacing: 10) {
                    KitIcon(symbol: "cart", color: .secondary)
                    Text(tr("The stalls open with the day: the offers come with your next tokens.", "Les étals ouvrent avec le jour : les offres arrivent avec tes prochains tokens."))
                        .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .kitCard()
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(offers.enumerated()), id: \.element.id) { k, offer in
                        if k > 0 { Divider().opacity(0.5).padding(.leading, 58).padding(.trailing, Kit.padding) }
                        row(offer)
                    }
                }
                .kitCard(padding: 0)
            }
        }
    }

    /// What the steward does here, in a line (`Play.shop`).
    static var rule: String {
        tr("The steward buys what helps growth while gold stays above 150K and crystals above 500. You may buy too.",
           "L'intendant achète ce qui aide la croissance tant que l'or reste au-dessus de 150K et les cristaux de 500. Tu peux acheter aussi.")
    }

    /// The gold and crystals there are, beside the title.
    private var purse: some View {
        HStack(spacing: 10) {
            ItemAmount(item: .gold, amount: account.wallet[.gold], size: 14)
            ItemAmount(item: .crystals, amount: account.wallet[.crystals], size: 14)
        }
    }

    /// Until the next day, when the offers change.
    static func renewal(_ now: Date) -> TimeInterval {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        return tomorrow.timeIntervalSince(now)
    }

    /// An offer: the item and how many, what it is for, and its price on a quiet button; once bought, a word.
    private func row(_ offer: MarketState.Offer) -> some View {
        let item = Item(id: offer.item), currency = Item(id: offer.currency) ?? .gold, canPay = account.wallet.has(currency, offer.price)
        return KitRow(title: item.map { "\(Numbers.short(offer.amount)) × \($0.name.text)" } ?? offer.item, detail: item.map { MarketPage.use($0) }) {
            if let item { ItemSquare(item: item, size: 36) }
        } trail: {
            if offer.bought {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 12, weight: .semibold)).foregroundStyle(Kit.better)
                    Text(tr("Bought", "Acheté")).font(Kit.small).foregroundStyle(.secondary)
                }
                .fixedSize()
            } else {
                Button { store.buy(offer.id) } label: {
                    HStack(spacing: 4) { ItemIcon(item: currency, size: 13); Text(Numbers.short(offer.price)).monospacedDigit() }
                }
                .buttonStyle(.kitQuiet)
                .disabled(!canPay)
                .help(canPay ? tr("Buy it now", "L'acheter maintenant") : tr("Not enough \(currency.name.en.lowercased())", "Pas assez : \(currency.name.fr.lowercased())"))
            }
        }
        .padding(.horizontal, Kit.padding).padding(.vertical, 9)
        .opacity(offer.bought ? 0.6 : 1)
    }

    /// What it is for, in a few words.
    static func use(_ item: Item) -> String {
        switch item {
        case .fragment: tr("brings a boss to your side", "fait venir un boss de ton côté")
        case .spirit: tr("gives a star to a hero", "donne une étoile à un héros")
        case .shard: tr("summons a hero", "invoque un héros")
        case .book: tr("raises a skill", "monte une compétence")
        case .potion: tr("for ascension", "pour l'ascension")
        case .scroll: tr("for masteries", "pour les maîtrises")
        case .key(let kind): kind == .arena ? tr("one more arena fight", "un combat d'Arène de plus") : tr("one more try", "un essai de plus")
        case .gold, .crystals, .medals: ""
        }
    }
}
