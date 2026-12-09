import SwiftUI

/// Everything under the menu bar.
struct PanelView: View {
    let store: GameStore
    let meter: TokenMeter
    var limits = LimitKeeper()
    let stage: StageModel
    let navigator: Navigator
    let settings: AppSettings
    var updater = Updater()
    var frozen: Date?

    static let size = CGSize(width: 440, height: 720)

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
        .environment(\.frozen, frozen)
        .id(settings.language)
    }

    /// The page is given the panel, not asked for its size: whatever it holds, the tabs stay where they are.
    private var game: some View {
        Color.clear
            .overlay(alignment: .top) { page.frame(width: PanelView.size.width, height: PanelView.size.height, alignment: .top).clipped() }
            .overlay(alignment: .bottom) { TabBar(store: store) }
            .overlay { if let topic = navigator.topic { TopicSheet(topic: topic, store: store) { navigator.topic = nil }.transition(.opacity) } }
            .overlay {
                if let called = store.greeting { Ceremony(called: called, left: store.isReplaying ? 0 : store.guild.calls.unseen.count - 1, frozen: frozen, next: { store.greet() }, skip: { store.greetAll() }).id("\(called.id) \(called.figure)").transition(.opacity) }
            }
            .overlay {
                // Once the fight has been watched, not before.
                if store.greeting == nil, stage.isIdle, let count = store.conquest {
                    ConquestView(store: store, count: count, frozen: frozen) { toMap in
                        store.honor()
                        if toMap { navigator.go(.descent, .map) }
                    }
                    .id(count).transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.2), value: navigator.topic)
            .animation(.easeOut(duration: 0.35), value: store.conquest)
            .animation(.easeOut(duration: 0.25), value: store.greeting?.id)
    }

    @ViewBuilder private var page: some View {
        switch navigator.path.last {
        case .hero(let id): HeroPage(store: store, id: id)
        case .map: MapPage(store: store)
        case .items: ItemsPage(store: store)
        case .item(let id): ItemPage(store: store, id: id)
        case .relics: RelicsPage(store: store)
        case .blessing: BlessingPage(store: store)
        case .path: PathPage(store: store)
        case .effects: EffectsPage(store: store)
        case .help: HelpPage()
        case .bestiary(let biome): BestiaryPage(store: store, biome: biome)
        case .creature(let id): CreaturePage(store: store, id: id)
        case .tokens: TokensPage(store: store, meter: meter, limits: limits, settings: settings)
        case .journal: JournalPage(store: store, stage: stage)
        case .sky: SkyPage(store: store)
        case .newAge: NewAgePage(store: store)
        case .accounts: AccountsPage(limits: limits, settings: settings, meter: meter)
        case .settings: SettingsPage(store: store, settings: settings, updater: updater, limits: limits)
        case .news: NewsPage(settings: settings)
        case .odds: OddsPage(store: store)
        case .wish: WishPage(store: store)
        case nil:
            switch navigator.tab {
            case .descent: DescentPage(store: store, stage: stage, settings: settings, meter: meter, limits: limits, updater: updater)
            case .team: TeamPage(store: store)
            case .call: CallPage(store: store)
            case .collection: CollectionPage(store: store)
            case .guild: GuildPage(store: store)
            }
        }
    }
}

extension EnvironmentValues {
    /// A fixed moment, for pictures.
    @Entry var frozen: Date?
}

