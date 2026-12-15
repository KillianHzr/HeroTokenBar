import HeroRules
import SwiftUI

/// The steward's orders: the week's goal (or the player's own shares of energy), the campaign's goal, the keys it uses, what
/// it does with heroes and gear. Every change counts at once.
struct ProgrammePage: View {
    let store: AccountStore

    private var programme: Programme { store.account.programme }

    var body: some View {
        PageFrame(title: tr("The programme", "Le programme"),
                  purpose: tr("What the steward does with your energy and your keys while you work. Changes count at once.",
                              "Ce que l'intendant fait de ton énergie et de tes clés pendant que tu travailles. Les changements comptent tout de suite."),
                  topic: .steward) {
            week
            goal
            keys
            heroes
            gear
        }
    }

    private func set(_ change: (inout Programme) -> Void) {
        var next = programme
        change(&next)
        store.setProgramme(next)
    }

    // MARK: The week's goal, or the player's own shares

    private var week: some View {
        let isCustom = programme.week == .custom
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 4) { KitSection(text: tr("This week's goal", "Objectif de la semaine")); InfoButton(.energy) }
            Choice(options: WeekCard.goals.map { ($0, ProgrammeText.week($0)) }, selection: Binding { programme.week } set: { value in set { $0.week = value } })
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "bolt.fill").font(.system(size: 10, weight: .bold)).foregroundStyle(Kit.action)
                Text(ProgrammeText.weekLine(store)).font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Divider().opacity(0.5)
            KitRow(title: ProgrammeText.week(.custom), detail: tr("Give each place its own share", "Donne à chaque lieu sa propre part")) {
                KitIcon(symbol: "slider.horizontal.3", size: 32)
            } trail: {
                KitSwitch(isOn: Binding { isCustom } set: { on in set { $0.week = on ? .custom : .balanced } }, label: ProgrammeText.week(.custom))
            }
            if isCustom {
                let total = ProgrammeText.uses.reduce(0) { $0 + max(0, programme.shares[$1] ?? 0) }
                ForEach(ProgrammeText.uses, id: \.self) { use in shareRow(use, weight: programme.shares[use] ?? 0, total: total) }
                if total <= 0 {
                    Label(tr("No share: nobody fights", "Aucune part\u{00A0}: personne ne combat"), systemImage: "exclamationmark.circle.fill").font(Kit.small).foregroundStyle(Kit.worse)
                }
            }
        }
        .kitCard()
    }

    private func shareRow(_ use: String, weight: Double, total: Double) -> some View {
        let share = total > 0 ? max(0, weight) / total : 0, isOpen = ProgrammeText.isOpen(use, store)
        return HStack(spacing: 10) {
            ProgrammeText.icon(use, size: 32)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(ProgrammeText.name(use)).font(Kit.strong).foregroundStyle(isOpen ? Color.primary : Color.secondary).lineLimit(1)
                    Spacer(minLength: 4)
                    if !isOpen {
                        HStack(spacing: 3) { Image(systemName: "lock.fill").font(.system(size: 8.5)); Text(ModeGate.short(ProgrammeText.gate(use))) }
                            .font(Kit.small).foregroundStyle(.secondary).lineLimit(1).fixedSize()
                            .help(ModeGate.line(ProgrammeText.gate(use), store))
                    }
                    Text(Numbers.percent(share * 100)).font(Kit.figure(13)).foregroundStyle(weight > 0 ? Color.primary : Color.secondary).lineLimit(1).fixedSize()
                }
                KitBar(share: share, color: weight > 0 ? Kit.action : Color.white.opacity(0.2))
            }
            HStack(spacing: 6) {
                step("minus", tr("Less", "Moins"), isOn: weight > 0) { set { $0.shares[use] = max(0, (($0.shares[use] ?? 0) * 10 - 1).rounded() / 10) } }
                step("plus", tr("More", "Plus"), isOn: weight < 1) { set { $0.shares[use] = min(1, (($0.shares[use] ?? 0) * 10 + 1).rounded() / 10) } }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(ProgrammeText.name(use))
    }

    private func step(_ symbol: String, _ label: String, isOn: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 11, weight: .bold)).frame(width: 26, height: 26).background(Circle().fill(Kit.raised)).contentShape(Circle())
        }
        .buttonStyle(.plain).disabled(!isOn).opacity(isOn ? 1 : 0.35).help(label).accessibilityLabel(label)
    }

    // MARK: The campaign

    private var goal: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 4) { KitSection(text: tr("Campaign", "Campagne")); InfoButton(.campaign) }
            Choice(options: [(Programme.Goal.progress, tr("Push on", "Avancer")), (.farm, tr("Replay", "Rejouer"))], selection: Binding { programme.goal } set: { value in set { $0.goal = value } })
            Text(programme.goal == .progress ? tr("Goes for the next stage; after a defeat, replays won ones for a while.", "Vise l'étape suivante\u{00A0}; après une défaite, rejoue un moment des étapes gagnées.")
                                             : tr("Replays the furthest stage won: safe battles, steady loot.", "Rejoue l'étape gagnée la plus loin\u{00A0}: des combats sûrs, un butin régulier."))
                .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .kitCard()
    }

    // MARK: Keys

    private var keys: some View {
        VStack(alignment: .leading, spacing: 10) {
            KitSection(text: tr("Keys", "Clés"))
            toggle(.colossus, PlaceWords.colossus, tr("Strikes with every key, at the hardest level open", "Frappe avec chaque clé, au niveau ouvert le plus dur"), nil, Binding { programme.colossus } set: { v in set { $0.colossus = v } })
            toggle(.tower, PlaceWords.spire, tr("Climbs the next floor; waits after a defeat", "Monte l'étage suivant\u{00A0}; attend après une défaite"), ModeGate.tower, Binding { programme.tower } set: { v in set { $0.tower = v } })
            toggle(.trial, Topic.trials.title, tr("Takes each faction of three heroes or more", "Mène chaque faction d'au moins trois héros"), ModeGate.trials, Binding { programme.trials } set: { v in set { $0.trials = v } })
            toggle(.arena, PlaceWords.arena, tr("Uses every ticket, on the lowest rival", "Prend chaque ticket, contre le rival le plus bas"), ModeGate.arena, Binding { programme.arena } set: { v in set { $0.arena = v } })
        }
        .kitCard()
    }

    private func toggle(_ kind: KeyKind, _ title: String, _ line: String, _ gate: Int?, _ value: Binding<Bool>) -> some View {
        let shut = gate.map { store.account.campaign.count < $0 } ?? false
        return row(Item.key(kind).symbol, Item.key(kind).color, title, shut ? tr("Opens after \(gate ?? 0) campaign stages", "S'ouvre après \(gate ?? 0) étapes de campagne") : line, value)
    }

    private func row(_ symbol: String, _ color: Color, _ title: String, _ line: String, _ value: Binding<Bool>) -> some View {
        KitRow(title: title, detail: line) {
            KitIcon(symbol: symbol, color: color, size: 32)
        } trail: {
            KitSwitch(isOn: value, label: title)
        }
    }

    // MARK: Heroes

    private var heroes: some View {
        VStack(alignment: .leading, spacing: 10) {
            KitSection(text: tr("Heroes", "Héros"))
            row("star.circle.fill", Kit.gold, tr("Rank up fodder", "Monter le fourrage"), tr("Feeds heroes in no team, never a locked one", "Prend les héros hors équipe, jamais un verrouillé"),
                Binding { programme.ranksFodder } set: { v in set { $0.ranksFodder = v } })
            row("shield.fill", Kit.action, tr("Equip the teams", "Équiper les équipes"), tr("Puts on the best free gear, for each role", "Met le meilleur équipement libre, selon le rôle"),
                Binding { programme.equips } set: { v in set { $0.equips = v } })
        }
        .kitCard()
    }

    // MARK: Gear and rewards

    private var gear: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 4) { KitSection(text: tr("Gear and rewards", "Équipement et récompenses")); InfoButton(.gear) }
            Text(tr("Sell gear as it drops", "Vendre l'équipement à la sortie")).font(Kit.strong)
            Choice(options: [(Rarity?.none, tr("Never", "Jamais")), (.uncommon, Rarity.common.name.text), (.rare, "≤ " + Rarity.uncommon.name.text), (.epic, "≤ " + Rarity.rare.name.text)],
                   selection: Binding { programme.sellsBelow } set: { v in set { $0.sellsBelow = v } })
                .help(tr("Pieces with 6 stars are always kept.", "Les pièces à 6 étoiles sont toujours gardées."))
            Text(tr("Claim rewards for you after", "Récupérer à ta place après")).font(Kit.strong).padding(.top, 2)
            Choice(options: [1.0, 3, 6, 12, 24].map { ($0, "\(Int($0)) h") }, selection: Binding { programme.claimsAfter } set: { v in set { $0.claimsAfter = v } })
                .help(tr("Quests, chests and milestones you have not claimed are taken after this delay.", "Les quêtes, coffres et paliers que tu n'as pas récupérés sont pris après ce délai."))
        }
        .kitCard()
    }
}

