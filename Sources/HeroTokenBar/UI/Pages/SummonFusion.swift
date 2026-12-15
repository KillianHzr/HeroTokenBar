import HeroRules
import SwiftUI

/// The month's fusion: four epic heroes of a faction, given up together, make one legendary hero no shard brings. The
/// legendary big, the four as cards owned or missing, and the one button that commits to it.
struct FusionPage: View {
    let store: AccountStore
    @Environment(Navigator.self) private var navigator
    @State private var isSure = false

    var body: some View {
        let account = store.account, fusion = Fusion.of(month: account.towerMonth), result = Roster.byID[fusion.result] ?? Roster.all[0]
        let owned = Set(account.heroes.map(\.kind)), have = fusion.parts.filter { owned.contains($0) }.count, ready = have == fusion.parts.count
        // Names under the cards only when one of them can be named: never-met heroes have none.
        let named = fusion.parts.contains { account.index.contains($0) }
        PageFrame(title: Topic.fusion.title,
                  purpose: tr("Four epic heroes of one faction, given up together, make one legendary hero that no shard brings. A new one each month.", "Quatre héros épiques d'une faction, donnés ensemble, font un héros légendaire qu'aucun éclat n'amène. Un nouveau chaque mois."),
                  topic: .fusion) {
            prize(result, isKnown: account.index.contains(result.id))
            KitSection(text: tr("The four", "Les quatre"), trailing: tr("\(have) of \(fusion.parts.count) yours", "\(have) sur \(fusion.parts.count) à toi"))
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(fusion.parts.enumerated()), id: \.element) { k, part in
                    if k > 0 { Spacer(minLength: 4) }
                    if let data = Roster.byID[part] { self.part(data, hero: account.heroes.first { $0.kind == part }, isKnown: account.index.contains(part), named: named) }
                }
            }
            .kitCard()
            commit(ready: ready, have: have, total: fusion.parts.count)
            KitSection(text: tr("Where they come from", "D'où ils viennent")).padding(.top, 4)
            VStack(spacing: 0) {
                source("calendar.badge.clock", tr("The week's tournament", "Le tournoi de la semaine"), tr("Its fifth prize is one of the four", "Son cinquième prix est l'un des quatre")) { navigator.go(.home, .event) }
                Divider().opacity(0.5).padding(.leading, 56).padding(.trailing, Kit.padding)
                source("flag.2.crossed.fill", tr("The faction's trial", "L'épreuve de la faction"), tr("Stage 7 gives one", "L'étape 7 en donne un")) { navigator.go(.places, .trial(result.faction)) }
                Divider().opacity(0.5).padding(.leading, 56).padding(.trailing, Kit.padding)
                source("seal.fill", tr("Ancient shards", "Éclats anciens"), tr("Epic heroes answer them too", "Les héros épiques y répondent aussi")) { navigator.go(.summon) }
            }
            .kitCard(padding: 0)
        }
    }

    /// The legendary to be had, big on its color: seen in full once met, a black shape without a name before.
    private func prize(_ data: HeroData, isKnown: Bool) -> some View {
        let faction = Faction.byID[data.faction]
        return HStack(alignment: .center, spacing: 14) {
            HeroCard(data: data, width: 112, showsName: false, isUnknown: !isKnown)
            VStack(alignment: .leading, spacing: 6) {
                Text(isKnown ? data.name.text : tr("Unknown hero", "Héros inconnu")).font(Kit.title(19)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    GearPage.pips(.legendary, size: 7)
                    Text(Rarity.legendary.name.text).font(Kit.strong).foregroundStyle(Kit.rarity(.legendary))
                }
                HStack(spacing: 5) {
                    Image(systemName: faction?.symbol ?? "flag.fill").font(.system(size: 11, weight: .semibold)).foregroundStyle(faction?.color ?? .secondary)
                    Text(faction?.name.text ?? data.faction).font(Kit.body).foregroundStyle(.secondary).lineLimit(1)
                }
                Text(isKnown ? tr("No shard brings this hero.", "Aucun éclat n'amène ce héros.") : tr("Seen once fused. No shard brings this hero: only the fusion.", "Révélé à la fusion. Aucun éclat ne l'amène : seule la fusion le donne."))
                    .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .kitTinted(Kit.rarity(.legendary))
    }

    private func part(_ data: HeroData, hero: Hero?, isKnown: Bool, named: Bool) -> some View {
        Button { if let hero { navigator.open(.hero(hero.id)) } else if isKnown { navigator.open(.index(data.id)) } } label: {
            VStack(spacing: named ? 2 : 6) {
                HeroCard(data: data, hero: hero, width: 80, showsName: named, isUnknown: !isKnown)
                HStack(spacing: 3) {
                    Image(systemName: hero == nil ? "circle.dashed" : "checkmark.circle.fill").font(.system(size: 10, weight: .bold))
                    Text(hero == nil ? tr("Missing", "Manquant") : tr("Yours", "À toi")).font(Kit.small)
                }
                .foregroundStyle(hero == nil ? Color.secondary : Kit.better)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(hero == nil && !isKnown)
    }

    /// The player's decision: give the four up. Asked twice, as nothing brings them back.
    private func commit(ready: Bool, have: Int, total: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    if isSure { _ = store.fuse(); isSure = false } else { isSure = true }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: ready ? "atom" : "lock.fill")
                        Text(isSure ? tr("Sure? Fuse the four", "Sûr ? Fusionner les quatre") : tr("Fuse", "Fusionner"))
                        if !ready { Text("\(have)/\(total)").opacity(0.8) }
                    }
                }
                .buttonStyle(.stone(.main, wide: true))
                .disabled(!ready)
                if isSure { Button(tr("Cancel", "Annuler")) { isSure = false }.buttonStyle(.stone(.plain)).fixedSize() }
            }
            Text(ready ? tr("The four leave the guild; their gear goes back to the vault.", "Les quatre quittent la guilde ; leur équipement retourne au coffre.")
                       : tr("Opens when the four are yours. Until then, nothing is spent.", "S'ouvre quand les quatre sont à toi. D'ici là, rien n'est dépensé."))
                .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func source(_ symbol: String, _ title: String, _ detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            KitRow(title: title, detail: detail) { KitIcon(symbol: symbol, size: 34) } trail: {
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, Kit.padding).padding(.vertical, 9).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
