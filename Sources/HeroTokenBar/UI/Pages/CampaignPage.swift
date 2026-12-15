import HeroRules
import SwiftUI

/// The difficulty last chosen on the campaign's page, for the chapter opened from it.
@MainActor
enum CampaignChoice {
    static var difficulty: Difficulty?

    /// A difficulty opens when the one before has its last stage won.
    static func isOpen(_ difficulty: Difficulty, _ account: Account) -> Bool { StageID(1, 1, difficulty) <= account.frontier }

    static func stars(chapter: Int, _ difficulty: Difficulty, _ account: Account) -> Int {
        (1...Campaign.stages).reduce(0) { $0 + (account.campaign[StageID(chapter, $1, difficulty).order] ?? 0) }
    }

    /// Stages won in a chapter at a difficulty.
    static func won(chapter: Int, _ difficulty: Difficulty, _ account: Account) -> Int {
        (1...Campaign.stages).filter { account.campaign[StageID(chapter, $0, difficulty).order] != nil }.count
    }

    /// "Hard opens when Normal 12-7 is won."
    static func lockLine(_ d: Difficulty) -> String {
        guard let before = Difficulty(rawValue: d.rawValue - 1) else { return d.name.text }
        let last = StageID(Campaign.chapters, Campaign.stages, before).number
        return tr("\(d.name.en) opens after chapter \(last)", "L'\(PlaceWords.lower(d)) s'ouvre après le chapitre \(last)")
    }

    /// What a win of a stage gives for sure, and what it may give: experience, gold, a chance of gear and of a spirit.
    static func sure(_ id: StageID) -> Loot {
        var dice = Dice(1)
        var loot = Campaign.reward(id, dice: &dice, nextID: { "" })
        loot.pieces = []
        loot.items = loot.items.filter { $0.key == Item.gold.id }
        return loot
    }
}

/// The campaign: where the team stands, its wall if it holds, its team, the twelve chapters at a difficulty, what the next
/// stage gives, the last battles.
struct CampaignPage: View {
    let store: AccountStore
    @State private var difficulty: Difficulty
    @Environment(Navigator.self) private var navigator

    init(store: AccountStore) {
        self.store = store
        _difficulty = State(initialValue: CampaignChoice.difficulty ?? store.account.frontier.difficulty)
    }

    private var account: Account { store.account }

    var body: some View {
        let frontier = account.frontier
        PageFrame(title: Topic.campaign.title,
                  purpose: tr("One road of \(Campaign.places.count) chapters in six acts, seven stages each. The steward pushes on or replays as your programme says.",
                              "Douze chapitres de sept étapes. L'intendant avance ou rejoue selon ton programme."),
                  topic: .campaign) {
            head
            ModeWall(store: store, key: "campaign")
            ModeTeam(store: store, venue: .campaign(frontier))
            chapters
            CampaignDrops(id: frontier)
            ModeBattles(store: store, keys: ["campaign"])
        }
    }

    private var head: some View {
        let play = store.play(), line = PlaceLine.campaign(store, play), frontier = account.frontier
        let won = StageID.all.filter { $0.difficulty == frontier.difficulty && account.campaign[$0.order] != nil }.count, all = Campaign.chapters * Campaign.stages
        return VenueHead(place: line.place, state: line.state, line: line.headLine, value: line.value, unit: line.unit,
                         progress: (Double(won) / Double(all), tr("\(won) of \(all) stages won in \(PlaceWords.lower(frontier.difficulty))", "\(won) étapes gagnées sur \(all) dans l'\(PlaceWords.lower(frontier.difficulty))"))) {
            ModeSteward(store: store, venue: .campaign(frontier))
        }
    }

    // MARK: The chapters