/// The programme in words, for this page and the places.
@MainActor
enum ProgrammeText {
    /// Every use energy can be given to.
    static let uses = ["campaign"] + Dungeon.allCases.filter { $0.keep == nil }.map { "dungeon.\($0.rawValue)" } + ["keep"]

    static func name(_ use: String) -> String {
        if use == "campaign" { return tr("Campaign", "Campagne") }
        if use == "keep" { return tr("Keeps", "Sanctuaires") }
        if use.hasPrefix("dungeon."), let d = Dungeon(rawValue: String(use.dropFirst(8))) { return d.name.text }
        return use
    }

    static func week(_ week: Programme.Week) -> String {
        switch week {
        case .balanced: tr("Balanced", "Équilibré")
        case .growth: tr("Growth", "Progrès")
        case .gear: tr("Gear", "Équipement")
        case .potions: tr("Potions", "Potions")
        case .custom: tr("Custom", "Personnalisé")
        }
    }

    static func weekHelp(_ week: Programme.Week) -> String {
        switch week {
        case .balanced: tr("The campaign, the week's gear dungeon and the keeps", "La campagne, le donjon d'équipement de la semaine et les sanctuaires")
        case .growth: tr("Mostly the campaign: levels and stages", "Surtout la campagne\u{00A0}: niveaux et étapes")
        case .gear: tr("Mostly the week's gear dungeon", "Surtout le donjon d'équipement de la semaine")
        case .potions: tr("Mostly the keeps: potions for ascensions", "Surtout les sanctuaires\u{00A0}: des potions pour les ascensions")
        case .custom: tr("Your own shares, set in the programme", "Tes propres parts, réglées dans le programme")
        }
    }

