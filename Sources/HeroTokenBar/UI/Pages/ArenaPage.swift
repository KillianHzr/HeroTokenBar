import HeroRules
import SwiftUI

/// The arena: the league and the rating as figures, the week's prize, the rivals the steward meets (their faces, their
/// rating), the team, the medals, the last fights. The steward fights with every ticket: no button to fight.
struct ArenaPage: View {
    let store: AccountStore
    @Environment(Navigator.self) private var navigator

    private var account: Account { store.account }
    private var state: ArenaState { account.arena }
    private var isOpen: Bool { account.campaign.count >= ModeGate.arena }

    var body: some View {
        PageFrame(title: PlaceWords.arena,
                  purpose: tr("Other guilds' defenses. A win raises your rating and gives medals; the league you hold when the week ends gives its prize, then the rating falls back a little. Tickets come back one an hour.",
                              "Les défenses d'autres guildes. Une victoire monte ta cote et donne des médailles\u{00A0}; la ligue tenue à la fin de la semaine donne son prix, puis la cote redescend un peu. Les tickets reviennent un par heure."),
                  topic: .arena, trailing: AnyView(KeyCount(store: store, kind: .arena))) {
            head
            if isOpen {
                figures
                week
                rivals
                ModeTeam(store: store, key: "arena", seats: 4, weighedAt: state.rivals.first.map { Venue.arena($0) } ?? Venue.campaign(.first))
                medals
                ModeBattles(store: store, keys: ["arena"])
            } else {
                ModeLocked(store: store, needed: ModeGate.arena)
            }
        }
    }

    // MARK: League and rating

    private var head: some View {
        let line = PlaceLine.arena(store, store.play()), league = Arena.League.of(state.rating), next = Arena.League(rawValue: league.rawValue + 1)
        let progress: (Double, String) = next.map { n in
            (Double(state.rating - league.floor) / Double(max(1, n.floor - league.floor)),
             tr("\(league.name.en) league · \(n.name.en) at \(Numbers.full(n.floor)): \(Numbers.full(n.floor - state.rating)) to go", "Ligue \(league.name.fr) · \(n.name.fr) à \(Numbers.full(n.floor))\u{00A0}: encore \(Numbers.full(n.floor - state.rating))"))
        } ?? (1, tr("\(league.name.en) league, the highest", "Ligue \(league.name.fr), la plus haute"))
        return VenueHead(place: VenuePlace.arena(account), state: line.state, line: line.line, value: line.value, unit: line.unit, progress: progress) {
            if isOpen { ModeSteward(store: store, venue: .arena(state.rivals.first ?? Rival(name: "", rating: 0, team: [], tier: 1))) }
        }
    }

    private var figures: some View {
        let best = Arena.League(rawValue: state.bestLeague) ?? Arena.League.of(state.rating)
        return HStack(spacing: 6) {
            KitTile(label: tr("Won", "Gagnés"), value: "\(state.wins)", symbol: "checkmark", tone: Kit.better)
            KitTile(label: tr("Lost", "Perdus"), value: "\(state.losses)", symbol: "xmark", tone: Kit.worse)
            KitTile(label: tr("Best league", "Meilleure ligue"), value: best.name.text, symbol: "trophy.fill")
        }
    }

    /// The week's prize, for the league held when it ends.
    private var week: some View {
        let league = Arena.League.of(state.rating)
        return VStack(alignment: .leading, spacing: 9) {
            KitSection(text: tr("The week's prize", "Le prix de la semaine"), trailing: tr("\(league.name.en) league", "ligue \(league.name.fr)"))
            ModeRewards(loot: league.weekly, names: true)
        }
        .kitCard()
    }

    // MARK: Rivals

    private var rivals: some View {
        VStack(alignment: .leading, spacing: 8) {
            KitSection(text: tr("Rivals", "Rivaux"), trailing: state.rivals.isEmpty ? nil : tr("the steward meets the lowest first", "l'intendant affronte le plus bas d'abord"))
            if state.rivals.isEmpty {
                Text(tr("Every rival met: new ones come with the next ticket.", "Tous les rivaux affrontés\u{00A0}: de nouveaux viennent avec le prochain ticket."))
                    .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(Array(state.rivals.sorted { $0.rating < $1.rating }.enumerated()), id: \.element.id) { k, rival in
                    if k > 0 { Divider().opacity(0.4) }
                    row(rival)
                }
            }
        }
        .kitCard()
    }

    private func row(_ rival: Rival) -> some View {
        let win = Arena.points(won: true, rating: state.rating, against: rival.rating), loss = Arena.points(won: false, rating: state.rating, against: rival.rating)
        let league = Arena.League.of(rival.rating)
        return VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(rival.name).font(Kit.strong).lineLimit(1)
                    Text(tr("\(league.name.en) league", "ligue \(league.name.fr)")).font(Kit.small).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 6)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(Numbers.full(rival.rating)).font(Kit.figure(15))
                    HStack(spacing: 6) {
                        Text("+\(win)").foregroundStyle(Kit.better)
                        Text("\(loss)").foregroundStyle(Kit.worse)
                    }
                    .font(Kit.figure(11.5))
                    .help(tr("Rating won if won, lost if lost", "Cote gagnée en cas de victoire, perdue en cas de défaite"))
                }
                .fixedSize()
            }
            HStack(spacing: 6) {
                ForEach(Array(rival.team.enumerated()), id: \.offset) { _, kind in
                    if let data = Roster.byID[kind] { HeroCard(data: data, width: 40, showsName: false, isUnknown: !account.index.contains(kind)) }
                }
            }
        }
    }

    // MARK: Medals

    private var medals: some View {
        Button { navigator.go(.citadel, .hall) } label: {
            KitRow(title: tr("\(Numbers.short(account.wallet[.medals])) medals", "\(Numbers.short(account.wallet[.medals])) médailles"),
                   detail: tr("They build the hall: a stat raised for good", "Elles construisent le hall\u{00A0}: une stat montée pour de bon")) {
                KitIcon(symbol: Topic.medals.symbol, color: Kit.gold)
            } trail: {
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary)
            }
            .kitCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
