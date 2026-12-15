import HeroRules
import SwiftUI

/// Summon: a card per kind of shard the player holds (how many, the guarantee as a bar), the chosen kind's two buttons, and the
/// odds and the month's fusion as rows. Opening shards is the player's own moment: the ceremony follows.
struct SummonPage: View {
    let store: AccountStore
    @Environment(Navigator.self) private var navigator
    @State private var chosen: ShardKind?

    private var account: Account { store.account }

    /// The kinds held, the rarest first.
    private var held: [ShardKind] { ShardKind.allCases.reversed().filter { account.wallet[.shard($0)] >= 1 } }

    /// The kind the buttons open: the one picked, else the rarest held.
    private func kind(_ held: [ShardKind]) -> ShardKind? { chosen.flatMap { held.contains($0) ? $0 : nil } ?? held.first }

    var body: some View {
        let held = held, kind = kind(held), total = held.reduce(0) { $0 + Int(account.wallet[.shard($1)]) }
        PageFrame(title: Tab.summon.name, hasBack: false,
                  purpose: tr("Each shard opened brings a hero. The rarer the shard, the rarer the hero; the guarantee makes them likelier after a dry spell. Shards wait: nothing is lost.", "Chaque éclat ouvert amène un héros. Plus l'éclat est rare, plus le héros l'est ; la garantie les rend plus probables après une période sans. Les éclats attendent : rien ne se perd."),
                  topic: .shards) {
            KitSection(text: tr("Your shards", "Tes éclats"), trailing: total > 0 ? tr("\(total) to open", "\(total) à ouvrir") : nil)
            if held.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    KitRow(title: tr("No shard to open", "Aucun éclat à ouvrir"), detail: tr("Quests, missions, the Arena and the market give them: the steward brings them back.", "Les quêtes, les missions, l'Arène et le marché en donnent : l'intendant les rapporte.")) {
                        KitIcon(symbol: "seal", color: .secondary)
                    } trail: { EmptyView() }
                    ShardSources(kind: .ancient, isOut: false)
                }
                .kitCard()
            }
            ForEach(held, id: \.self) { each in card(each, isOn: each == kind) }
            if let kind { buttons(kind) }
            KitSection(text: tr("To know more", "Pour en savoir plus")).padding(.top, 4)
            links(kind ?? .ancient)
        }
    }

    /// "Quartz", "Ancient": a kind in one word.
    static func short(_ kind: ShardKind) -> String {
        switch kind {
        case .common: tr("Quartz", "Quartz")
        case .ancient: tr("Ancient", "Ancien")
        case .void: tr("Void", "Néant")
        case .sacred: tr("Sacred", "Sacré")
        case .primal: tr("Primal", "Primordial")
        }
    }

    /// A kind in one lower-case word, for one shard: "quartz", "ancien", "sacré".
    static func word(_ kind: ShardKind) -> String { SummonPage.short(kind).lowercased() }

    // MARK: A kind of shard

    /// A kind: its icon, its name and best odds, how many; its guarantee as a bar, said in words.
    private func card(_ kind: ShardKind, isOn: Bool) -> some View {
        let n = Int(account.wallet[.shard(kind)]), shape = RoundedRectangle(cornerRadius: Kit.radius, style: .continuous)
        return Button { withAnimation(.easeOut(duration: 0.15)) { chosen = kind } } label: {
            VStack(alignment: .leading, spacing: 10) {
                KitRow(title: kind.name.text, detail: SummonPage.best(kind, isDoubled: account.event.theme == .summons)) {
                    ItemSquare(item: .shard(kind), size: 36)
                } trail: {
                    Text("×\(n)").font(Kit.figure(20)).fixedSize()
                }
                if let rule = Summoning.pity(kind).last {
                    PityLine(rule: rule, dry: account.counters[Summoning.counter(kind, rule.rarity)] ?? 0)
                } else {
                    Text(tr("No guarantee: every quartz shard is a fresh draw", "Pas de garantie : chaque éclat de quartz est un tirage neuf")).font(Kit.small).foregroundStyle(.secondary)
                }
            }
            .kitCard()
            .overlay { if isOn { shape.strokeBorder(Kit.action, lineWidth: 2) } }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// The two rarest answers and their odds: "Epic 8% · legendary 0.5%".
    static func best(_ kind: ShardKind, isDoubled: Bool) -> String {
        let table = ShardOdds.table(kind, isDoubled: isDoubled).filter { $0.1 > 0 }.suffix(2)
        return table.map { row in row.0.name.text + " " + Numbers.percent(row.1, digits: row.1 < 1 ? 1 : 0) }.joined(separator: " · ")
    }

    /// Summon one, and summon all.
    private func buttons(_ kind: ShardKind) -> some View {
        let n = Int(account.wallet[.shard(kind)])
        return HStack(spacing: 8) {
            // The chosen card says which kind: the buttons only say how many, and always fit.
            Button { store.summon(kind, times: 1) } label: {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                    Text(n >= 2 ? tr("Summon 1", "Invoquer 1") : tr("Summon · 1 \(SummonPage.word(kind))", "Invoquer · 1 \(SummonPage.word(kind))"))
                }
            }
            .buttonStyle(.stone(.main, wide: true))
            if n >= 2 {
                Button { store.summon(kind, times: n) } label: { Text(tr("Summon all · \(n)", "Tout invoquer · \(n)")) }
                    .buttonStyle(.stone(.plain, wide: true))
            }
        }
    }

    // MARK: The odds, the fusion, the tournament

    private func links(_ kind: ShardKind) -> some View {
        let fusion = Fusion.of(month: account.towerMonth), owned = Set(account.heroes.map(\.kind)), have = fusion.parts.filter { owned.contains($0) }.count
        let result = Roster.byID[fusion.result], faction = result.flatMap { Faction.byID[$0.faction] }
        return VStack(spacing: 0) {
            row(tr("Odds", "Chances"), tr("Of the \(SummonPage.short(kind).lowercased()) shard, rarity by rarity", "De l'éclat \(SummonPage.short(kind).lowercased()), rareté par rareté"), page: .odds(kind)) {
                KitIcon(symbol: "percent", size: 34).frame(width: 40)
            }
            Divider().opacity(0.5).padding(.leading, 62).padding(.trailing, Kit.padding)
            row(tr("The month's fusion", "La fusion du mois"),
                tr("4 epics of \(faction?.name.en ?? "a faction") make a legendary: \(have) of 4 yours", "4 épiques de \(faction?.name.fr ?? "la faction") font un légendaire : \(have) sur 4 à toi"), page: .fusion) {
                if let result { HeroCard(data: result, width: 40, showsName: false, isUnknown: !account.index.contains(result.id)) } else { KitIcon(symbol: "atom", size: 34).frame(width: 40) }
            }
            if account.event.theme == .summons {
                Divider().opacity(0.5).padding(.leading, 62).padding(.trailing, Kit.padding)
                Button { navigator.go(.home, .event) } label: {
                    KitRow(title: tr("Summoning tournament", "Tournoi d'invocation"), detail: tr("Legendary odds doubled this week", "Chances de légendaire doublées cette semaine")) {
                        KitIcon(symbol: "calendar.badge.clock", color: Kit.gold, size: 34).frame(width: 40)
                    } trail: { chevron }
                    .padding(.horizontal, Kit.padding).padding(.vertical, 9).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .kitCard(padding: 0)
    }

    private var chevron: some View { Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary) }

    private func row(_ title: String, _ detail: String, page: Page, @ViewBuilder lead: () -> some View) -> some View {
        let lead = lead()
        return Button { navigator.open(page) } label: {
            KitRow(title: title, detail: detail) { lead } trail: { chevron }
                .padding(.horizontal, Kit.padding).padding(.vertical, 9).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Where a kind of shard is found, as quiet buttons to each place.
struct ShardSources: View {
    let kind: ShardKind
    /// None held: say so over the buttons.
    var isOut = true
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let sources = ShardSource.of(kind)
        VStack(alignment: .leading, spacing: 8) {
            if isOut || sources.isEmpty {
                Text(sources.isEmpty ? tr("Nothing gives them yet.", "Rien n'en donne pour l'instant.") : tr("None left: where to find some.", "Aucun : où en trouver."))
                    .font(Kit.small).foregroundStyle(.secondary)
            }
            if !sources.isEmpty {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), alignment: .leading, spacing: 6) {
                    ForEach(sources, id: \.self) { source in
                        SummonChip(symbol: source.symbol, word: source.word) { source.go(navigator) }
                    }
                }
            }
        }
    }
}

/// A place of the game that gives shards.
enum ShardSource: Hashable {
    case campaign, quests, market, missions, arena, colossus, tower, calendar, tournament

    static func of(_ kind: ShardKind) -> [ShardSource] {
        switch kind {
        case .common: [.campaign, .quests, .market]
        case .ancient: [.missions, .quests, .arena, .colossus, .tower, .market]
        case .void: [.colossus, .calendar, .market]
        case .sacred: [.quests, .tournament, .arena, .colossus]
        case .primal: []
        }
    }

    var symbol: String {
        switch self {
        case .campaign: "map.fill"
        case .quests: "checklist"
        case .market: "cart.fill"
        case .missions: "list.number"
        case .arena: "trophy.fill"
        case .colossus: "figure.stand"
        case .tower: "building.2.fill"
        case .calendar: "calendar"
        case .tournament: "calendar.badge.clock"
        }
    }

    var word: String {
        switch self {
        case .campaign: tr("Campaign", "Campagne")
        case .quests: tr("Quests", "Quêtes")
        case .market: tr("Market", "Marché")
        case .missions: tr("Missions", "Missions")
        case .arena: tr("Arena", "Arène")
        case .colossus: tr("Colossus", "Colosse")
        case .tower: tr("Spire", "Flèche")
        case .calendar: tr("Calendar", "Calendrier")
        case .tournament: tr("Tourney", "Tournoi")
        }
    }

    @MainActor
    func go(_ navigator: Navigator) {
        switch self {
        case .campaign: navigator.go(.places, .campaign)
        case .quests, .calendar: navigator.go(.home, .quests)
        case .market: navigator.go(.citadel, .market)
        case .missions: navigator.go(.home, .missions)
        case .arena: navigator.go(.places, .arena)
        case .colossus: navigator.go(.places, .colossus)
        case .tower: navigator.go(.places, .tower)
        case .tournament: navigator.go(.home, .event)
        }
    }
}

/// A shortcut to a place: its symbol and its word, in a quiet capsule.
struct SummonChip: View {
    let symbol: String
    let word: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(Kit.action)
                Text(word).lineLimit(1)
            }
            .font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, 10).frame(maxWidth: .infinity, alignment: .leading).frame(height: 28)
            .background(Capsule().fill(Kit.raised))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(word)
    }
}