    /// Where the energy goes this week: "Campaign 50 % · Wyrm's Lair 30 % · Keeps 20 %".
    static func weekLine(_ store: AccountStore) -> String {
        let play = store.play()
        let shares = uses.map { ($0, share(play, $0)) }.filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }
        if shares.isEmpty { return tr("No energy is spent: give a place a share.", "Aucune énergie n'est dépensée\u{00A0}: donne une part à un lieu.") }
        let line = shares.map { "\(name($0.0))\u{00A0}\(Numbers.percent($0.1 * 100))" }.joined(separator: " · ")
        return store.account.programme.week == .custom ? tr("Your shares: ", "Tes parts\u{00A0}: ") + line : line
    }

    /// A use's face: the campaign's map, a dungeon's boss, the keeps' flask.
    static func icon(_ use: String, size: CGFloat) -> some View {
        Group {
            if use.hasPrefix("dungeon."), let d = Dungeon(rawValue: String(use.dropFirst(8))) {
                Face(kind: d.boss, size: size * 0.9)
                    .frame(width: size, height: size)
                    .background(RoundedRectangle(cornerRadius: size * 0.25, style: .continuous).fill(VenuePlace.place(d).light.opacity(0.15)))
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.25, style: .continuous))
            } else {
                KitIcon(symbol: use == "keep" ? Topic.keeps.symbol : Topic.campaign.symbol, size: size)
            }
        }
        .frame(width: size, height: size)
    }

    /// Its share of the energy this week, from 0 to 1.
    static func share(_ play: Play, _ use: String) -> Double {
        let shares = play.weekShares, total = shares.values.reduce(0) { $0 + max(0, $1) }
        return total > 0 ? max(0, shares[use] ?? 0) / total : 0
    }

    /// The campaign stages a use waits for.
    static func gate(_ use: String) -> Int {
        use == "keep" ? ModeGate.keeps : use.hasPrefix("dungeon.") ? ModeGate.dungeons : 0
    }

    static func isOpen(_ use: String, _ store: AccountStore) -> Bool { store.account.campaign.count >= gate(use) }
}
