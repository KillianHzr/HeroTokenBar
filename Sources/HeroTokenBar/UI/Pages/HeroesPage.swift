import HeroRules
import SwiftUI

/// What the heroes' pages remember while the app runs: the affinity shown, the order, the index's open factions.
@MainActor @Observable
final class HeroesSieve {
    enum Sort: Hashable, CaseIterable {
        case rarity, level, power

        var name: String {
            switch self {
            case .rarity: tr("Rarity", "Rareté")
            case .level: tr("Level", "Niveau")
            case .power: tr("Power", "Puissance")
            }
        }
    }

    static let shared = HeroesSieve()

    var affinity: Affinity?
    var sort = Sort.rarity
    /// The index's open factions; nil until the player opens or closes one: then the richest is open.
    var openFactions: Set<String>?

    func admits(_ data: HeroData) -> Bool { affinity.map { data.affinity == $0 } ?? true }

    /// The heroes owned as the list shows them, filtered and sorted: also the order of a hero page's arrows.
    func shown(_ account: Account) -> [Hero] {
        let power = HeroesSieve.powers(account)
        let heroes = account.heroes.filter { admits($0.data) }
        return switch sort {
        case .rarity: heroes.sorted { ($0.data.rarity, $0.stars, $0.level, power[$0.id] ?? 0, $0.id) > ($1.data.rarity, $1.stars, $1.level, power[$1.id] ?? 0, $1.id) }
        case .level: heroes.sorted { ($0.level, $0.stars, power[$0.id] ?? 0, $0.id) > ($1.level, $1.stars, power[$1.id] ?? 0, $1.id) }
        case .power: heroes.sorted { (power[$0.id] ?? 0, $0.id) > (power[$1.id] ?? 0, $1.id) }
        }
    }

    /// Every hero's power in the campaign, the hall and the index counted.
    static func powers(_ account: Account) -> [String: Double] {
        let boosts = TeamKey.boosts(account, leader: nil, place: .campaign)
        return Dictionary(account.heroes.map { ($0.id, Sheet($0, gear: account.gear(of: $0), boosts: boosts).power) }, uniquingKeysWith: { a, _ in a })
    }

    /// Whether a faction of the index is open: by default, the one with the most heroes met.
    func isOpen(_ faction: String, known: Set<String>) -> Bool {
        if let openFactions { return openFactions.contains(faction) }
        let richest = Faction.all.max { a, b in
            (Roster.of(faction: a.id).filter { known.contains($0.id) }.count, b.id) < (Roster.of(faction: b.id).filter { known.contains($0.id) }.count, a.id)
        }
        return richest?.id == faction
    }

    func toggle(_ faction: String, known: Set<String>) {
        var open = openFactions ?? Set(Faction.all.map(\.id).filter { isOpen($0, known: known) })
        if open.contains(faction) { open.remove(faction) } else { open.insert(faction) }
        openFactions = open
    }
}

/// The Heroes tab: whom the steward builds first, then every hero owned as a card. Click a hero for its page.
struct HeroesPage: View {
    let store: AccountStore
    @State private var picking = false

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: Kit.gap) {
                FocusBlock(store: store) { withAnimation(.easeOut(duration: 0.15)) { picking = true } }
                RosterBlock(store: store)
            }
            .frame(width: PanelView.size.width - 24, alignment: .leading)
            .padding(.horizontal, 12).padding(.top, 2).padding(.bottom, 16)
        }
        .scrollIndicators(.never)
        .overlay {
            if picking { FocusPicker(store: store) { withAnimation(.easeOut(duration: 0.15)) { picking = false } }.transition(.opacity) }
        }
    }

    /// The grid's measures: four cards of 92 with 8 between fill the card's inside (392) exactly.
    static let card: CGFloat = 92
    static let spacing: CGFloat = 8
    static var columns: [GridItem] { Array(repeating: GridItem(.fixed(card), spacing: spacing), count: 4) }
}

// MARK: Built first

/// The heroes the steward builds first: each with how far it is from its next step; a free seat to choose another.
struct FocusBlock: View {
    let store: AccountStore
    let pick: () -> Void

