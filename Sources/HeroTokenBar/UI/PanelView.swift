import HeroRules
import SwiftUI

/// Everything under the menu bar.
struct PanelView: View {
    let store: AccountStore
    let meter: TokenMeter
    var limits = LimitKeeper()
    let stage: StageModel
    let navigator: Navigator
    let settings: AppSettings
    var updater = Updater()
    var frozen: Date?

    /// The panel; pictures of whole pages make it taller (`SHOTS_TALL`), to see what lies below the fold.
    static let size = CGSize(width: 440, height: Tour.isTall ? 2400 : 720)

    var body: some View {
        Group {
            if store.isFounded { game } else { FoundingView(store: store, settings: settings, frozen: frozen) }
        }
        .frame(width: PanelView.size.width, height: PanelView.size.height)
        .background(Ink.cave)
        .foregroundStyle(Ink.bone)
        .font(Letters.body)
        .environment(\.colorScheme, .dark)
        .environment(navigator)
        .environment(store)
        .environment(\.frozen, frozen)
        .id(settings.language)
    }

    /// The page is given the panel, not asked for its size: whatever it holds, the tabs stay where they are.
    private var game: some View {
        VStack(spacing: 0) {
            KitTabs(badges: badges).padding(.horizontal, 12).padding(.top, 10).padding(.bottom, 6)
            page.frame(width: PanelView.size.width).frame(maxHeight: .infinity, alignment: .top).clipped()
        }
            .overlay { if let topic = navigator.topic { TopicSheet(topic: topic, store: store) { navigator.topic = nil }.transition(.opacity) } }
            .overlay {
                if let hero = store.arrivals.first {
                    Ceremony(hero: hero, left: store.arrivals.count - 1, frozen: frozen, next: { store.greet() }, skip: { store.greetAll() }).id(hero.id).transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.2), value: navigator.topic)
            .animation(.easeOut(duration: 0.25), value: store.arrivals.first?.id)
    }

    /// Shards on Summon; what waits for the player on Home.
    private var badges: [Tab: Int] {
        [.home: Decision.open(store).filter { if case .shards = $0 { false } else { true } }.count,
         .summon: ShardKind.allCases.reduce(0) { $0 + Int(store.account.wallet[.shard($1)]) }]
    }

    @ViewBuilder private var page: some View {
        switch navigator.path.last {
        case .hero(let id): HeroPage(store: store, id: id)
        case .index(let kind): IndexHeroPage(store: store, kind: kind)
        case .indexAll: IndexPage(store: store)
        case .team(let key): TeamPage(store: store, key: key)
        case .campaign: CampaignPage(store: store)
        case .chapter(let chapter): ChapterPage(store: store, chapter: chapter)
        case .dungeon(let dungeon): DungeonPage(store: store, dungeon: dungeon)
        case .colossus: ColossusPage(store: store)
        case .tower: TowerPage(store: store)
        case .trials: TrialsPage(store: store)
        case .trial(let faction): TrialPage(store: store, faction: faction)
        case .arena: ArenaPage(store: store)
        case .battle(let index): BattlePage(store: store, index: index)
        case .programme: ProgrammePage(store: store)
        case .gear: GearPage(store: store)
        case .piece(let id): PiecePage(store: store, id: id)
        case .hall: HallPage(store: store)
        case .market: MarketPage(store: store)
        case .quests: QuestsPage(store: store)
        case .missions: MissionsPage(store: store)
        case .event: EventPage(store: store)
        case .odds(let kind): OddsPage(store: store, kind: kind)
        case .fusion: FusionPage(store: store)
        case .journal: JournalPage(store: store, stage: stage)
        case .tokens: TokensPage(store: store, meter: meter, limits: limits, settings: settings)
        case .settings: SettingsPage(store: store, settings: settings, updater: updater, limits: limits)
        case .accounts: AccountsPage(limits: limits, settings: settings, meter: meter)
        case .news: NewsPage(settings: settings)
        case .help: HelpPage()
        case nil:
            switch navigator.tab {
            case .home: HomePage(store: store, stage: stage, settings: settings, meter: meter, limits: limits, updater: updater)
            case .heroes: HeroesPage(store: store)
            case .places: BattlesPage(store: store)
            case .summon: SummonPage(store: store)
            case .citadel: CitadelPage(store: store)
            }
        }
    }
}

