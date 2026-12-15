import HeroRules
import SwiftUI

/// A hero the player owns: who it is and what it is worth, in a card washed with its rarity; then its stats, skills, gear,
/// masteries and growth, each in its card. The steward grows it: the player decides only whether it is built first, and
/// may lock it.
struct HeroPage: View {
    let store: AccountStore
    let id: String
    @Environment(Navigator.self) private var navigator

    var body: some View {
        if let hero = store.hero(id) {
            let sheet = store.sheet(hero)
            PageFrame(title: "", trailing: AnyView(controls(hero))) {
                ScrollViewReader { proxy in
                    VStack(alignment: .leading, spacing: Kit.gap) {
                        HeroHead(store: store, hero: hero, sheet: sheet)
                        HeroStatsPart(sheet: sheet)
                        HeroSkillsPart(store: store, hero: hero).id(Navigator.HeroPart.skills)
                        HeroGearPart(store: store, hero: hero, sheet: sheet).id(Navigator.HeroPart.gear)
                        HeroMasteriesPart(store: store, hero: hero).id(Navigator.HeroPart.masteries)
                        HeroGrowthPart(store: store, hero: hero).id(Navigator.HeroPart.growth)
                    }
                    .onAppear {
                        // Opened for one part (a decision on Home): that part comes into view, once.
                        guard navigator.heroPart != .summary else { return }
                        proxy.scrollTo(navigator.heroPart, anchor: .top)
                        navigator.heroPart = .summary
                    }
                }
            }
        } else {
            PageFrame(title: tr("Gone", "Parti")) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(tr("This hero has left", "Ce héros est parti")).font(Kit.title(15))
                    Text(tr("Given as fodder or fused. It stays in the index.", "Donné en fourrage ou fusionné. Il reste dans l'index.")).font(Kit.small).foregroundStyle(.secondary)
                    Button(tr("Back", "Retour")) { navigator.back() }.buttonStyle(.kit)
                }
                .kitCard()
            }
        }
    }

    /// Top right: the hero before and after in the list's order, and its place in the index.
    private func controls(_ hero: Hero) -> some View {
        let list = neighbours(hero)
        return HStack(spacing: 6) {
            if let list, let k = list.firstIndex(where: { $0.id == hero.id }) {
                round("chevron.up", tr("Previous hero", "Héros précédent")) { step(list, k - 1) }
                Text("\(k + 1) / \(list.count)").font(.system(size: 11.5, weight: .semibold, design: .rounded).monospacedDigit()).foregroundStyle(.secondary).fixedSize()
                round("chevron.down", tr("Next hero", "Héros suivant")) { step(list, k + 1) }
            }
            round("books.vertical.fill", tr("In the index", "Dans l'index")) { navigator.open(.index(hero.kind)) }
                .padding(.leading, 4)
        }
    }

    private func round(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 11.5, weight: .semibold)).frame(width: 28, height: 28)
                .background(Circle().fill(Kit.card)).contentShape(Circle())
        }
        .buttonStyle(.plain).help(label).accessibilityLabel(label)
    }

    /// The list the hero was opened from, in its order; nil when it is alone.
    private func neighbours(_ hero: Hero) -> [Hero]? {
        var list = HeroesSieve.shared.shown(store.account)
        if !list.contains(where: { $0.id == hero.id }) { list = store.account.heroes }
        return list.count > 1 ? list : nil
    }

    private func step(_ list: [Hero], _ k: Int) {
        let next = list[(k + list.count) % list.count]
        if !navigator.path.isEmpty { navigator.path[navigator.path.count - 1] = .hero(next.id) }
    }
}

// MARK: The head

/// Who the hero is, in the card washed with its rarity: itself moving, its name and title, rarity, affinity, role,
/// faction; its level, stars and power; whether it is built first, and its lock.
struct HeroHead: View {
    let store: AccountStore
    let hero: Hero
    let sheet: Sheet
    @Environment(\.frozen) private var frozen
    @State private var strikes = 0