/// The odds of a shard, as the summoning tournament changes them.
enum ShardOdds {
    /// The odds as they are now: the summoning tournament doubles the legendary ones, the commonest pays for it.
    static func table(_ kind: ShardKind, isDoubled: Bool) -> [(Rarity, Double)] {
        var table = Summoning.odds(kind)
        guard isDoubled, let k = table.firstIndex(where: { $0.0 == .legendary }) else { return table }
        let extra = table[k].1
        table[k].1 *= 2
        if extra > 0, let first = table.indices.first { table[first].1 = max(0, table[first].1 - extra) }
        return table
    }
}

/// How close a shard's guarantee is: the rarity in its pips, a bar of the summons since the last hero of that rarity against
/// the point where its odds start growing, and in words what that means.
struct PityLine: View {
    let rule: Summoning.Pity
    let dry: Int

    var body: some View {
        let isOn = dry >= rule.after, words = isOn ? PityLine.now(rule.rarity, Double(dry - rule.after + 1) * rule.step) : PityLine.soon(rule.rarity, rule.after - dry)
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                GearPage.pips(rule.rarity, size: 6).frame(width: 46, alignment: .leading)
                KitBar(share: Double(dry) / Double(max(1, rule.after)), color: Kit.rarity(rule.rarity), height: 5)
                Text("\(min(dry, rule.after))/\(rule.after)").font(Kit.figure(12)).foregroundStyle(.secondary).lineLimit(1).frame(width: 50, alignment: .trailing)
            }
            HStack(spacing: 4) {
                if isOn { Image(systemName: "arrow.up").font(.system(size: 9, weight: .bold)).foregroundStyle(Kit.better) }
                Text(words).font(Kit.small).foregroundStyle(isOn ? Kit.better : Color.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(words)
    }

    /// "Legendary likelier in 12 summons".
    static func soon(_ rarity: Rarity, _ left: Int) -> String {
        tr("\(rarity.name.en) likelier in \(left) summon\(left == 1 ? "" : "s")",
           "\(rarity.name.fr) plus probable dans \(left) invocation\(left < 2 ? "" : "s")")
    }

    static func now(_ rarity: Rarity, _ bonus: Double) -> String {
        tr("\(rarity.name.en) odds +\(Numbers.percent(bonus)) now, more with each summon", "Chances de \(rarity.name.fr.lowercased()) +\(Numbers.percent(bonus)) maintenant, plus à chaque invocation")
    }
}