extension EnvironmentValues {
    /// A fixed moment, for pictures.
    @Entry var frozen: Date?
}

struct PageFrame<Content: View>: View {
    let title: String
    var scene: String?
    var hasBack = true
    /// What the page is for, in a sentence: behind the title's "i", never in the way.
    var purpose: String?
    var topic: Topic?
    var trailing: AnyView?
    @ViewBuilder let content: Content
    @Environment(Navigator.self) private var navigator
    @State private var explains = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                if hasBack {
                    Button { navigator.back() } label: {
                        Image(systemName: "chevron.left").font(.system(size: 13, weight: .semibold)).frame(width: 28, height: 28)
                            .background(Circle().fill(Kit.card)).contentShape(Circle())
                    }
                    .buttonStyle(.plain).keyboardShortcut(.cancelAction).help(tr("Back", "Retour"))
                }
                Text(title).font(Kit.title(hasBack ? 17 : 20)).lineLimit(1).minimumScaleFactor(0.75).accessibilityAddTraits(.isHeader)
                if let topic { InfoButton(topic) } else if purpose != nil {
                    Button { explains.toggle() } label: { Image(systemName: "info.circle").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary).frame(width: 22, height: 22) }
                        .buttonStyle(.plain).help(purpose ?? "")
                }
                Spacer(minLength: 4)
                trailing
            }
            .padding(.horizontal, 12)
            .frame(height: 40)
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: Kit.gap) {
                    if explains, let purpose {
                        Text(purpose).font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).kitCard(padding: 10)
                    }
                    content
                }
                .frame(width: PanelView.size.width - 24, alignment: .leading)
                .padding(.horizontal, 12).padding(.top, 2).padding(.bottom, 16)
            }
            .scrollIndicators(.never)
        }
    }
}

/// The top of every page: the guild, the energy, the gold and the crystals, each touchable for what it is.
struct ResourceBar: View {
    @Environment(AccountStore.self) private var store: AccountStore?
    @Environment(Navigator.self) private var navigator

    var body: some View {
        HStack(spacing: 6) {
            if let store {
                HStack(spacing: 5) {
                    Image(systemName: "shield.lefthalf.filled").font(.system(size: 13, weight: .bold)).foregroundStyle(Ink.trim)
                    Text(store.account.name).font(Letters.figure(13)).foregroundStyle(Ink.bone).lineLimit(1)
                }
                .frame(maxWidth: 120, alignment: .leading)
                Spacer(minLength: 2)
                pill(symbol: "bolt.fill", color: Color(hex: 0x6FE0FF), value: store.account.energy, topic: .energy)
                pill(item: .gold, value: store.account.wallet[.gold], topic: .gold)
                pill(item: .crystals, value: store.account.wallet[.crystals], topic: .crystals)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(LinearGradient(colors: [Color(hex: 0x0A0D17), Color(hex: 0x141A2B)], startPoint: .top, endPoint: .bottom))
        .overlay(alignment: .bottom) { Rectangle().fill(Ink.trimDim).frame(height: 1) }
    }

    private func pill(symbol: String? = nil, color: Color = Ink.bone, item: Item? = nil, value: Double, topic: Topic) -> some View {
        Button { navigator.topic = topic } label: {
            HStack(spacing: 4) {
                if let item { ItemIcon(item: item, size: 14) } else if let symbol { Image(systemName: symbol).font(.system(size: 11, weight: .bold)).foregroundStyle(color) }
                Text(Numbers.short(value)).font(Letters.figure(14)).foregroundStyle(Ink.bone).monospacedDigit()
            }
            .padding(.horizontal, 8).frame(height: 22)
            .background(Capsule().fill(.black.opacity(0.5)))
            .overlay(Capsule().strokeBorder(Ink.trimDim, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .help(topic.title)
    }
}