    var body: some View {
        let chosen = store.account.focus.filter { store.hero($0) != nil }, focus = store.play().focusHeroes
        VStack(alignment: .leading, spacing: 12) {
            KitSection(text: tr("Built first", "Construits en premier"), trailing: tr("they get everything first", "ils passent avant tout"))
            ForEach(focus) { hero in FocusRow(store: store, hero: hero, isChosen: chosen.contains(hero.id)) }
            if focus.isEmpty {
                Text(tr("Nobody yet: choose whom the steward builds first.", "Personne encore : choisis qui l'intendant construit en premier."))
                    .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if chosen.count < 3 {
                Button(action: pick) {
                    HStack(spacing: 8) {
                        Image(systemName: "plus.circle.fill").font(.system(size: 15)).foregroundStyle(Kit.action)
                        Text(chosen.isEmpty ? tr("Choose a hero", "Choisir un héros") : tr("Choose another hero", "Choisir un autre héros")).font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(Kit.action)
                        Spacer(minLength: 6)
                        Text(tr("\(3 - chosen.count) of 3 seats free", "\(3 - chosen.count) places libres sur 3")).font(Kit.small).foregroundStyle(Color.secondary)
                    }
                    .lineLimit(1)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .kitCard()
    }
}

/// One hero built first: its card, its name and role, and its next two steps as bars.
struct FocusRow: View {
    let store: AccountStore
    let hero: Hero
    let isChosen: Bool
    @Environment(Navigator.self) private var navigator

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button { navigator.open(.hero(hero.id)) } label: { HeroCard(hero: hero, width: 64, showsName: false) }
                .buttonStyle(.plain).help(tr("See this hero", "Voir ce héros"))
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .top, spacing: 6) {
                    NameAndRole(data: hero.data)
                    Spacer(minLength: 4)
                    if isChosen {
                        Button { store.setFocus(store.account.focus.filter { $0 != hero.id }) } label: {
                            Image(systemName: "xmark").font(.system(size: 9.5, weight: .bold)).foregroundStyle(.secondary)
                                .frame(width: 22, height: 22).background(Circle().fill(Kit.raised)).contentShape(Circle())
                        }
                        .buttonStyle(.plain).help(tr("No longer built first", "Ne plus le construire en premier"))
                        .accessibilityLabel(tr("Remove \(hero.data.name.en)", "Retirer \(hero.data.name.fr)"))
                    } else {
                        Text(tr("steward's pick", "choix de l'intendant")).font(Kit.small).foregroundStyle(.tertiary).lineLimit(1).fixedSize()
                            .help(tr("Until you choose: the strongest of the campaign team below six stars", "Tant que tu ne choisis pas : le plus fort de l'équipe de campagne sous six étoiles"))
                    }
                }
                ForEach(Array(Milestone.next(hero, in: store.account).prefix(2).enumerated()), id: \.offset) { _, step in MilestoneBar(step: step) }
            }
        }
    }
}

/// A hero's name and its role beside it; under it when the name is long (the name never cut).
struct NameAndRole: View {
    let data: HeroData

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                Text(data.name.text).font(Kit.title(15)).lineLimit(1).fixedSize()
                RoleChip(role: data.role)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(data.name.text).font(Kit.title(15)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                RoleChip(role: data.role)
            }
        }
    }
}

/// A role in a word, with its symbol.
struct RoleChip: View {
    let role: Role

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: role.symbol).font(.system(size: 8.5, weight: .bold))
            Text(role.name.text).font(.system(size: 10.5, weight: .semibold))
        }
        .foregroundStyle(.secondary).lineLimit(1).fixedSize()
        .padding(.horizontal, 7).frame(height: 18)
        .background(Capsule().fill(Kit.raised))
        .help(tr("Its role", "Son rôle"))
    }
}

/// A step of a hero's growth: what it is, where it stands, how far.
struct Milestone {
    let label: String
    let value: String
    let share: Double

    /// The next two steps: the level to its cap, the next star (or, at six stars, the ascension).
    static func next(_ hero: Hero, in account: Account) -> [Milestone] {
        var out: [Milestone] = []
        if !hero.isMaxed { out.append(level(hero)) }
        if hero.stars < Growth.maxStars { out.append(star(hero, in: account)) }
        if hero.ascension < 6 || out.isEmpty { out.append(ascension(hero)) }
        return out
    }

