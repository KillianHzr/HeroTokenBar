import HeroRules
import SwiftUI

/// One kind of shard, exactly: the odds of each rarity as rows, how many heroes may answer and how many are already the
/// player's, the guarantee, and where to find more.
struct OddsPage: View {
    let store: AccountStore
    let kind: ShardKind

    var body: some View {
        let account = store.account, isDoubled = account.event.theme == .summons, held = account.wallet[.shard(kind)]
        PageFrame(title: kind.name.text,
                  purpose: tr("What this shard may bring, to the tenth of a percent, and how the guarantee helps after a dry spell.", "Ce que cet éclat peut amener, au dixième de pour cent près, et comment la garantie aide après une période sans."),
                  topic: .shards, trailing: AnyView(ItemAmount(item: .shard(kind), amount: held, size: 14))) {
            KitSection(text: tr("Odds", "Chances"), trailing: isDoubled ? tr("legendary ×2 this week", "légendaire ×2 cette semaine") : tr("by rarity", "par rareté"))
            odds(account, isDoubled: isDoubled)
            InfoSection(text: Topic.pity.title, topic: .pity).padding(.top, 4)
            guarantee(account)
            KitSection(text: tr("Where to find some", "Où en trouver")).padding(.top, 4)
            ShardSources(kind: kind, isOut: held < 1).kitCard()
        }
    }

    /// A row per rarity: its pips and name, the heroes who may answer and those already yours, the odds.
    private func odds(_ account: Account, isDoubled: Bool) -> some View {
        let owned = Set(account.heroes.map(\.kind)), table = ShardOdds.table(kind, isDoubled: isDoubled)
        return VStack(spacing: 0) {
            ForEach(Array(table.enumerated()), id: \.offset) { k, row in
                let (rarity, chance) = row, pool = Summoning.pool(kind, rarity), mine = pool.filter { owned.contains($0.id) }.count
                if k > 0 { Divider().opacity(0.5).padding(.leading, 74).padding(.trailing, Kit.padding) }
                HStack(spacing: 10) {
                    GearPage.pips(rarity, size: 6.5).frame(width: 52, alignment: .leading)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(rarity.name.text).font(Kit.strong).lineLimit(1)
                        Text(tr("\(pool.count) heroes may answer · \(mine) yours", "\(pool.count) héros possibles · \(mine) à toi")).font(Kit.small).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    HStack(spacing: 3) {
                        if rarity == .legendary && isDoubled { Text("×2").font(Kit.figure(11)).foregroundStyle(Kit.better) }
                        Text(Numbers.percent(chance, digits: 1)).font(Kit.figure(17))
                    }
                    .fixedSize()
                }
                .padding(.horizontal, Kit.padding).padding(.vertical, 9)
                .accessibilityElement(children: .combine)
            }
        }
        .kitCard(padding: 0)
    }

    /// The guarantee's bars, with what each adds and, once on, the odds it gives now.
    private func guarantee(_ account: Account) -> some View {
        let rules = Summoning.pity(kind)
        return VStack(alignment: .leading, spacing: 12) {
            if rules.isEmpty {
                Text(tr("None: every quartz shard is a fresh draw.", "Aucune : chaque éclat de quartz est un tirage neuf.")).font(Kit.small).foregroundStyle(.secondary)
            }
            ForEach(Array(rules.enumerated()), id: \.offset) { k, rule in
                let dry = account.counters[Summoning.counter(kind, rule.rarity)] ?? 0
                let base = Summoning.odds(kind).first { $0.0 == rule.rarity }?.1 ?? 0, now = base + Double(max(0, dry - rule.after + 1)) * rule.step
                if k > 0 { Divider().opacity(0.5) }
                VStack(alignment: .leading, spacing: 6) {
                    PityLine(rule: rule, dry: dry)
                    HStack(spacing: 6) {
                        Text(tr("+\(Numbers.percent(rule.step)) a shard after \(rule.after) shards with no \(rule.rarity.name.en.lowercased())", "+\(Numbers.percent(rule.step)) par éclat après \(rule.after) éclats sans \(rule.rarity.name.fr.lowercased())")).font(Kit.small).foregroundStyle(.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        if dry >= rule.after {
                            Text("\(Numbers.percent(base, digits: 1)) → \(Numbers.percent(now, digits: 1))").font(Kit.figure(12)).foregroundStyle(Kit.better).fixedSize()
                        }
                    }
                }
            }
            if kind == .void || kind == .ancient {
                HStack(spacing: 5) {
                    Image(systemName: "link").font(.system(size: 10, weight: .bold)).foregroundStyle(.secondary)
                    Text(tr("Ancient and void shards share one count", "Éclats anciens et du néant : un seul compte")).font(Kit.small).foregroundStyle(.secondary)
                }
            }
        }
        .kitCard()
    }
}

/// A block's title in small caps with its "i" right after it, and what it counts on the right.
struct InfoSection: View {
    let text: String
    let topic: Topic
    var trailing: String?

    var body: some View {
        HStack(alignment: .center, spacing: 2) {
            Text(text.uppercased()).font(Kit.caps).kerning(0.6).foregroundStyle(.secondary).lineLimit(1)
            InfoButton(topic)
            Spacer(minLength: 8)
            if let trailing { Text(trailing).font(Kit.small).foregroundStyle(.tertiary).lineLimit(1) }
        }
    }
}

