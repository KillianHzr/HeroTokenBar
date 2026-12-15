import HeroRules
import SwiftUI

/// A hero's masteries as progress: how many in each tree, and what the steward learns next or when the next point comes.
struct HeroMasteriesPart: View {
    let store: AccountStore
    let hero: Hero

    var body: some View {
        let level = HeroWords.masteryLevel(hero), points = Mastery.points(level: level)
        let known = hero.masteries.compactMap { Mastery.byID[$0] }
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                KitSection(text: tr("Masteries", "Maîtrises"), trailing: tr("\(points) points, \(known.count) used", "\(points) points, \(known.count) \(known.count > 1 ? "utilisés" : "utilisé")"))
                InfoButton(.masteries)
            }
            HStack(spacing: 6) {
                ForEach(Mastery.Tree.allCases, id: \.self) { tree in
                    KitTile(label: HeroMasteriesPart.name(tree), value: "\(known.filter { $0.tree == tree }.count) / \(HeroMasteriesPart.most(tree))", symbol: HeroMasteriesPart.symbol(tree))
                }
            }
            next(level: level, points: points, known: known)
        }
        .kitCard()
    }

    /// What comes next: the mastery the steward learns when it has the scrolls, or when the next point comes.
    private func next(level: Int, points: Int, known: [Mastery]) -> some View {
        let wallet = store.account.wallet
        let now = Mastery.all.first { Mastery.canLearn($0, knowing: hero.masteries, level: level) }
        let later = Mastery.all.first { Mastery.canLearn($0, knowing: hero.masteries, level: 10_000) }
        let title: String, detail: String
        if let now {
            let cost = Double(now.cost / 50), have = wallet[.scroll(now.scroll)]
            title = tr("Next: \(now.name.en)", "Prochaine : \(now.name.fr)")
            detail = now.text.text + " · " + (have >= cost ? (HeroGrowthPart.isTended(hero, store) ? tr("the steward learns it soon", "l'intendant l'apprend bientôt") : tr("once built first", "une fois construit en premier"))
                                                          : tr("\(Numbers.short(cost - have)) \(HeroMasteriesPart.scrolls(now.scroll).en) short", "il manque \(Numbers.short(cost - have)) \(HeroMasteriesPart.scrolls(now.scroll).fr)"))
        } else if let later {
            let at = (points + 1) * 5 - (hero.stars - 1) * 10
            title = at <= hero.cap ? tr("Next point at level \(at)", "Prochain point au niveau \(at)") : tr("Next point with a star", "Prochain point avec une étoile")
            detail = tr("Then \(later.name.en): \(HeroWords.afterColon(later.text.en))", "Puis \(later.name.fr) : \(HeroWords.afterColon(later.text.fr))")
        } else {
            title = tr("Every mastery learnt", "Toutes les maîtrises apprises")
            detail = tr("Nothing more to learn", "Plus rien à apprendre")
        }
        return KitRow(title: title, detail: detail) {
            KitIcon(symbol: "scroll.fill", color: now != nil ? Kit.action : Kit.rarity(.common), size: 30)
        } trail: { EmptyView() }
    }

    /// Scrolls of a kind, in the plural.
    static func scrolls(_ scroll: Mastery.Scroll) -> (en: String, fr: String) {
        switch scroll {
        case .plain: ("plain scrolls", "parchemins simples")
        case .advanced: ("advanced scrolls", "parchemins avancés")
        case .divine: ("divine scrolls", "parchemins divins")
        }
    }

    /// The most a tree can hold: one of the two masteries of tier six.
    static func most(_ tree: Mastery.Tree) -> Int {
        let all = Mastery.all.filter { $0.tree == tree }
        return all.filter { $0.tier < 6 }.count + (all.contains { $0.tier == 6 } ? 1 : 0)
    }

    static func symbol(_ tree: Mastery.Tree) -> String {
        switch tree {
        case .offense: "burst.fill"
        case .defense: "shield.fill"
        case .support: "sparkles"
        }
    }

    static func name(_ tree: Mastery.Tree) -> String {
        switch tree {
        case .offense: tr("Offense", "Attaque")
        case .defense: tr("Defense", "Défense")
        case .support: tr("Support", "Soutien")
        }
    }
}