    private var chapters: some View {
        let stars = (1...Campaign.chapters).reduce(0) { $0 + CampaignChoice.stars(chapter: $1, difficulty, account) }, all = Campaign.chapters * Campaign.stages * 3
        let shut = Difficulty.allCases.first { !CampaignChoice.isOpen($0, account) }
        return VStack(alignment: .leading, spacing: 10) {
            KitSection(text: tr("Chapters", "Chapitres"), trailing: tr("\(stars) of \(all) stars", "\(stars) étoiles sur \(all)"))
            ModeTabs(options: Difficulty.allCases.map { ($0, $0.name.text, CampaignChoice.isOpen($0, account)) },
                     selection: Binding { difficulty } set: { difficulty = $0; CampaignChoice.difficulty = $0 },
                     tip: { CampaignChoice.isOpen($0, account) ? $0.name.text : CampaignChoice.lockLine($0) })
            if let shut {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Image(systemName: "lock.fill").font(.system(size: 8.5)).foregroundStyle(.tertiary)
                    Text(CampaignChoice.lockLine(shut)).font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(spacing: 8) {
                ForEach(1...Campaign.chapters, id: \.self) { chapter($0) }
            }
        }
        .kitCard()
    }

    private func chapter(_ n: Int) -> some View {
        let first = StageID(n, 1, difficulty), frontier = account.frontier, road = first.number
        let isOpen = first <= frontier
        let isHere = frontier.chapter == n && frontier.difficulty == difficulty && account.campaign[frontier.order] == nil
        let stars = CampaignChoice.stars(chapter: n, difficulty, account), won = CampaignChoice.won(chapter: n, difficulty, account)
        let isDone = won == Campaign.stages
        return Button { CampaignChoice.difficulty = difficulty; navigator.open(.chapter(road)) } label: {
            HStack(spacing: 10) {
                Scene(Place.of(chapter: road).scene).frame(width: 52, height: 38).clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .opacity(isOpen ? 1 : 0.35)
                VStack(alignment: .leading, spacing: 2) {
                    Text(Campaign.place(first).name.text).font(Kit.strong).foregroundStyle(isOpen ? Color.primary : Color.secondary).lineLimit(1)
                    if isOpen {
                        Text("\(tr("Chapter \(road)", "Chapitre \(road)")) · \(Image(systemName: "star.fill")) \(stars)/\(Campaign.stages * 3)").font(Kit.small).foregroundStyle(.secondary).lineLimit(1)
                    } else {
                        Text("\(Image(systemName: "lock.fill")) \(tr("Chapter \(road), after chapter \(road - 1)", "Chapitre \(road), après le chapitre \(road - 1)"))").font(Kit.small).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Spacer(minLength: 6)
                if isHere {
                    Text(frontier.label).font(Kit.figure(12.5)).foregroundStyle(.white).padding(.horizontal, 8).frame(height: 22).background(Capsule().fill(Kit.action)).fixedSize()
                        .help(tr("The next stage", "La prochaine étape"))
                } else if isDone {
                    HStack(spacing: 3) { Image(systemName: "checkmark").font(.system(size: 9, weight: .heavy)); Text(tr("won", "gagné")).font(Kit.small) }
                        .foregroundStyle(Kit.better).fixedSize()
                }
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isOpen)
        .accessibilityLabel(tr("Chapter \(road), \(Campaign.place(first).name.en)", "Chapitre \(road), \(Campaign.place(first).name.fr)"))
    }
}

/// What a stage gives: each win (experience, gold, a chance of gear and of a spirit), and the first win.
struct CampaignDrops: View {
    let id: StageID

    var body: some View {
        let sure = CampaignChoice.sure(id), first = Campaign.firstReward(id)
        let firsts = first.items.compactMap { key, amount in Item(id: key).map { ($0, amount) } }.sorted { $0.0.id < $1.0.id }
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 4) {
                KitSection(text: tr("Drops at \(id.label)", "Butin en \(id.label)"))
                InfoButton(.campaign)
            }
            ModeDropLine(label: tr("Each win", "Chaque victoire")) {
                ModeCell(label: "×" + Numbers.short(sure.xp), tip: tr("Experience for each hero", "Expérience pour chaque héros")) { Text("XP").font(Kit.figure(14)).foregroundStyle(Kit.better) }
                ModeCell(label: "×" + Numbers.short(sure.items[Item.gold.id] ?? 0), tip: Item.gold.name.text) { ItemIcon(item: .gold, size: 22) }
                ModeCell(label: tr("gear", "pièce"), tip: tr("A piece of gear, about one win in four", "Une pièce d'équipement, environ une victoire sur quatre")) {
                    Image(systemName: Slot.weapon.symbol).font(.system(size: 18, weight: .semibold)).foregroundStyle(.secondary)
                }
                ModeCell(label: tr("spirit", "esprit"), tip: tr("Now and then, a spirit to rank a hero up", "De temps en temps, un esprit pour monter un héros")) {
                    ItemIcon(item: .spirit(stars: 1), size: 22)
                }
            }
            ModeDropLine(label: tr("First win", "Première victoire")) {
                ForEach(firsts, id: \.0.id) { item, amount in
                    ModeCell(label: "×" + Numbers.short(amount), tip: item.name.text) { ItemIcon(item: item, size: 22) }
                }
            }
        }
        .kitCard()
    }
}
