import HeroRules
import SwiftUI

/// Someone of the roster. Met before: the player's copies, its own stats, its skills, where it comes from.
/// Never met: a black shape without a name, its rarity and faction, and where it may come from.
struct IndexHeroPage: View {
    let store: AccountStore
    let kind: String
    @Environment(Navigator.self) private var navigator
    @Environment(\.frozen) private var frozen
    @State private var strikes = 0

    var body: some View {
        if let data = Roster.byID[kind] {
            let isKnown = store.account.index.contains(kind)
            PageFrame(title: Topic.index.title, topic: .index) {
                HeroIdentity(data: data, isUnknown: !isKnown, frozen: frozen, strikes: strikes) { strikes += 1 }
                    .kitTinted(Kit.rarity(data.rarity))
                if isKnown {
                    yours(data)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            KitSection(text: tr("Its own stats", "Ses stats propres"), trailing: tr("level 60, 6 stars, no gear", "niveau 60, 6 étoiles, sans équipement"))
                            InfoButton(.stars)
                        }
                        HeroStatTable(stats: data.base)
                    }
                    .kitCard()
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            KitSection(text: tr("Skills", "Compétences"))
                            InfoButton(.skills)
                        }
                        ForEach(Array(data.skills.enumerated()), id: \.offset) { k, skill in
                            if k > 0 { Divider().opacity(0.5) }
                            HeroSkillRow(skill: skill)
                        }
                        Divider().opacity(0.5)
                        HeroLeaderRow(lead: data.lead)
                    }
                    .kitCard()
                }
                origins(data)
            }
        } else {
            PageFrame(title: Topic.index.title) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(tr("Nobody by that name", "Personne de ce nom")).font(Kit.title(15))
                    Button(tr("Back", "Retour")) { navigator.back() }.buttonStyle(.kit)
                }
                .kitCard()
            }
        }
    }

    // MARK: Yours

    private func yours(_ data: HeroData) -> some View {
        let copies = store.account.heroes.filter { $0.kind == data.id }.sorted { ($0.stars, $0.level, $0.id) > ($1.stars, $1.level, $1.id) }
        return VStack(alignment: .leading, spacing: 10) {
            KitSection(text: tr("Yours", "Les tiens"), trailing: "\(copies.count)")
            if copies.isEmpty {
                Text(tr("None now: the faction keeps its bonus.", "Plus aucun : la faction garde son bonus.")).font(Kit.small).foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: HeroesPage.columns, alignment: .leading, spacing: 10) {
                    ForEach(copies.prefix(8)) { hero in
                        Button { navigator.open(.hero(hero.id)) } label: { HeroCard(hero: hero, width: HeroesPage.card) }.buttonStyle(.plain)
                    }
                }
            }
        }
        .kitCard()
    }

    // MARK: Where it comes from

    private struct Way: Identifiable {
        let id: String
        let symbol: String
        var item: Item?
        var color = Kit.action
        let title: String
        let line: String
        var progress: Double?
        var button: (String, () -> Void)?
    }

    private func origins(_ data: HeroData) -> some View {
        let ways = ways(data)
        return VStack(alignment: .leading, spacing: 12) {
            KitSection(text: tr("Where it comes from", "D'où il vient"))
            ForEach(Array(ways.enumerated()), id: \.element.id) { k, way in
                if k > 0 { Divider().opacity(0.5) }
                KitRow(title: way.title, detail: way.line) {
                    Group {
                        if let item = way.item { ItemIcon(item: item, size: 18) } else { Image(systemName: way.symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(way.color) }
                    }
                    .frame(width: 32, height: 32)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(way.color.opacity(0.15)))
                } trail: {
                    if let button = way.button { Button(button.0, action: button.1).buttonStyle(.kitQuiet) }
                }
                if let progress = way.progress { KitBar(share: progress, color: Kit.rarity(.mythic)).padding(.leading, 42) }
            }
        }
        .kitCard()
    }

    private func ways(_ data: HeroData) -> [Way] {
        var out: [Way] = []
        for kind in ShardKind.allCases {
            guard let odds = Summoning.odds(kind).first(where: { $0.0 == data.rarity })?.1 else { continue }
            let pool = Summoning.pool(kind, data.rarity)
            guard pool.contains(where: { $0.id == data.id }) else { continue }
            out.append(Way(id: "shard.\(kind.rawValue)", symbol: "sparkles", item: .shard(kind), title: kind.name.text,
                           line: tr("\(Numbers.percent(odds, digits: 1)) \(data.rarity.name.en.lowercased()), then 1 in \(pool.count)", "\(Numbers.percent(odds, digits: 1)) \(data.rarity.name.fr.lowercased()), puis 1 sur \(pool.count)"),
                           button: (tr("Summon", "Invoquer"), { navigator.go(.summon) })))
        }
        if !data.isBoss, data.rarity == .epic || data.rarity == .legendary, let faction = Faction.byID[data.faction] {
            out.append(Way(id: "trial", symbol: faction.symbol, color: faction.color, title: tr("The \(faction.name.en) trial", "L'épreuve \(faction.name.fr)"),
                           line: data.rarity == .epic ? tr("Stage 7, the first win", "Étape 7, la première victoire") : tr("Stage 21, the first win", "Étape 21, la première victoire"),
                           button: (tr("See", "Voir"), { navigator.go(.places, .trial(faction.id)) })))
        }
        let fusion = Fusion.of(month: store.account.towerMonth)
        if fusion.result == data.id {
            out.append(Way(id: "fusion", symbol: "atom", title: tr("This month's fusion", "La fusion du mois"), line: tr("Four epic heroes make it", "Quatre héros épiques le forment"),
                           button: (tr("See", "Voir"), { navigator.go(.summon, .fusion) })))
        } else if fusion.parts.contains(data.id) {
            out.append(Way(id: "event", symbol: "calendar.badge.clock", title: tr("This month's tournaments", "Les tournois du mois"), line: tr("A weekly prize, part of the fusion", "Un prix de la semaine, part de la fusion"),
                           button: (tr("See", "Voir"), { navigator.go(.home, .event) })))
        }
        if data.isBoss {
            // A boss joins when enough of its fragments are gathered, won by beating it where it reigns.
            let have = Int(store.account.wallet[.fragment(data.id)]), need = Play.fragmentsNeeded
            let place: String = if let d = Dungeon.allCases.first(where: { $0.boss == data.id }) { tr("Beat it in \(d.name.en)", "Bats-le dans \(d.name.fr)") }
                else if data.id == Colossus.unit { tr("The Colossus, from the fourth chest", "Le Colosse, dès le quatrième coffre") }
                else { tr("A floor of the Spire, some months", "Un étage de la Flèche, certains mois") }
            let store = store
            out.append(Way(id: "fragments", symbol: "puzzlepiece.fill", color: Kit.rarity(.mythic), title: tr("Fragments \(have) / \(need)", "Fragments \(have) / \(need)"), line: place,
                           progress: Double(have) / Double(max(1, need)), button: have >= need ? (tr("Assemble", "Assembler"), { _ = store.assemble(data.id) }) : nil))
        }
        if out.isEmpty {
            out.append(Way(id: "none", symbol: "gift.fill", color: Kit.gold, title: tr("Never summoned", "Jamais invoqué"), line: tr("Only special rewards", "Seulement des récompenses spéciales")))
        }
        return out
    }
}