/// The five places, on glass. The lantern in the middle, lit when someone can be called.
struct TabBar: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator

    static let height: CGFloat = 70

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(Tab.allCases, id: \.self) { tab in
                Button { navigator.go(tab) } label: { if tab == .call { lantern } else { item(tab) } }
                    .buttonStyle(.plain).accessibilityAddTraits(navigator.tab == tab ? .isSelected : [])
            }
        }
        .padding(.horizontal, 10).padding(.bottom, 8)
        .frame(height: TabBar.height, alignment: .bottom)
        .background(alignment: .bottom) {
            LinearGradient(stops: [.init(color: Ink.cave.opacity(0), location: 0), .init(color: Ink.cave.opacity(0.97), location: 0.36), .init(color: Ink.cave, location: 0.5)], startPoint: .top, endPoint: .bottom)
                .frame(height: TabBar.height + 26).allowsHitTesting(false)
        }
    }

    private func item(_ tab: Tab) -> some View {
        let isOn = navigator.tab == tab, badge = badge(tab)
        return VStack(spacing: 3) {
            Image(systemName: tab.symbol).font(.system(size: 17, weight: .medium)).frame(height: 22)
                .overlay(alignment: .topTrailing) {
                    if badge > 0 { Text("\(badge)").font(Letters.tiny).foregroundStyle(Ink.pit).padding(.horizontal, 4).frame(minWidth: 14).frame(height: 14).background(Ink.lantern, in: Capsule()).offset(x: 12, y: -5) }
                }
            Text(tab.name).font(Letters.figure(13))
        }
        .foregroundStyle(isOn ? Ink.bone : Ink.dust)
        .frame(maxWidth: .infinity).frame(height: 46)
        .contentShape(Rectangle())
    }

    private var lantern: some View {
        let flames = store.guild.flameTotal + store.guild.calls.unseen.count, isLit = flames > 0
        return VStack(spacing: 2) {
            ZStack {
                Circle().fill(isLit ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFFE9BD), Ink.lantern], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Color(hex: 0x262B3A)))
                    .frame(width: 46, height: 46).shadow(color: isLit ? Ink.lantern.opacity(0.75) : .clear, radius: 12)
                Image(systemName: "flame.fill").font(.system(size: 21)).foregroundStyle(isLit ? Ink.pit : Ink.dust)
            }
            .overlay(alignment: .topTrailing) {
                if isLit { Text("\(flames)").font(Letters.tiny).foregroundStyle(Ink.pit).padding(.horizontal, 4).frame(minWidth: 15).frame(height: 15).background(Ink.bone, in: Capsule()).offset(x: 4, y: -2) }
            }
            Text(Tab.call.name).font(Letters.figure(13)).foregroundStyle(navigator.tab == .call ? Ink.bone : Ink.dust)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    /// All that waits is listed on the first tab: one place to look at. The lantern counts its own flames.
    private func badge(_ tab: Tab) -> Int { tab == .descent ? Decision.open(store.guild).filter(\.isWaiting).count : 0 }
}

/// A page's frame: a painted light at the top, its title, the way back, and room to scroll.
struct PageFrame<Content: View>: View {
    let title: String
    var scene: String?
    var hasBack = true
    /// What the page is for, in a sentence.
    var purpose: String?
    var topic: Topic?
    var trailing: AnyView?
    @ViewBuilder let content: Content
    @Environment(Navigator.self) private var navigator

    var body: some View {
        ZStack(alignment: .top) {
            if let scene {
                Scene(scene).frame(height: 230).blur(radius: 3).opacity(0.5)
                    .mask(LinearGradient(colors: [.black, .black.opacity(0.5), .clear], startPoint: .top, endPoint: .bottom)).allowsHitTesting(false)
            }
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    if hasBack { RoundButton(symbol: "chevron.left", label: tr("Back", "Retour")) { navigator.back() }.keyboardShortcut(.cancelAction) }
                    Text(title).font(Letters.title(27)).lineLimit(1).minimumScaleFactor(0.6).accessibilityAddTraits(.isHeader)
                    if let topic { InfoButton(topic).padding(.leading, -4) }
                    Spacer(minLength: 4)
                    trailing
                }
                .padding(.horizontal, 16)
                .frame(height: 58)
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 12) {
                        if let purpose { Text(purpose).font(.system(size: 13)).foregroundStyle(Ink.bone.opacity(0.8)).lineSpacing(1.5).fixedSize(horizontal: false, vertical: true) }
                        content
                    }
                    .frame(width: PanelView.size.width - 32, alignment: .leading)
                    .padding(.horizontal, 16).padding(.top, 2).padding(.bottom, TabBar.height + 24)
                }
                .scrollIndicators(.never)
            }
        }
    }
}
