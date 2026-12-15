import HeroRules
import SwiftUI

/// A battle fought lately, to watch again: the film in a card with how it ended, what it gave, what each hero dealt. The
/// game fights by itself: nothing to retry, the next battle comes with the next tokens.
struct BattlePage: View {
    let store: AccountStore
    let index: Int
    @State private var model = StageModel()
    @State private var started = false
    @Environment(\.frozen) private var frozen
    @Environment(Navigator.self) private var navigator

    private var fought: Play.Fought? { store.battles.indices.contains(index) ? store.battles[index] : nil }

    var body: some View {
        Group {
            if let fought {
                let where_ = BattlePlace.of(fought, store.account)
                PageFrame(title: tr("Battle", "Combat"),
                          purpose: tr("A battle the steward fought, to watch again. Only the last twelve are kept.", "Un combat mené par l'intendant, à revoir. Seuls les douze derniers sont gardés.")) {
                    film(fought, where_)
                    loot(fought)
                    damage(fought)
                }
            } else {
                PageFrame(title: tr("Battle", "Combat")) {
                    VStack(alignment: .leading, spacing: 10) {
                        KitRow(title: tr("This battle is no longer kept", "Ce combat n'est plus gardé"),
                               detail: tr("Only the last twelve battles can be watched again.", "Seuls les douze derniers combats se revoient.")) {
                            KitIcon(symbol: "film", color: Color.secondary)
                        } trail: {
                            Button(tr("Places", "Lieux")) { navigator.go(.places) }.buttonStyle(.kitQuiet)
                        }
                    }
                    .kitCard()
                }
            }
        }
        .onAppear { start() }
        .onChange(of: index) { started = false; start() }
    }

    private func start() {
        guard !started, let fought else { return }
        started = true
        model.watch(fought)
    }

    /// For pictures: a moment in the middle of the battle.
    private var still: Date? {
        guard frozen != nil else { return nil }
        if case .battle(let film, _, _) = model.scene { return model.start.addingTimeInterval(film.length * 0.42) }
        return frozen
    }

    // MARK: The film and how it ended