    static func level(_ hero: Hero) -> Milestone {
        let needed = Growth.xpNeeded(level: hero.level, stars: hero.stars)
        let done = hero.isMaxed ? 1 : (Double(hero.level) + min(1, hero.xp / needed)) / Double(hero.cap)
        return Milestone(label: tr("Level", "Niveau"), value: "\(hero.level) / \(hero.cap)", share: done)
    }

    /// The next star: at its cap, the steward gives as many heroes of its stars as it has stars. Counted: free heroes below epic
    /// and spirits, as the steward counts them.
    static func star(_ hero: Hero, in account: Account) -> Milestone {
        let ready = fodder(hero, in: account)
        let next = hero.stars + 1
        let label = tr("\(next)\(next == 2 ? "nd" : next == 3 ? "rd" : "th") star", "\(next)e étoile")
        return Milestone(label: label, value: tr("fodder \(ready) / \(hero.stars)", "fourrage \(ready) / \(hero.stars)"), share: Double(ready) / Double(max(1, hero.stars)))
    }

    static func ascension(_ hero: Hero) -> Milestone {
        Milestone(label: tr("Ascension", "Ascension"), value: "\(hero.ascension) / 6", share: Double(hero.ascension) / 6)
    }

    /// Heroes the steward may give to this one, and spirits, up to what a star asks.
    static func fodder(_ hero: Hero, in account: Account) -> Int {
        let busy = Set(account.teams.values.flatMap { $0 } + account.focus)
        let free = account.heroes.filter { $0.id != hero.id && !$0.isLocked && !busy.contains($0.id) && $0.data.rarity < .epic && $0.stars == hero.stars }.count
        return min(hero.stars, free + Int(account.wallet[.spirit(stars: hero.stars)]))
    }
}

/// A step as a line and a thin bar.
struct MilestoneBar: View {
    let step: Milestone

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(step.label).font(Kit.small).foregroundStyle(.secondary).lineLimit(1)
                Spacer(minLength: 6)
                Text(step.value).font(.system(size: 11.5, weight: .semibold, design: .rounded).monospacedDigit()).lineLimit(1).fixedSize()
            }
            KitBar(share: step.share)
        }
    }
}

/// Whom to build first: the heroes owned, the strongest first. One tap chooses.
struct FocusPicker: View {
    let store: AccountStore
    let close: () -> Void

    var body: some View {
        let account = store.account, power = HeroesSieve.powers(account)
        let heroes = account.heroes.filter { !account.focus.contains($0.id) }.sorted { (power[$0.id] ?? 0, $0.id) > (power[$1.id] ?? 0, $1.id) }
        ZStack {
            Color.black.opacity(0.55).contentShape(Rectangle()).onTapGesture(perform: close)
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(tr("Build first", "Construire en premier")).font(Kit.title(17)).lineLimit(1)
                    Spacer(minLength: 6)
                    Button(action: close) {
                        Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.secondary)
                            .frame(width: 26, height: 26).background(Circle().fill(Kit.raised)).contentShape(Circle())
                    }
                    .buttonStyle(.plain).keyboardShortcut(.cancelAction).help(tr("Close", "Fermer"))
                }
                Text(tr("The steward gives books, potions, masteries and training to these heroes before the others.",
                        "L'intendant donne grimoires, potions, maîtrises et entraînement à ces héros avant les autres."))
                    .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                ScrollView(.vertical) {
                    LazyVGrid(columns: HeroesPage.columns, alignment: .leading, spacing: 10) {
                        ForEach(heroes) { hero in
                            Button { store.setFocus(account.focus.filter { store.hero($0) != nil } + [hero.id]); close() } label: { HeroCard(hero: hero, width: HeroesPage.card) }
                                .buttonStyle(.plain).help(tr("Build \(hero.data.name.en) first", "Construire \(hero.data.name.fr) en premier"))
                        }
                    }
                    .padding(.top, 4)
                }
                .scrollIndicators(.never)
            }
            .padding(Kit.padding)
            .background(RoundedRectangle(cornerRadius: Kit.radius, style: .continuous).fill(Kit.ground))
            .background(RoundedRectangle(cornerRadius: Kit.radius, style: .continuous).fill(Kit.card))
            .overlay(RoundedRectangle(cornerRadius: Kit.radius, style: .continuous).strokeBorder(Kit.hairline))
            .frame(width: PanelView.size.width - 24)
            .padding(.vertical, 12)
        }
    }
}

