import HeroRules
import SwiftUI

/// Home, as Tokedex opens: the day's tokens first, kept low; the expedition with the team where it is; what happened while
/// the player worked; what waits for the player, a wall first. Nothing to fight: the game plays by itself.
struct HomePage: View {
    let store: AccountStore
    let stage: StageModel
    let settings: AppSettings
    let meter: TokenMeter
    let limits: LimitKeeper
    let updater: Updater

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: Kit.gap) {
                TokenCard(store: store, meter: meter, limits: limits, settings: settings)
                UpdateCard(updater: updater)
                if NewsCard.isDue(settings) { NewsCard(settings: settings) }
                if !settings.knowsTheRopes {
                    HomeWelcome {
                        settings.newsRead = Changelog.all[0].version
                        settings.knowsTheRopes = true
                    }
                }
                ExpeditionCard(store: store, stage: stage)
                ReportBlock(store: store)
                ForYouBlock(store: store)
            }
            .frame(width: PanelView.size.width - 24, alignment: .leading)
            .padding(.horizontal, 12).padding(.top, 2).padding(.bottom, 16)
        }
        .scrollIndicators(.never)
    }
}

/// The team where it is: the live scene, the chapter's path (won stages, the one ahead, the one that holds), and what comes next.
struct ExpeditionCard: View {
    let store: AccountStore
    let stage: StageModel
    @Environment(\.frozen) private var frozen
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let account = store.account, next = account.frontier, held = account.walls["campaign"]?.isHeld == true
        let tone = held ? Kit.worse : stage.isMoving ? Kit.better : Color.secondary
        Button { navigator.go(.places, .chapter(next.number)) } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Circle().fill(tone).frame(width: 7, height: 7)
                    Text((held ? tr("Held at \(next.label)", "Bloquée en \(next.label)") : stage.isMoving ? tr("On the move", "En route") : tr("Waiting for your tokens", "Attend tes tokens")).uppercased())
                        .font(Kit.caps).kerning(0.6).foregroundStyle(tone).lineLimit(1)
                    Spacer(minLength: 6)
                    // The path below, in words too: which stage of seven, on which chapter of the road.
                    Text(tr("\(next.difficulty.name.en) · chapter \(next.number) · stage \(next.stage)/\(Campaign.stages)",
                            "\(next.difficulty.name.fr) · chapitre \(next.number) · étape \(next.stage)/\(Campaign.stages)"))
                        .font(Kit.small).foregroundStyle(.secondary).lineLimit(1)
                }
                StageView(store: store, model: stage, frozen: frozen).frame(width: ExpeditionCard.stageWidth, height: 150)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                HStack(spacing: 4) {
                    ForEach(1...Campaign.stages, id: \.self) { s in
                        Capsule().fill(s < next.stage ? Kit.action : s == next.stage ? (held ? Kit.worse : Color.white.opacity(0.4)) : Color.white.opacity(0.12)).frame(height: 5)
                    }
                }
                .accessibilityElement().accessibilityLabel(tr("Stage \(next.stage) of \(Campaign.stages)", "Étape \(next.stage) sur \(Campaign.stages)"))
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Campaign.place(next).name.text).font(Kit.title(15)).lineLimit(1)
                    Spacer(minLength: 6)
                    Text(held ? tr("replays \(farmed(next)) meanwhile", "rejoue \(farmed(next)) en attendant")
                              : store.tokensToNextBattle <= 0 ? tr("next battle any moment", "prochain combat d'un instant à l'autre")
                              : tr("next in \(Numbers.short(store.tokensToNextBattle)) tokens", "suite dans \(Numbers.short(store.tokensToNextBattle)) tokens"))
                        .font(Kit.small).foregroundStyle(.secondary).lineLimit(1).fixedSize()
                }
            }
            .kitTinted(Place.of(chapter: next.number).light)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The card's inside, the page's width less its margins.
    static let stageWidth = PanelView.size.width - 24 - 2 * Kit.padding

    private func farmed(_ next: StageID) -> String { "\(next.number)-\(max(1, next.stage - 1))" }
}