    private func film(_ fought: Play.Fought, _ where_: BattlePlace) -> some View {
        let outcome = fought.outcome, total = outcome.dealt.reduce(0, +)
        let chest = where_.colossus.map { Colossus.chest(total, level: $0) }
        let won = chest.map { $0 > 0 } ?? outcome.won
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(where_.name).font(Kit.title(15)).lineLimit(1)
                Spacer(minLength: 6)
                if let number = where_.number { Text(number).font(Kit.figure(15)).foregroundStyle(.secondary).fixedSize() }
            }
            // The whole stage, scaled to the card: its words at the edges stay whole.
            let scale = ExpeditionCard.stageWidth / StageView.size.width
            StageView(store: store, model: model, frozen: still)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: ExpeditionCard.stageWidth, height: (StageView.size.height * scale).rounded(), alignment: .topLeading)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            HStack(spacing: 10) {
                Image(systemName: won ? "checkmark.seal.fill" : "xmark.seal.fill").font(.system(size: 24)).foregroundStyle(won ? Kit.better : Kit.worse)
                VStack(alignment: .leading, spacing: 1) {
                    Text(chest.map { $0 > 0 ? tr("Chest \($0) of 6", "Coffre \($0) sur 6") : tr("No chest", "Pas de coffre") } ?? (outcome.won ? tr("Won", "Victoire") : tr("Lost", "Défaite")))
                        .font(Kit.title(17)).foregroundStyle(won ? Kit.better : Kit.worse).lineLimit(1)
                    Text(facts(fought, where_)).font(Kit.small).foregroundStyle(.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 6)
                Button { model.watch(fought) } label: { Label(tr("Watch again", "Revoir"), systemImage: "arrow.counterclockwise") }.buttonStyle(.kit)
            }
            if !outcome.won, where_.colossus == nil {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "lightbulb.fill").font(.system(size: 10)).foregroundStyle(Kit.gold)
                    Text(BattlePlace.advice(fought)).font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .kitTinted(where_.place.light)
    }

    /// "34 turns · 3 of 3 waves"; at the colossus, the damage dealt.
    private func facts(_ fought: Play.Fought, _ where_: BattlePlace) -> String {
        let outcome = fought.outcome, total = outcome.dealt.reduce(0, +)
        var parts = [tr("\(outcome.turns) turns", "\(outcome.turns) tours")]
        let isCampaign: Bool = if case .campaign = where_.venue { true } else { false }
        if where_.colossus != nil {
            parts.append(tr("\(Numbers.short(total)) damage", "\(Numbers.short(total)) de dégâts"))
        } else if isCampaign, outcome.won {
            let stars = BattlePlace.stars(fought)
            parts.append(tr("\(stars) stars", "\(stars) étoiles"))
        } else {
            parts.append(tr("\(outcome.waves) of \(fought.setup.waves.count) waves", "\(outcome.waves) vagues sur \(fought.setup.waves.count)"))
        }
        return parts.joined(separator: " · ")
    }

    // MARK: What it gave

    private func loot(_ fought: Play.Fought) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            KitSection(text: tr("Loot", "Butin"))
            if fought.loot.isEmpty {
                Text(tr("Nothing this time: a defeat gives nothing, except in the Arena and at the Colossus.", "Rien cette fois\u{00A0}: une défaite ne rapporte rien, sauf à l'Arène et au Colosse."))
                    .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } else {
                ModeRewards(loot: fought.loot, signed: true)
            }
        }
        .kitCard()
    }

    // MARK: What each hero dealt

    private func damage(_ fought: Play.Fought) -> some View {
        let dealt = fought.outcome.dealt, most = max(1, dealt.max() ?? 1), total = dealt.reduce(0, +)
        let left = fought.outcome.left
        // The most damage first.
        let order = fought.setup.heroes.indices.sorted { a, b in
            let da = a < dealt.count ? dealt[a] : 0, db = b < dealt.count ? dealt[b] : 0
            return da != db ? da > db : a < b
        }
        return VStack(alignment: .leading, spacing: 10) {
            KitSection(text: tr("Damage", "Dégâts"), trailing: Numbers.short(total))
            ForEach(order, id: \.self) { k in
                let fighter = fought.setup.heroes[k]
                let amount = k < dealt.count ? dealt[k] : 0, known = store.account.index.contains(fighter.face), isDown = k < left.count && left[k] <= 0
                HStack(spacing: 10) {
                    // The rarity's pips under the face; the level is written under the bar.
                    if let data = Roster.byID[fighter.face] { HeroCard(data: data, width: 40, showsName: false, isUnknown: !known) }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(known ? fighter.name.text : tr("Unknown hero", "Héros inconnu")).font(Kit.strong).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(Numbers.short(amount)).font(Kit.figure(14)).fixedSize()
                            Text(total > 0 ? Numbers.percent(amount / total * 100) : "").font(Kit.small).foregroundStyle(.secondary).frame(width: 38, alignment: .trailing)
                        }
                        KitBar(share: amount / most)
                        HStack(spacing: 8) {
                            Text(tr("level \(fighter.level)", "niveau \(fighter.level)")).foregroundStyle(.secondary)
                            if isDown {
                                HStack(spacing: 2) { Image(systemName: "xmark").font(.system(size: 8, weight: .heavy)); Text(tr("fell", "tombé")) }.foregroundStyle(Kit.worse)
                            }
                        }
                        .font(Kit.small).lineLimit(1)
                    }
                }
            }
        }
        .kitCard()
    }
}

/// Where a battle was fought, found back from its foes: the venue keeps only the team's key.
@MainActor
struct BattlePlace {
    var name: String
    var place: Place
    var colossus: Colossus.Level?
    /// The venue found back, when it could be.
    var venue: Venue?
    /// A stage's number: "9-3", "14".
    var number: String?