// MARK: Everyone

/// Every hero owned as a card: filtered by affinity, sorted by rarity, level or power. The index's count on the right.
struct RosterBlock: View {
    let store: AccountStore
    @Environment(Navigator.self) private var navigator
    private var sieve: HeroesSieve { .shared }

    var body: some View {
        let account = store.account, shown = sieve.shown(account), marks = badges(account)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                KitSection(text: tr("Your \(account.heroes.count) heroes", "Tes \(account.heroes.count) héros"))
                Button { navigator.open(.indexAll) } label: {
                    HStack(spacing: 4) {
                        Text(tr("\(Set(account.index).count) of \(Roster.all.count) met", "\(Set(account.index).count) sur \(Roster.all.count) rencontrés"))
                        Image(systemName: "chevron.right").font(.system(size: 9, weight: .bold))
                    }
                    .font(Kit.small).foregroundStyle(Kit.action).lineLimit(1).fixedSize().contentShape(Rectangle())
                }
                .buttonStyle(.plain).help(tr("The index: every hero of the game", "L'index : tous les héros du jeu"))
            }
            filters
            if shown.isEmpty {
                HStack(spacing: 8) {
                    Text(tr("No hero of this affinity yet.", "Aucun héros de cette affinité pour l'instant.")).font(Kit.small).foregroundStyle(.secondary)
                    Spacer(minLength: 6)
                    Button(tr("Show all", "Tout montrer")) { sieve.affinity = nil }.buttonStyle(.kitQuiet)
                }
            } else {
                LazyVGrid(columns: HeroesPage.columns, alignment: .leading, spacing: 10) {
                    ForEach(shown) { hero in
                        Button { navigator.open(.hero(hero.id)) } label: { HeroCard(hero: hero, width: HeroesPage.card, badge: marks[hero.id]) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.top, 2)
            }
        }
        .kitCard()
    }

    private var filters: some View {
        HStack(spacing: 6) {
            Button { withAnimation(.easeOut(duration: 0.14)) { sieve.affinity = nil } } label: { KitChip(text: tr("All", "Tous"), isOn: sieve.affinity == nil) }
                .buttonStyle(.plain)
            ForEach(Affinity.allCases, id: \.self) { affinity in
                let isOn = sieve.affinity == affinity
                Button { withAnimation(.easeOut(duration: 0.14)) { sieve.affinity = isOn ? nil : affinity } } label: {
                    Image(systemName: affinity.symbol).font(.system(size: 11, weight: .bold)).foregroundStyle(affinity.color)
                        .frame(width: 34, height: 24)
                        .background(Capsule().fill(isOn ? Kit.action.opacity(0.3) : Kit.card))
                        .overlay(Capsule().strokeBorder(isOn ? Kit.action : Color.clear, lineWidth: 1.5))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain).help(affinity.name.text).accessibilityLabel(affinity.name.text).accessibilityAddTraits(isOn ? .isSelected : [])
            }
            Spacer(minLength: 6)
            Button {
                let all = HeroesSieve.Sort.allCases
                withAnimation(.easeOut(duration: 0.14)) { sieve.sort = all[((all.firstIndex(of: sieve.sort) ?? 0) + 1) % all.count] }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.up.arrow.down").font(.system(size: 9, weight: .bold))
                    Text(sieve.sort.name).font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(.secondary).lineLimit(1).fixedSize()
                .padding(.horizontal, 10).frame(height: 24).background(Capsule().fill(Kit.card)).contentShape(Capsule())
            }
            .buttonStyle(.plain).help(tr("Sorted by \(sieve.sort.name.lowercased()): tap for another order", "Trié par \(sieve.sort.name.lowercased()) : touche pour un autre ordre"))
        }
    }

    /// A word over the heroes the steward found for a wall of the campaign: "9-3".
    private func badges(_ account: Account) -> [String: String] {
        guard let wall = account.walls["campaign"], wall.isHeld, StageID.all.indices.contains(wall.stage) else { return [:] }
        let team = Set(account.teams["campaign"] ?? [])
        return Dictionary((wall.proposal ?? []).filter { !team.contains($0) }.map { ($0, StageID.all[wall.stage].label) }, uniquingKeysWith: { a, _ in a })
    }
}