/// What waits for the player: the walls first (with the team that passes them), then shards and fusions. When nothing
/// waits, a line says so.
struct ForYouBlock: View {
    let store: AccountStore
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let walls = Array(store.held.prefix(3)), decisions = Decision.open(store)
        let shards = decisions.compactMap { if case .shards(let kind, let n) = $0 { (kind, n) } else { nil } }
        let others = decisions.filter { if case .shards = $0 { false } else { true } }
        VStack(alignment: .leading, spacing: 10) {
            KitSection(text: tr("For you", "Pour toi"))
            if walls.isEmpty && decisions.isEmpty {
                Text(tr("Nothing waits for you: the steward sees to everything.", "Rien ne t'attend : l'intendant s'occupe de tout."))
                    .font(Kit.small).foregroundStyle(.secondary)
            }
            ForEach(walls, id: \.key) { wall in
                WallRow(store: store, wall: wall)
                Divider().opacity(0.5)
            }
            if !shards.isEmpty {
                Button { navigator.go(.summon) } label: {
                    KitRow(title: tr("\(shards.reduce(0) { $0 + $1.1 }) shards to open", "\(shards.reduce(0) { $0 + $1.1 }) éclats à ouvrir"),
                           detail: shards.map { "\($0.1) \(ForYouBlock.short($0.0, $0.1))" }.joined(separator: " · ")) {
                        KitIcon(symbol: "sparkles", color: Kit.rarity(.epic))
                    } trail: { Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary) }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            ForEach(others) { decision in
                Button { decision.go(navigator) } label: {
                    KitRow(title: decision.title(store), detail: nil) {
                        KitIcon(symbol: decision.symbol)
                    } trail: { Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary) }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .kitCard()
    }
}

extension ForYouBlock {
    /// A shard's kind in one word, agreed with its count: "3 anciens", "1 sacré", "2 quartz".
    static func short(_ kind: ShardKind, _ n: Int) -> String {
        let many = n > 1
        return switch kind {
        case .common: "quartz"
        case .ancient: tr("ancient", many ? "anciens" : "ancien")
        case .void: tr("void", "néant")
        case .sacred: tr("sacred", many ? "sacrés" : "sacré")
        case .primal: tr("primal", many ? "primordiaux" : "primordial")
        }
    }
}

/// For a new player: the game in three steps, and the way to the first summon.
struct HomeWelcome: View {
    let dismiss: () -> Void
    @Environment(Navigator.self) private var navigator

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Text(tr("Welcome!", "Bienvenue !")).font(Kit.title(17))
                InfoButton(.steward)
                Spacer(minLength: 4)
                Button(action: dismiss) { Image(systemName: "xmark").font(.system(size: 11, weight: .bold)) }.buttonStyle(.stone(.quiet)).help(tr("Got it", "Compris"))
            }
            HStack(alignment: .top, spacing: 8) {
                step("bolt.fill", tr("You code: your tokens are energy", "Tu codes : tes tokens font l'énergie"))
                step("figure.fencing", tr("Your heroes fight by themselves", "Tes héros combattent seuls"))
                step("hand.tap.fill", tr("You decide what matters", "Tu décides de l'essentiel"))
            }
            Button { dismiss(); navigator.go(.summon) } label: { Label(tr("Summon a hero", "Invoquer un héros"), systemImage: "sparkles") }
                .buttonStyle(.stone(.main, wide: true))
        }
        .kitCard()
    }

    private func step(_ symbol: String, _ words: String) -> some View {
        VStack(spacing: 6) {
            KitIcon(symbol: symbol, size: 34)
            Text(words).font(Kit.small).multilineTextAlignment(.center).lineLimit(3).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

/// One battle in a line: a seal won or lost, where, the loot as icons, when.
struct HomeBattleRow: View {
    let battle: HomeBattle
    let store: AccountStore
    var watch: (() -> Void)?
    @Environment(Navigator.self) private var navigator

    var body: some View {
        HStack(spacing: 8) {
            Button { if let index = battle.index { navigator.open(.battle(index)) } } label: {
                HStack(spacing: 8) {
                    // The colossus never falls: a strike is neither won nor lost, its chest says how it went.
                    let struck = battle.key == "colossus"
                    Image(systemName: struck ? "shippingbox.fill" : battle.won ? "checkmark.seal.fill" : "xmark.seal.fill").font(.system(size: 18))
                        .foregroundStyle(struck ? Color.secondary : battle.won ? Ink.tide : Ink.coal).frame(width: 26)
                        .help(struck ? tr("Struck", "Frappé") : battle.won ? tr("Won", "Gagné") : tr("Lost", "Perdu"))
                        .accessibilityLabel(struck ? tr("Struck", "Frappé") : battle.won ? tr("Won", "Gagné") : tr("Lost", "Perdu"))
                    Text(battle.sentence(store.account)).font(Kit.body).lineLimit(1).truncationMode(.tail).layoutPriority(1)
                    Spacer(minLength: 4)
                    if let loot = battle.fought?.loot, !loot.isEmpty { RewardIcons(loot: loot, size: 12, limit: 2) }
                    Text(HomeTime.ago(battle.entry.date, now: store.now)).font(Kit.small).foregroundStyle(.tertiary).lineLimit(1).fixedSize()
                    if battle.index != nil, watch == nil { Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundStyle(Ink.dust) }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.block)
            .disabled(battle.index == nil)
            if let watch, battle.index != nil {
                Button(action: watch) { Image(systemName: "play.fill").font(.system(size: 10)).foregroundStyle(.white).frame(width: 26, height: 26).background(Circle().fill(Kit.action)) }
                    .buttonStyle(.plain).help(tr("Watch again", "Revoir"))
            }
        }
        .padding(.horizontal, 10).frame(minHeight: 40)
        .help(battle.index == nil ? tr("Too old to be watched again", "Trop ancien pour être revu") : tr("See this battle", "Voir ce combat"))
    }
}