    var body: some View {
        let data = hero.data
        VStack(alignment: .leading, spacing: 12) {
            HeroIdentity(data: data, frozen: frozen, strikes: strikes) { strikes += 1 }
            HStack(spacing: 6) {
                KitTile(label: tr("Level", "Niveau"), value: "\(hero.level) / \(hero.cap)")
                KitTile(label: tr("Stars", "Étoiles"), value: String(repeating: "★", count: max(1, hero.stars)), tone: Kit.gold)
                    .help(hero.ascension > 0 ? "\(tr("Ascension", "Ascension")) \(hero.ascension) / 6" : tr("\(hero.stars) stars", "\(hero.stars) étoiles"))
                KitTile(label: tr("Power", "Puissance"), value: Numbers.full(Int(sheet.power)))
            }
            actions
        }
        .kitTinted(Kit.rarity(data.rarity))
    }

    /// Built first or not, and why the button is as it is; the lock.
    private var actions: some View {
        let chosen = store.account.focus.filter { store.hero($0) != nil }, isChosen = chosen.contains(hero.id)
        let isPick = chosen.isEmpty && store.play().focusHeroes.contains { $0.id == hero.id }
        let line: String? = isChosen ? tr("Heroes built first: \(chosen.count) / 3", "Héros construits en premier : \(chosen.count) / 3")
            : chosen.count >= 3 ? tr("Three heroes are built first already: remove one on the Heroes page.", "Trois héros sont déjà construits en premier : retires-en un sur la page Héros.")
            : isPick ? tr("The steward builds it first for now: the strongest of the campaign team below six stars.", "L'intendant le construit en premier pour l'instant : le plus fort de l'équipe de campagne sous six étoiles.")
            : nil
        return VStack(alignment: .leading, spacing: 8) {
            buttons(chosen: chosen, isChosen: isChosen)
            if let line { Text(line).font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
    }

    private func buttons(chosen: [String], isChosen: Bool) -> some View {
        HStack(spacing: 10) {
            if isChosen {
                Button { store.setFocus(chosen.filter { $0 != hero.id }) } label: { Label(tr("Built first", "Construit en premier"), systemImage: "checkmark") }
                    .buttonStyle(.kitQuiet).help(tr("Tap to stop building it first", "Touche pour ne plus le construire en premier"))
            } else {
                Button { store.setFocus(chosen + [hero.id]) } label: { Label(tr("Build first", "Construire en premier"), systemImage: "arrow.up.circle.fill") }
                    .buttonStyle(.kit).disabled(chosen.count >= 3)
                    .help(tr("The steward gives it books, potions, masteries and training before the others", "L'intendant lui donne grimoires, potions, maîtrises et entraînement avant les autres"))
            }
            Spacer(minLength: 6)
            Button { store.lock(hero.id, !hero.isLocked) } label: {
                Label(hero.isLocked ? tr("Locked", "Verrouillé") : tr("Lock", "Verrouiller"), systemImage: hero.isLocked ? "lock.fill" : "lock.open")
            }
            .buttonStyle(.kitQuiet)
            .help(hero.isLocked ? tr("Never given as fodder. Tap to unlock.", "Jamais donné en fourrage. Touche pour déverrouiller.") : tr("Lock it: never given as fodder", "Le verrouiller : jamais donné en fourrage"))
        }
    }
}

/// Someone of the roster: itself moving (a still black shape when never owned), its name, title, rarity in pips and word,
/// affinity and role, faction, each with its symbol and its word.
struct HeroIdentity: View {
    let data: HeroData
    var isUnknown = false
    let frozen: Date?
    var strikes = 0
    var strike: () -> Void = {}

    static let box: CGFloat = 132

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Button(action: strike) {
                HeroFigure(kind: data.id, box: HeroIdentity.box, isUnknown: isUnknown, cue: strikes, frozen: frozen)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.black.opacity(0.18)))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain).disabled(isUnknown)
            .accessibilityLabel(isUnknown ? tr("Unknown hero", "Héros inconnu") : tr("Make it strike", "Le faire frapper"))
            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(isUnknown ? tr("Unknown hero", "Héros inconnu") : data.name.text).font(Kit.title(20)).foregroundStyle(isUnknown ? Color.secondary : Color.primary)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    if !isUnknown { Text(data.title.text).font(Kit.small).foregroundStyle(.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true) }
                }
                HStack(spacing: 5) {
                    HStack(spacing: 2) { ForEach(0..<data.rarity.pips, id: \.self) { _ in Image(systemName: "diamond.fill").font(.system(size: 7)) } }
                    Text(data.rarity.name.text).font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(Kit.rarity(data.rarity)).lineLimit(1)
                if !isUnknown {
                    HStack(spacing: 12) {
                        fact(data.affinity.symbol, data.affinity.color, data.affinity.name.text)
                        fact(data.role.symbol, .secondary, data.role.name.text)
                    }
                }
                if let faction = Faction.byID[data.faction] { fact(faction.symbol, faction.color, faction.name.text) }
            }
            Spacer(minLength: 0)
        }
    }

    private func fact(_ symbol: String, _ color: Color, _ word: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol).font(.system(size: 10, weight: .bold)).foregroundStyle(color).frame(width: 13)
            Text(word).font(Kit.small).lineLimit(1)
        }
    }
}

