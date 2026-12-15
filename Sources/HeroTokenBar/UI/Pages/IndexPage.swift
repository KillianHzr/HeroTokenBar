import HeroRules
import SwiftUI

/// Every hero of the game, faction by faction: those ever owned in color, the others black shapes. A faction grows stronger
/// as its heroes are met.
struct IndexPage: View {
    let store: AccountStore
    @Environment(Navigator.self) private var navigator

    private var sieve: HeroesSieve { .shared }

    var body: some View {
        let known = Set(store.account.index)
        PageFrame(title: Topic.index.title, topic: .index) {
            summary(known)
            ForEach(Faction.all) { faction in section(faction, known: known) }
        }
    }

    private func summary(_ known: Set<String>) -> some View {
        let boosted = HeroRules.Index.bonuses(Array(known)).count
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                KitTile(label: tr("Heroes met", "Héros rencontrés"), value: "\(known.count) / \(Roster.all.count)", symbol: "person.2.fill")
                KitTile(label: tr("Factions boosted", "Factions renforcées"), value: "\(boosted) / \(Faction.all.count)", symbol: "flag.fill", tone: boosted > 0 ? Kit.better : nil)
            }
            Text(tr("Every hero you have owned stays here for good. Met in numbers, a faction's heroes gain HP, ATK and DEF.",
                    "Chaque héros que tu as possédé reste ici pour toujours. Nombreux, les héros d'une faction gagnent PV, ATQ et DÉF."))
                .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .kitCard()
    }

    // MARK: A faction

    /// Six cards of 56 with 11.2 between fill the card's inside (392) exactly.
    private static let columns = Array(repeating: GridItem(.fixed(56), spacing: 11.2), count: 6)

    private func section(_ faction: Faction, known: Set<String>) -> some View {
        let everyone = Roster.of(faction: faction.id), met = everyone.filter { known.contains($0.id) }
        let shown = everyone.sorted { (known.contains($0.id) ? 1 : 0, $0.rarity, $0.id) > (known.contains($1.id) ? 1 : 0, $1.rarity, $1.id) }
        let isOpen = sieve.isOpen(faction.id, known: known)
        let steps = HeroRules.Index.steps, reached = steps.last { met.count >= $0.count }, next = steps.first { met.count < $0.count }
        return VStack(alignment: .leading, spacing: 12) {
            Button { withAnimation(.easeOut(duration: 0.18)) { sieve.toggle(faction.id, known: known) } } label: {
                HStack(spacing: 10) {
                    KitIcon(symbol: faction.symbol, color: faction.color, size: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(faction.name.text).font(Kit.title(15)).lineLimit(1)
                        Text(next.map { n in tr("\(n.count - met.count) more for +\(Numbers.percent(n.bonus))", "encore \(n.count - met.count) pour +\(Numbers.percent(n.bonus))") } ?? tr("Every step reached", "Tous les paliers atteints"))
                            .font(Kit.small).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    figure(tr("Bonus", "Bonus"), "+" + Numbers.percent(reached?.bonus ?? 0), tone: reached == nil ? nil : Kit.better, width: 54)
                        .help(tr("HP, ATK and DEF of every hero of the faction", "PV, ATQ et DÉF de tous les héros de la faction"))
                    figure(tr("Met", "Rencontrés"), "\(met.count) / \(everyone.count)", tone: nil, width: 80)
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold)).foregroundStyle(.tertiary).rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(tr("\(faction.name.en): \(met.count) of \(everyone.count)", "\(faction.name.fr) : \(met.count) sur \(everyone.count)"))
            if isOpen {
                LazyVGrid(columns: IndexPage.columns, alignment: .leading, spacing: 10) {
                    ForEach(shown) { data in
                        let isKnown = known.contains(data.id)
                        Button { navigator.open(.index(data.id)) } label: { HeroCard(data: data, width: 56, showsName: false, isUnknown: !isKnown) }
                            .buttonStyle(.plain)
                            .help(isKnown ? data.name.text : tr("Unknown hero, \(data.rarity.name.en.lowercased())", "Héros inconnu, \(data.rarity.name.fr.lowercased())"))
                    }
                }
            }
        }
        .kitCard()
    }

    /// A figure and what it counts, in a column of its own width so that the rows stay in line.
    private func figure(_ label: String, _ value: String, tone: Color?, width: CGFloat) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(label.uppercased()).font(Kit.caps).foregroundStyle(.tertiary).lineLimit(1).fixedSize()
            Text(value).font(Kit.figure(15)).foregroundStyle(tone ?? Color.primary).lineLimit(1).fixedSize()
        }
        .frame(width: width, alignment: .trailing)
    }
}
