import HeroRules
import SwiftUI

/// The guild's citadel: its painting in a card, then its places as rows (the hall, the market, the vault, the quests...), then
/// the treasury, and last the app's own rows: settings, help, quit. The steward does the work in each; the player comes to
/// look, and may step in.
struct CitadelPage: View {
    let store: AccountStore
    @Environment(Navigator.self) private var navigator
    @Environment(\.frozen) private var frozen

    private var account: Account { store.account }

    /// The window on the painting, in its own points: the sky above and the yard below are left out.
    static let top: CGFloat = 176
    static let window: CGFloat = 318
    /// The card's inside, the page's width.
    static let width = PanelView.size.width - 24
    static var scale: CGFloat { width / CitadelPainting.size.width }

    var body: some View {
        PageFrame(title: Tab.citadel.name, hasBack: false,
                  purpose: tr("The guild's buildings. The steward builds the hall, claims the quests and tends the gear while you work: come and look.", "Les bâtiments de la guilde. L'intendant bâtit le hall, récupère les quêtes et entretient l'équipement pendant que tu travailles : viens voir.")) {
            painting
            places
            CitadelWallet(store: store).padding(.top, 2)
            app
        }
    }

    // MARK: The app

    private var app: some View {
        VStack(alignment: .leading, spacing: 8) {
            KitSection(text: "HeroTokenBar")
            VStack(spacing: 0) {
                row("gearshape.fill", .secondary, tr("Settings", "Réglages"),
                    tr("Language, menu bar, save, updates", "Langue, barre de menu, sauvegarde, mises à jour"), "", .settings)
                divider
                row("questionmark.circle.fill", .secondary, tr("How it works", "Comment ça marche"),
                    tr("Every word of the game, explained", "Tous les mots du jeu, expliqués"), "", .help)
                divider
                Button { NSApp.terminate(nil) } label: {
                    KitRow(title: tr("Quit HeroTokenBar", "Quitter HeroTokenBar"),
                           detail: tr("It counts your tokens again when you open it", "Elle recompte tes tokens quand tu la rouvres")) {
                        KitIcon(symbol: "power", color: .secondary, size: 34)
                    } trail: { EmptyView() }
                    .padding(.horizontal, Kit.padding).padding(.vertical, 9)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .kitCard(padding: 0)
        }
    }

    // MARK: The painting

    private var painting: some View {
        let looks = Dictionary(uniqueKeysWithValues: Building.allCases.map { ($0, CitadelSpot.look($0, account)) })
        let bright = Set(Building.allCases.filter { CitadelSpot.of($0).isBusy(account) })
        let scale = CitadelPage.scale, shape = RoundedRectangle(cornerRadius: Kit.radius, style: .continuous)
        // Only the buildings seen in the window can be touched: the others would lie over the rows below.
        let seen = Town.order.filter { building in
            let rect = Town.shape(building, look: looks[building] ?? 0)
            return rect.midY > CitadelPage.top + 24 && rect.midY < CitadelPage.top + CitadelPage.window - 24
        }
        return ZStack(alignment: .topLeading) {
            CitadelPainting(looks: looks, bright: bright, frozen: frozen)
            ForEach(seen, id: \.self) { building in touch(building, Town.shape(building, look: looks[building] ?? 0)) }
        }
        .frame(width: CitadelPainting.size.width, height: CitadelPainting.size.height, alignment: .topLeading)
        .scaleEffect(scale, anchor: .topLeading)
        .frame(width: CitadelPage.width, height: CitadelPainting.size.height * scale, alignment: .topLeading)
        .offset(y: -CitadelPage.top * scale)
        .frame(width: CitadelPage.width, height: CitadelPage.window * scale, alignment: .topLeading)
        .clipShape(shape)
        .contentShape(shape)
        .overlay(shape.strokeBorder(Kit.hairline))
    }

    private func touch(_ building: Building, _ shape: CGRect) -> some View {
        Button { CitadelSpot.of(building).go(navigator) } label: { Color.clear.contentShape(Rectangle()) }
            .buttonStyle(.plain).frame(width: max(60, shape.width), height: max(50, shape.height)).position(x: shape.midX, y: shape.midY)
            .help(CitadelSpot.of(building).title).accessibilityHidden(true)
    }

    // MARK: The places

    private var places: some View {
        let quests = account.quests.quests, tally = account.tally
        let daily = quests.filter { $0.span == .day }, dailyDone = daily.filter { $0.claimed || $0.isDone(tally) }.count
        // As the quests page counts: the quests won and the day's chests opened, not yet taken.
        let waiting = quests.filter { !$0.claimed && $0.isDone(tally) }.count + [3, 5].filter { dailyDone >= $0 && !account.quests.chests.contains($0) }.count
        let offers = account.market.offers, left = offers.filter { !$0.bought }.count
        let worn = account.pieces.filter { $0.wornBy != nil }.count, best = account.pieces.map(\.level).max() ?? 0
        let built = account.hall.values.reduce(0, +), most = Hall.stats.count * Affinity.allCases.count * Hall.maxLevel
        let done = Set(account.missions), finished = Missions.all.filter { done.contains($0.id) }.count
        return VStack(alignment: .leading, spacing: 8) {
            KitSection(text: tr("Places", "Lieux"))
            VStack(spacing: 0) {
                row("building.columns.fill", Kit.rarity(.epic), Topic.hall.title,
                    tr("Raises a stat of every hero of an affinity", "Monte une stat de tous les héros d'une affinité"),
                    tr("\(built) level\(built == 1 ? "" : "s")", "\(built) niveau\(built > 1 ? "x" : "")"), .hall)
                divider
                row("cart.fill", Kit.gold, Topic.market.title,
                    tr("Left today, new ones in \(Numbers.duration(MarketPage.renewal(store.now)))", "Restantes, nouvelles dans \(Numbers.duration(MarketPage.renewal(store.now)))"),
                    tr("\(left) offer\(left == 1 ? "" : "s")", "\(left) offre\(left > 1 ? "s" : "")"), .market)
                divider
                row("archivebox.fill", Kit.action, tr("The vault", "Le coffre"),
                    tr("\(worn) worn · best +\(best)", "\(worn) portées · meilleure +\(best)"),
                    tr("\(account.pieces.count) piece\(account.pieces.count == 1 ? "" : "s")", "\(account.pieces.count) pièce\(account.pieces.count > 1 ? "s" : "")"), .gear)
                divider
                row("checklist", Kit.better, Topic.quests.title,
                    waiting > 0 ? tr("\(waiting) to claim", "\(waiting) à récupérer") : tr("Of the day, the week and the month", "Du jour, de la semaine et du mois"),
                    tr("\(dailyDone)/\(daily.count) today", "\(dailyDone)/\(daily.count) du jour"), .quests)
                divider
                row("list.number", Kit.better, Topic.missions.title, tr("Long goals, each done once", "Des objectifs au long cours"), tr("\(finished)/\(Missions.all.count) done", "\(finished)/\(Missions.all.count) faites"), .missions)
                divider
                row("calendar.badge.clock", Kit.gold, Topic.event.title, account.event.theme.name.text, tr("\(Numbers.short(account.event.points)) points", "\(Numbers.short(account.event.points)) points"), .event)
            }
            .kitCard(padding: 0)
        }
    }

    private var divider: some View { Divider().opacity(0.5).padding(.leading, 56).padding(.trailing, Kit.padding) }

    private func row(_ symbol: String, _ color: Color, _ title: String, _ detail: String, _ figure: String, _ page: Page) -> some View {
        Button { navigator.open(page) } label: {
            KitRow(title: title, detail: detail) {
                KitIcon(symbol: symbol, color: color, size: 34)
            } trail: {
                if !figure.isEmpty { Text(figure).font(Kit.figure(15)).lineLimit(1).fixedSize() }
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, Kit.padding).padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// What a building of the citadel is for.
enum CitadelSpot: Hashable {
    case forge, vault, market, hall, arena

    static let all: [CitadelSpot] = [.forge, .vault, .market, .hall, .arena]

    static func of(_ building: Building) -> CitadelSpot {
        switch building {
        case .forge: .forge
        case .vault: .vault
        case .tavern: .market
        case .watchtower: .arena
        case .chapel, .infirmary, .library, .reliquary: .hall
        }
    }

    /// The stats each hall building raises.
    static func stats(_ building: Building) -> [Stat] {
        switch building {
        case .infirmary: [.health]
        case .chapel: [.defense, .resistance]
        case .library: [.accuracy]
        case .reliquary: [.attack, .critDamage]
        default: []
        }
    }

    var symbol: String {
        switch self {
        case .forge: "hammer.fill"
        case .vault: "archivebox.fill"
        case .market: "cart.fill"
        case .hall: "building.columns.fill"
        case .arena: "trophy.fill"
        }
    }

    /// The painted place behind its tile.
    var scene: String {
        switch self {
        case .forge: Place.forge.scene
        case .vault: Place.vaults.scene
        case .market: Place.hoard.scene
        case .hall: Place.catacombs.scene
        case .arena: Place.court.scene
        }
    }

    var title: String {
        switch self {
        case .forge: tr("Forge", "Forge")
        case .vault: tr("Vault", "Coffre")
        case .market: tr("Market", "Marché")
        case .hall: tr("Hall", "Hall")
        case .arena: tr("Arena", "Arène")
        }
    }

    var what: String {
        switch self {
        case .forge: tr("Upgrades gear with gold, up to +16.", "Améliore l'équipement avec de l'or, jusqu'à +16.")
        case .vault: tr("Every piece of gear, worn or free: sort, equip, sell.", "Toutes les pièces d'équipement, portées ou libres : trier, équiper, vendre.")
        case .market: tr("Six offers a day, for gold or crystals.", "Six offres par jour, contre de l'or ou des cristaux.")
        case .hall: tr("Medals from the Arena raise a stat of every hero of an affinity, for good.", "Les médailles de l'Arène montent pour toujours une stat de tous les héros d'une affinité.")
        case .arena: tr("Fights against other guilds: medals for the hall.", "Des combats contre d'autres guildes : des médailles pour le hall.")
        }
    }

    /// Its name over the painting.
    func name(_ building: Building) -> String {
        switch building {
        case .forge: tr("Forge", "Forge")
        case .vault: tr("Vault", "Coffre")
        case .tavern: tr("Market", "Marché")
        case .watchtower: tr("Arena", "Arène")
        case .chapel: tr("Chapel", "Chapelle")
        case .infirmary: tr("Infirmary", "Infirmerie")
        case .library: tr("Library", "Bibliothèque")
        case .reliquary: tr("Reliquary", "Reliquaire")
        }
    }

    /// A word under the name: what it raises or what waits there.
    @MainActor
    func tag(_ building: Building) -> String {
        switch self {
        case .hall: CitadelSpot.stats(building).map(\.name.text).joined(separator: " · ")
        case .forge: tr("upgrades", "améliorations")
        case .vault: tr("gear", "équipement")
        case .market: tr("offers", "offres")
        case .arena: tr("medals", "médailles")
        }
    }

    @MainActor
    func go(_ navigator: Navigator) {
        switch self {
        case .forge, .vault: navigator.open(.gear)
        case .market: navigator.open(.market)
        case .hall: navigator.open(.hall)
        case .arena: navigator.go(.places, .arena)
        }
    }

    /// Open to the player: the arena waits for the campaign's tenth stage.
    func isOpen(_ account: Account) -> Bool { self != .arena || account.campaign.count >= 10 }

    /// Something can be done there now.
    func isBusy(_ account: Account) -> Bool {
        let gold = account.wallet[.gold]
        switch self {
        case .forge:
            return account.pieces.contains { $0.wornBy != nil && $0.level < GearRules.maxLevel && GearRules.upgradeCost(from: $0.level, stars: $0.stars, rarity: $0.rarity) <= gold }
        case .vault:
            return false
        case .market:
            return account.market.offers.contains { offer in !offer.bought && Item(id: offer.currency).map { account.wallet.has($0, offer.price) } == true }
        case .hall:
            return Hall.stats.contains { stat in Affinity.allCases.contains { affinity in
                let level = account.hall["\(affinity.rawValue).\(stat.rawValue)"] ?? 0, cost = Hall.cost(level: level)
                return level < Hall.maxLevel && account.wallet.has(.medals, cost.medals) && account.wallet.has(.gold, cost.gold)
            } }
        case .arena:
            return account.wallet[.key(.arena)] >= 1 && account.campaign.count >= 10
        }
    }

    /// Where it stands, in a number or two.
    @MainActor
    func short(_ account: Account) -> String {
        switch self {
        case .forge:
            return tr("best +\(account.pieces.map(\.level).max() ?? 0)", "meilleure +\(account.pieces.map(\.level).max() ?? 0)")
        case .vault:
            return tr("\(account.pieces.count) pieces", "\(account.pieces.count) pièces")
        case .market:
            return tr("\(account.market.offers.filter { !$0.bought }.count)/\(account.market.offers.count) offers", "\(account.market.offers.filter { !$0.bought }.count)/\(account.market.offers.count) offres")
        case .hall:
            return "\(account.hall.values.reduce(0, +))/\(Hall.stats.count * Affinity.allCases.count * Hall.maxLevel)"
        case .arena:
            guard isOpen(account) else { return tr("stage 10", "étape 10") }
            return tr("rating \(Numbers.full(Int(account.arena.rating)))", "cote \(Numbers.full(Int(account.arena.rating)))")
        }
    }
}

extension CitadelSpot {
    /// Each building of the painting grows in three steps with what is done there.
    static func look(_ building: Building, _ account: Account) -> Int {
        let done: Double, steps: [Double]
        switch of(building) {
        case .forge: done = account.tally["upgrades"] ?? 0; steps = [1, 40, 200]
        case .vault: done = Double(account.pieces.count); steps = [1, 40, 120]
        case .market: done = (account.tally["sold"] ?? 0) + Double(account.market.offers.filter(\.bought).count); steps = [0, 30, 150]
        case .arena: done = Double(account.arena.wins); steps = [1, 20, 100]
        case .hall:
            done = Double(stats(building).reduce(0) { sum, stat in sum + Affinity.allCases.reduce(0) { $0 + (account.hall["\($1.rawValue).\(stat.rawValue)"] ?? 0) } })
            steps = [1, Double(6 * stats(building).count), Double(18 * stats(building).count)]
        }
        return steps.filter { done >= $0 }.count
    }
}
