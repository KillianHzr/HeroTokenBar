import HeroRules
import SwiftUI

/// The hall: medals from the arena raise, for good, one stat of every hero of an affinity. The steward builds it; the page says
/// where each stat stands and what its next level costs.
struct HallPage: View {
    let store: AccountStore
    @Environment(Navigator.self) private var navigator
    @State private var affinity = Affinity.tide

    private var account: Account { store.account }

    var body: some View {
        let heroes = account.heroes.filter { $0.data.affinity == affinity }.count
        let built = Hall.stats.reduce(0) { $0 + level(affinity, $1) }, most = Hall.stats.count * Hall.maxLevel
        PageFrame(title: Topic.hall.title,
                  purpose: tr("Each level raises a stat of every hero of an affinity, in every battle, for good. Paid in medals from the Arena, and gold.", "Chaque niveau monte une stat de tous les héros d'une affinité, dans chaque combat, pour toujours. Payé en médailles de l'Arène, et en or."),
                  topic: .hall, trailing: AnyView(ItemAmount(item: .medals, amount: account.wallet[.medals], size: 14))) {
            Choice(options: Affinity.allCases.map { ($0, $0.name.text) }, selection: $affinity)
            HStack(spacing: 6) {
                KitTile(label: tr("Built", "Bâtis"), value: "\(built)/\(most)", symbol: affinity.symbol)
                KitTile(label: tr("Heroes raised", "Héros montés"), value: "\(heroes)", symbol: "person.3.fill")
            }
            HStack(spacing: 10) {
                KitIcon(symbol: "gearshape.2.fill", color: .secondary, size: 30)
                Text(tr("The steward builds a level when the medals suffice and the gold is over \(Numbers.short(HallPage.reserve)).",
                        "L'intendant bâtit un niveau quand les médailles suffisent et que l'or dépasse \(Numbers.short(HallPage.reserve))."))
                    .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .kitCard(padding: 10)
            KitSection(text: tr("\(affinity.name.en) heroes", "Héros \(HallPage.of(affinity))"), trailing: tr("bonus now", "bonus actuel"))
            VStack(spacing: 0) {
                ForEach(Array(Hall.stats.enumerated()), id: \.element) { k, stat in
                    if k > 0 { Divider().opacity(0.5).padding(.leading, 54).padding(.trailing, Kit.padding) }
                    row(stat)
                }
            }
            .kitCard(padding: 0)
            medals
        }
    }

    /// The gold the steward keeps for gear before it builds (`Play.hallReserve`).
    static let reserve = 150_000.0

    /// "de la marée", "de la braise", "du bosquet", "du néant".
    static func of(_ affinity: Affinity) -> String {
        switch affinity {
        case .tide: "de la marée"
        case .ember: "de la braise"
        case .grove: "du bosquet"
        case .void: "du néant"
        }
    }

    private func level(_ affinity: Affinity, _ stat: Stat) -> Int { account.hall["\(affinity.rawValue).\(stat.rawValue)"] ?? 0 }

    /// "+4%" for the stats in percent of the hero's own, "+10" for the others.
    static func bonus(_ stat: Stat, _ level: Int) -> String {
        let value = Double(level) * Hall.step(stat)
        switch stat {
        case .resistance, .accuracy: return "+" + Numbers.plain(value)
        default: return "+" + Numbers.percent(value, digits: 1)
        }
    }

    /// A stat's symbol, beside its name.
    static func symbol(_ stat: Stat) -> String {
        switch stat {
        case .health: "heart.fill"
        case .attack: "bolt.fill"
        case .defense: "shield.fill"
        case .critDamage: "burst.fill"
        case .resistance: "hand.raised.fill"
        case .accuracy: "scope"
        case .speed: "hare.fill"
        case .critRate: "target"
        }
    }

    /// A stat: its level as a bar, what the next level gives and costs, its bonus now.
    private func row(_ stat: Stat) -> some View {
        let level = level(affinity, stat), isTop = level >= Hall.maxLevel, cost = Hall.cost(level: level)
        let medals = account.wallet.has(.medals, cost.medals), gold = account.wallet.has(.gold, cost.gold)
        return HStack(alignment: .center, spacing: 10) {
            KitIcon(symbol: HallPage.symbol(stat), color: affinity.color, size: 32)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(stat.name.text).font(Kit.strong).lineLimit(1)
                    Text(tr("level \(level)/\(Hall.maxLevel)", "niveau \(level)/\(Hall.maxLevel)")).font(Kit.small).foregroundStyle(.secondary).lineLimit(1)
                }
                KitBar(share: Double(level) / Double(Hall.maxLevel), color: affinity.color, height: 4)
                if isTop {
                    Text(tr("Complete", "Complet")).font(Kit.small).foregroundStyle(.secondary)
                } else {
                    HStack(spacing: 8) {
                        Text(tr("next \(HallPage.bonus(stat, level + 1))", "puis \(HallPage.bonus(stat, level + 1))")).font(Kit.small).foregroundStyle(.secondary).lineLimit(1).fixedSize()
                        price(.medals, cost.medals, isShort: !medals)
                        price(.gold, cost.gold, isShort: !gold)
                        Spacer(minLength: 0)
                    }
                }
            }
            Text(HallPage.bonus(stat, level)).font(Kit.figure(17)).foregroundStyle(level > 0 ? Kit.better : Color.secondary).lineLimit(1).fixedSize()
                .frame(minWidth: 58, alignment: .trailing)
        }
        .padding(.horizontal, Kit.padding).padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }

    /// A price; when it cannot be paid yet, in orange with the word "short" beside.
    private func price(_ item: Item, _ amount: Double, isShort: Bool) -> some View {
        HStack(spacing: 3) {
            ItemIcon(item: item, size: 12)
            Text(Numbers.short(amount)).font(Kit.figure(11.5)).foregroundStyle(isShort ? Kit.worse : Color.secondary)
            if isShort { Image(systemName: "exclamationmark.circle.fill").font(.system(size: 9)).foregroundStyle(Kit.worse) }
        }
        .fixedSize()
        .help(isShort ? tr("Not enough \(item.name.en.lowercased()) yet", "Pas encore assez : \(item.name.fr.lowercased())") : item.name.text)
    }

    /// Where medals come from.
    private var medals: some View {
        Button { navigator.go(.places, .arena) } label: {
            KitRow(title: Item.medals.name.text, detail: tr("Won in the Arena, by the steward's fights", "Gagnées à l'Arène, par les combats de l'intendant")) {
                ItemSquare(item: .medals, size: 34)
            } trail: {
                Text(Numbers.short(account.wallet[.medals])).font(Kit.figure(15)).fixedSize()
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary)
            }
            .kitCard(padding: 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