/// A hero moving at a whole scale (its pixels kept square), its drawing centered in a square box.
struct HeroFigure: View {
    let kind: String
    var box: CGFloat = 116
    var isUnknown = false
    var cue = 0
    let frozen: Date?

    var body: some View {
        let unit = Art.unit("u/\(kind)")
        let canvas = unit?.size ?? CGSize(width: 64, height: 64), drawn = unit?.bounds ?? CGRect(x: 0, y: 0, width: 64, height: 64)
        let scale = max(1, min(4, ((box - 4) / max(1, drawn.width, drawn.height)).rounded(.down)))
        let width = canvas.width * scale, height = (canvas.height - Unit.ground + 4) * scale
        Performer(name: "u/\(kind)", scale: scale, sheen: isUnknown ? .shadow : .plain, cue: cue, frozen: frozen, isStill: isUnknown)
            .offset(x: width / 2 - drawn.midX * scale, y: height / 2 - drawn.midY * scale)
            .frame(width: box, height: box)
            .clipped()
    }
}

// MARK: Stats

/// Its stats as they count in the campaign, gear and bonuses in.
struct HeroStatsPart: View {
    let sheet: Sheet

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            KitSection(text: tr("Stats", "Stats"), trailing: tr("in the campaign, gear counted", "en campagne, équipement compris"))
            HeroStatTable(stats: sheet.stats)
        }
        .kitCard()
    }
}

/// Stats two by two: the name on the left, the figure on the right.
struct HeroStatTable: View {
    let stats: Stats

    var body: some View {
        let all = Stat.allCases
        VStack(spacing: 0) {
            ForEach(Array(stride(from: 0, to: all.count, by: 2)), id: \.self) { i in
                if i > 0 { Divider().opacity(0.5) }
                HStack(spacing: 20) {
                    cell(all[i])
                    if i + 1 < all.count { cell(all[i + 1]) } else { Color.clear.frame(maxWidth: .infinity) }
                }
                .frame(height: 28)
            }
        }
    }

    private func cell(_ stat: Stat) -> some View {
        HStack(spacing: 6) {
            Image(systemName: HeroWords.symbol(stat)).font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary).frame(width: 14)
            Text(stat.name.text).font(Kit.small).foregroundStyle(.secondary).lineLimit(1)
            Spacer(minLength: 6)
            Text(stat.isPercent ? Numbers.percent(stats[stat]) : Numbers.plain(stats[stat])).font(Kit.figure(13)).lineLimit(1).fixedSize()
        }
        .frame(maxWidth: .infinity)
    }
}
