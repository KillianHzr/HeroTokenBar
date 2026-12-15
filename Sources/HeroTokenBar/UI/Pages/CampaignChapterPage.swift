import HeroRules
import SwiftUI

/// A chapter at the difficulty chosen on the campaign's page: where it stands, its wall if it holds here, the team, its seven
/// stages (won, next, locked), what the next one gives, the last battles here.
struct ChapterPage: View {
    let store: AccountStore
    let chapter: Int
    @State private var difficulty: Difficulty

    /// `number`: the chapter on the whole road (`StageID.number`), 1 to 72.
    init(store: AccountStore, chapter number: Int) {
        self.store = store
        let first = StageID.chapter(number)
        self.chapter = first.chapter
        _difficulty = State(initialValue: first.difficulty)
    }

    private var account: Account { store.account }
    private var road: Int { StageID(chapter, 1, difficulty).number }
    private var place: Place { Place.of(chapter: road) }
    /// The stage this chapter is at: the next one not won, else its last.
    private var next: StageID {
        (1...Campaign.stages).map { StageID(chapter, $0, difficulty) }.first { account.campaign[$0.order] == nil } ?? StageID(chapter, Campaign.stages, difficulty)
    }
    private var isHere: Bool { account.frontier.chapter == chapter && account.frontier.difficulty == difficulty && account.campaign[account.frontier.order] == nil }

    var body: some View {
        PageFrame(title: Campaign.place(StageID(chapter, 1, difficulty)).name.text,
                  purpose: tr("Chapter \(road) of \(Campaign.places.count), \(difficulty.name.en). Seven stages of three waves; a boss holds the seventh. The first win of a stage gives crystals.",
                              "Chapitre \(road) sur \(Campaign.places.count), \(PlaceWords.lower(difficulty)). Sept étapes de trois vagues\u{00A0}; un boss garde la septième. La première victoire d'une étape donne des cristaux."),
                  topic: .campaign) {
            head
            if isHere { ModeWall(store: store, key: "campaign") }
            ModeTeam(store: store, venue: .campaign(StageID(chapter, 1, difficulty)))
            stages
            CampaignDrops(id: next)
            ModeBattles(store: store, keys: ["campaign"]) { battle in
                if case .campaign(let id?) = HomeSpot.of(battle.key, fought: battle.fought, account: store.account) { return id.chapter == chapter && id.difficulty == difficulty }
                return battle.fought == nil
            }
        }
    }

    private var head: some View {
        let won = CampaignChoice.won(chapter: chapter, difficulty, account), stars = CampaignChoice.stars(chapter: chapter, difficulty, account)
        let isOpen = StageID(chapter, 1, difficulty) <= account.frontier
        let play = store.play(), campaign = PlaceLine.campaign(store, play)
        let mark: StateMark? = isHere ? nil : won == Campaign.stages ? .won : isOpen ? nil : .shut
        let line = isHere ? campaign.headLine
            : won == Campaign.stages ? tr("Every stage won, \(stars) stars of \(Campaign.stages * 3)", "Toutes les étapes gagnées, \(stars) étoiles sur \(Campaign.stages * 3)")
            : isOpen ? tr("The steward comes back here for its loot", "L'intendant revient ici pour son butin")
            : tr("Opens when chapter \(road - 1) is won", "S'ouvre quand le chapitre \(road - 1) est gagné")
        return VenueHead(place: Painting(place), state: isHere ? campaign.state : .replaying, mark: mark, line: line,
                         value: isHere ? next.label : "\(stars)/\(Campaign.stages * 3)", unit: isHere ? difficulty.name.text : tr("stars", "étoiles"),
                         progress: (Double(won) / Double(Campaign.stages), tr("Chapter \(road) · \(won) of \(Campaign.stages) stages won", "Chapitre \(road) · \(won) étapes gagnées sur \(Campaign.stages)"))) {
            if isHere { ModeSteward(store: store, venue: .campaign(account.frontier)) }
        }
    }

    // MARK: The stages

    private var stages: some View {
        let won = CampaignChoice.won(chapter: chapter, difficulty, account)
        return VStack(alignment: .leading, spacing: 8) {
            KitSection(text: tr("Stages", "Étapes"), trailing: tr("\(won) of \(Campaign.stages) won", "\(won) gagnées sur \(Campaign.stages)"))
            ForEach(1...Campaign.stages, id: \.self) { s in
                if s > 1 { Divider().opacity(0.4) }
                stage(s)
            }
        }
        .kitCard()
    }

    private func stage(_ s: Int) -> some View {
        let id = StageID(chapter, s, difficulty), frontier = account.frontier
        let stars = account.campaign[id.order], isOpen = id <= frontier, isNext = isOpen && stars == nil
        let wall = account.walls["campaign"], isHeld = isNext && wall?.isHeld == true && wall?.stage == id.order
        let level = Foes.standing(Campaign.tier(id)).level, isBoss = s == Campaign.stages
        let standing: ModeStageTile.Standing = stars != nil ? .won : isHeld ? .held : isNext ? .next : .ahead
        return HStack(spacing: 10) {
            ModeStageTile(label: id.label, state: standing, prize: isBoss ? "crown.fill" : nil, height: 34).frame(width: 66)
            VStack(alignment: .leading, spacing: 2) {
                Text(isBoss ? tr("Boss, level \(level)", "Boss, niveau \(level)") : tr("Foes level \(level)", "Ennemis niveau \(level)")).font(Kit.strong).lineLimit(1)
                Text(detail(id, isOpen: isOpen, isHeld: isHeld)).font(Kit.small).foregroundStyle(isHeld ? Kit.worse : Color.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let stars { ModeStars(won: stars, size: 10) }
        }
    }

    /// Under a stage: its boss's mechanic, what its first win gives, or what opens it.
    private func detail(_ id: StageID, isOpen: Bool, isHeld: Bool) -> String {
        if isHeld, let wall = account.walls["campaign"] { return PlaceWords.held(wall, now: store.now).prefix(1).uppercased() + String(PlaceWords.held(wall, now: store.now).dropFirst()) }
        var parts: [String] = []
        switch Campaign.mechanic(id) {
        case .renewal(let share): parts.append(tr("heals \(Numbers.percent(share * 100)) a turn", "se soigne de \(Numbers.percent(share * 100)) par tour"))
        case .ward(let hits): parts.append(tr("a guard of \(hits) blows", "une garde de \(hits) coups"))
        default: break
        }
        let crystals = Campaign.firstReward(id).items[Item.crystals.id] ?? 0
        if !isOpen {
            parts.append(previous(id).map { tr("opens when \($0.label) is won", "s'ouvre quand \($0.label) est gagnée") } ?? "")
        } else {
            parts.append(account.campaign[id.order] != nil ? tr("first prize taken", "premier prix pris") : tr("first win: \(Int(crystals)) crystals", "première victoire\u{00A0}: \(Int(crystals)) cristaux"))
        }
        let line = parts.joined(separator: " · ")
        return line.prefix(1).uppercased() + String(line.dropFirst())
    }

    private func previous(_ id: StageID) -> StageID? { StageID.all.last { $0 < id } }
}
