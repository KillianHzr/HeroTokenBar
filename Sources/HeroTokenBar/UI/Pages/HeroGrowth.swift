import HeroRules
import SwiftUI

/// How far the hero has grown and what comes next: its level, its next star, its ascension. The steward does each step;
/// the page says when, and what is missing.
struct HeroGrowthPart: View {
    let store: AccountStore
    let hero: Hero

    var body: some View {
        let account = store.account, tended = HeroGrowthPart.isTended(hero, store)
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                KitSection(text: tr("Growth", "Progression"), trailing: tended ? tr("the steward sees to it", "l'intendant s'en charge") : tr("waits its turn", "attend son tour"))
                InfoButton(.stars)
            }
            step(Milestone.level(hero), levelLine(account))
            if hero.stars < Growth.maxStars {
                step(Milestone.star(hero, in: account),
                     tr("At level \(hero.cap): \(hero.stars) heroes or spirits of \(hero.stars) stars", "Au niveau \(hero.cap) : \(hero.stars) héros ou esprits à \(hero.stars) étoiles"))
            } else {
                step(Milestone(label: tr("Stars", "Étoiles"), value: "6 / 6", share: 1), tr("Top rank", "Rang maximum"))
            }
            ascension(account)
            if !tended {
                Text(tr("The steward grows the heroes built first and the campaign team: build it first to grow it now.",
                        "L'intendant fait progresser les héros construits en premier et l'équipe de campagne : construis-le en premier pour qu'il progresse."))
                    .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .kitCard()
    }

    /// Whether the steward spends on this hero: the heroes built first, then the campaign team.
    @MainActor
    static func isTended(_ hero: Hero, _ store: AccountStore) -> Bool {
        store.play().focusHeroes.contains { $0.id == hero.id } || (store.account.teams["campaign"] ?? []).contains(hero.id)
    }

    private func step(_ milestone: Milestone, _ line: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            MilestoneBar(step: milestone)
            Text(line).font(Kit.small).foregroundStyle(.tertiary).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Where its experience comes from.
    private func levelLine(_ account: Account) -> String {
        if hero.isMaxed { return hero.stars < Growth.maxStars ? tr("At its cap: a star raises it", "Au maximum : une étoile le relève") : tr("At the top", "Au sommet") }
        if (account.teams["training"] ?? []).contains(hero.id) { return tr("In training: all the campaign's experience", "À l'entraînement : toute l'expérience de la campagne") }
        if (account.teams["campaign"] ?? []).contains(hero.id) { return tr("Learns in every campaign battle", "Apprend à chaque combat de campagne") }
        return tr("On the bench: a fifth of the campaign's experience", "Au repos : un cinquième de l'expérience de la campagne")
    }

    /// The ascension: its steps, and the potions the next one asks.
    @ViewBuilder private func ascension(_ account: Account) -> some View {
        let step = hero.ascension
        VStack(alignment: .leading, spacing: 4) {
            MilestoneBar(step: Milestone.ascension(hero))
            if step >= 6 {
                Text(tr("Fully ascended", "Ascension complète")).font(Kit.small).foregroundStyle(.tertiary)
            } else if hero.stars <= step {
                Text(tr("A star first: one step per star", "Une étoile d'abord : un palier par étoile")).font(Kit.small).foregroundStyle(.tertiary)
            } else {
                Text(costLine(account)).font(Kit.small.monospacedDigit()).foregroundStyle(.tertiary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// "Next step: lesser potions 13/15, greater 0/3; keeps give them".
    private func costLine(_ account: Account) -> String {
        let affinity = hero.data.affinity, costs = Play.ascensionCost(step: hero.ascension, rarity: hero.data.rarity)
        let words = costs.enumerated().map { k, cost -> String in
            let have = Numbers.short(account.wallet[.potion(affinity, size: cost.size)]), size = max(0, min(2, cost.size - 1))
            let en = ["lesser", "greater", "superior"][size], fr = ["mineures", "majeures", "suprêmes"][size]
            return k == 0 ? tr("\(en) potions \(have) / \(cost.count)", "potions \(fr) \(have) / \(cost.count)") : tr("\(en) \(have) / \(cost.count)", "\(fr) \(have) / \(cost.count)")
        }
        let short = !costs.allSatisfy { account.wallet.has(.potion(affinity, size: $0.size), Double($0.count)) }
        return tr("Next step: ", "Prochain palier : ") + words.joined(separator: ", ") + (short ? tr("; keeps give them", " ; les sanctuaires en donnent") : "")
    }
}