    static func of(_ fought: Play.Fought, _ account: Account) -> BattlePlace {
        let venue = fought.venue, waves = fought.setup.waves
        let first = waves.first?.first, last = waves.last?.first
        func faces(_ w: [[Fighter]]) -> [[String]] { w.map { $0.map(\.face) } }
        if venue == "campaign" {
            let frontier = account.frontier
            let near = StageID.all.filter { $0 <= frontier }.suffix(40).reversed()
            if let id = near.first(where: { faces(Campaign.waves($0)) == faces(waves) }) {
                return BattlePlace(name: Campaign.place(id).name.text, place: Place.of(chapter: id.number), venue: .campaign(id), number: id.label)
            }
            return BattlePlace(name: Topic.campaign.title, place: Place.of(chapter: frontier.number))
        }
        if venue == "keep" || venue.hasPrefix("dungeon.") {
            let dungeon = venue == "keep" ? Dungeon.allCases.first { $0.keep != nil && $0.keep == last?.affinity } : Dungeon(rawValue: String(venue.dropFirst(8)))
            guard let dungeon else { return BattlePlace(name: Topic.keeps.title, place: .drowned) }
            let stage = (1...Dungeon.stages).first { Foes.standing(dungeon.tier($0) + 4).level == last?.level }
            return BattlePlace(name: dungeon.name.text, place: VenuePlace.place(dungeon), venue: stage.map { .dungeon(dungeon, stage: $0) }, number: stage.map { tr("stage \($0)", "étape \($0)") })
        }
        if venue == "colossus" {
            let level = Colossus.Level.allCases.first { Foes.standing($0.tier).level == last?.level } ?? .easy
            return BattlePlace(name: PlaceWords.colossus, place: .frozen, colossus: level, venue: .colossus(level), number: level.name.text)
        }
        if venue == "tower" {
            let floor = (1...Tower.floors).first { f in Foes.standing(Tower.tier(f)).level == first?.level && faces(Tower.waves(f, month: account.towerMonth)) == faces(waves) }
            return BattlePlace(name: PlaceWords.spire, place: .vaults, venue: floor.map { .tower($0) }, number: floor.map { tr("floor \($0)", "étage \($0)") })
        }
        if venue.hasPrefix("trial.") {
            let faction = String(venue.dropFirst(6))
            let stage = (1...Trial.stages).first { Foes.standing(Trial.tier($0)).level == first?.level }
            return BattlePlace(name: Faction.byID[faction]?.name.text ?? faction, place: Place.of(faction: faction), venue: stage.map { .trial(faction, stage: $0) }, number: stage.map { tr("stage \($0)", "étape \($0)") })
        }
        return BattlePlace(name: PlaceWords.arena, place: .court)
    }

    /// Stars as the campaign gives them: three when everyone stands, two when someone is above a third of their health.
    static func stars(_ fought: Play.Fought) -> Int {
        let team = fought.setup.heroes.count, left = fought.outcome.left.prefix(team)
        return left.filter { $0 > 0 }.count >= team ? 3 : left.contains { $0 > 0.3 } ? 2 : 1
    }

    /// What would help after a defeat.
    static func advice(_ fought: Play.Fought) -> String {
        let alive = fought.outcome.left.prefix(fought.setup.heroes.count).filter { $0 > 0 }.count
        if fought.outcome.waves == 0 {
            return tr("The first wave held: levels or better gear will pass it.", "La première vague a tenu\u{00A0}: des niveaux ou un meilleur équipement la passeront.")
        }
        return alive == 0
            ? tr("Fell at wave \(fought.outcome.waves + 1): a healer or more defense would help.", "Tombés à la vague \(fought.outcome.waves + 1)\u{00A0}: un soigneur ou plus de défense aideraient.")
            : tr("Time ran out: more damage would help.", "Le temps a manqué\u{00A0}: plus de dégâts aideraient.")
    }
}
