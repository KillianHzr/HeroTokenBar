import HeroRules
import SwiftUI

// MARK: Quests

/// The goals of the day, the week and the month, the day's chests, and the login calendar. The steward claims what is won
/// after a while; the player may claim sooner.
struct QuestsPage: View {
    let store: AccountStore

    var body: some View {
        let account = store.account, tally = account.tally, quests = account.quests.quests
        let waiting = quests.filter { !$0.claimed && $0.isDone(tally) }.count + [3, 5].filter { n in !account.quests.chests.contains(n) && quests.filter { $0.span == .day && ($0.claimed || $0.isDone(tally)) }.count >= n }.count
        PageFrame(title: Topic.quests.title,
                  purpose: tr("Goals that come back every day, week and month. Each one done gives its reward; three, then five done in a day open a chest.", "Des objectifs qui reviennent chaque jour, chaque semaine et chaque mois. Chacun rapporte sa récompense ; trois, puis cinq faits dans la journée ouvrent un coffre."),
                  topic: .quests) {
            QuestClaimBar(store: store, waiting: waiting)
            QuestSection(store: store, span: .day, title: tr("Today", "Aujourd'hui"), turns: .day)
            QuestChests(store: store)
            QuestSection(store: store, span: .week, title: tr("This week", "Cette semaine"), turns: .weekOfYear)
            QuestSection(store: store, span: .month, title: tr("This month", "Ce mois-ci"), turns: .month)
            QuestCalendar(store: store)
        }
    }
}

/// What is won and not taken yet: the steward takes it after a while, the button takes it now.
struct QuestClaimBar: View {
    let store: AccountStore
    let waiting: Int

    var body: some View {
        let hours = Int(store.account.programme.claimsAfter)
        KitRow(title: waiting > 0 ? tr("\(waiting) to claim", "\(waiting) à récupérer") : tr("All claimed", "Tout est récupéré"),
               detail: tr("The steward claims by itself after \(hours) h", "L'intendant récupère tout seul après \(hours) h")) {
            KitIcon(symbol: waiting > 0 ? "gift.fill" : "checkmark.seal.fill", color: waiting > 0 ? Kit.action : .secondary)
        } trail: {
            if waiting > 0 { Button(tr("Claim all", "Tout récupérer")) { store.claim() }.buttonStyle(.kit) }
        }
        .kitCard()
    }
}

/// The quests of one span, with when they renew and how many are done.
struct QuestSection: View {
    let store: AccountStore
    let span: Quest.Span
    let title: String
    let turns: Foundation.Calendar.Component

    var body: some View {
        let account = store.account, done = account.quests.quests.filter { $0.span == span && ($0.claimed || $0.isDone(account.tally)) }.count
        // What waits first, then what is left to do, then what is taken.
        let quests = account.quests.quests.filter { $0.span == span }.enumerated().sorted { a, b in
            func rank(_ q: Quest) -> Int { q.claimed ? 2 : q.isDone(account.tally) ? 0 : 1 }
            return (rank(a.element), a.offset) < (rank(b.element), b.offset)
        }.map(\.element)
        let left = HomeTime.left(turns, now: store.now, calendar: store.calendar)
        VStack(alignment: .leading, spacing: 8) {
            KitSection(text: title, trailing: quests.isEmpty ? nil : tr("\(done)/\(quests.count) done · new in \(left)", "\(done)/\(quests.count) faites · nouvelles dans \(left)"))
            if quests.isEmpty {
                HStack(spacing: 10) {
                    KitIcon(symbol: "hourglass", color: .secondary, size: 30)
                    Text(tr("They come with the next tokens.", "Elles arrivent avec les prochains tokens.")).font(Kit.small).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                .kitCard(padding: 10)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(quests.enumerated()), id: \.element.id) { k, quest in
                        if k > 0 { Divider().opacity(0.5).padding(.leading, 54).padding(.trailing, Kit.padding) }
                        QuestRow(quest: quest, tally: account.tally)
                    }
                }
                .kitCard(padding: 0)
            }
        }
    }
}

/// One goal: its symbol, what to do, how far, what it gives.
struct QuestRow: View {
    let quest: Quest
    let tally: [String: Double]
    var claim: (() -> Void)?

    var body: some View {
        let progress = quest.progress(tally), isDone = quest.isDone(tally), state: QuestCheck.State = quest.claimed ? .claimed : isDone ? .ready : .open
        QuestLine(symbol: QuestRow.symbol(quest.counter), text: quest.text.text, state: state, progress: progress, goal: quest.goal, reward: quest.reward, claim: claim)
    }

    /// The symbol of what a quest counts.
    static func symbol(_ counter: String) -> String {
        switch counter.split(separator: ".").first.map(String.init) ?? counter {
        case "wins":
            switch counter {
            case "wins.campaign": "map.fill"
            case "wins.dungeon": "door.left.hand.closed"
            case "wins.arena": "trophy.fill"
            case "wins.tower": "building.2.fill"
            default: "flag.2.crossed.fill"
            }
        case "summons": "sparkles"
        case "upgrades": "hammer.fill"
        case "hits": "figure.stand"
        case "levels": "arrow.up.circle.fill"
        case "ranks": "star.circle.fill"
        case "ascensions": "flask.fill"
        default: "checklist"
        }
    }
}

/// A goal as a row: its symbol, its words, a bar or its state in a word, the reward as cells.
struct QuestLine: View {
    let symbol: String
    let text: String
    let state: QuestCheck.State
    let progress: Double
    let goal: Double
    let reward: Loot
    var isMilestone = false
    var claim: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            // A milestone wears a crown in place of its symbol: the titles stay in line.
            KitIcon(symbol: isMilestone ? "crown.fill" : symbol, color: state == .claimed ? .secondary : isMilestone ? Kit.gold : Kit.action, size: 32)
                .help(isMilestone ? tr("A milestone", "Un grand objectif") : "")
            VStack(alignment: .leading, spacing: 6) {
                // The words and the reward side by side; under them, the bar the whole width, so that bars line up.
                HStack(alignment: .top, spacing: 8) {
                    Text(text).font(Kit.strong).foregroundStyle(state == .claimed ? Color.secondary : Color.primary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    RewardIcons(loot: reward, size: 12, limit: 2).opacity(state == .claimed ? 0.5 : 1)
                }
                HStack(spacing: 6) {
                    switch state {
                    case .claimed:
                        QuestCheck(state: .claimed).font(.system(size: 10, weight: .semibold))
                        Text(tr("claimed", "récupérée")).font(Kit.small).foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    case .ready:
                        QuestCheck(state: .ready).font(.system(size: 10, weight: .semibold))
                        Text(tr("done: to claim", "faite : à récupérer")).font(Kit.small).foregroundStyle(Kit.better)
                        Spacer(minLength: 0)
                        if let claim { Button(tr("Claim", "Prendre"), action: claim).buttonStyle(.kit) }
                    case .open:
                        KitBar(share: progress / max(1, goal), height: 4)
                        Text("\(Numbers.short(progress))/\(Numbers.short(goal))").font(Kit.figure(11.5)).foregroundStyle(.secondary).lineLimit(1).frame(minWidth: 44, alignment: .trailing)
                    }
                }
                .frame(minHeight: 14)
            }
        }
        .padding(.horizontal, Kit.padding).padding(.vertical, 10)
        .accessibilityElement(children: .contain)
    }
}

/// Done and taken, done and waiting, or still to do: told by the symbol, not only its color.
struct QuestCheck: View {
    enum State { case claimed, ready, open }
    let state: State

    var body: some View {
        Image(systemName: state == .claimed ? "checkmark.circle.fill" : state == .ready ? "gift.fill" : "circle")
            .foregroundStyle(state == .claimed ? Color.secondary : state == .ready ? Kit.better : Color.secondary)
            .accessibilityLabel(state == .claimed ? tr("Done", "Fait") : state == .ready ? tr("To claim", "À récupérer") : tr("To do", "À faire"))
    }
}

/// What a reward holds, as small cells: an item's icon and how many, a hero's face, a piece of gear.
struct RewardIcons: View {
    let loot: Loot
    var size: CGFloat = 14
    var limit = 3

    var body: some View {
        let items = loot.items.compactMap { id, amount in Item(id: id).map { ($0, amount) } }.sorted { $0.0.id > $1.0.id }
        HStack(spacing: 4) {
            ForEach(Array(items.prefix(limit)), id: \.0.id) { item, amount in
                HStack(spacing: 3) {
                    ItemIcon(item: item, size: size)
                    Text(Numbers.short(amount)).font(Kit.figure(size - 0.5)).lineLimit(1)
                }
                .padding(.horizontal, 6).frame(height: size + 10)
                .background(Capsule().fill(Kit.card))
                .help(item.name.text)
            }
            ForEach(loot.heroes.prefix(2), id: \.self) { kind in if let data = Roster.byID[kind] { Portrait(data: data, size: size + 10) } }
            if !loot.pieces.isEmpty {
                HStack(spacing: 3) {
                    Image(systemName: loot.pieces[0].slot.symbol).font(.system(size: size * 0.8, weight: .semibold)).foregroundStyle(Kit.rarity(loot.pieces[0].rarity))
                    Text(loot.pieces.count > 1 ? "×\(loot.pieces.count)" : "1").font(Kit.figure(size - 0.5))
                }
                .padding(.horizontal, 6).frame(height: size + 10)
                .background(Capsule().fill(Kit.card))
                .help(tr("Gear", "Équipement"))
            }
            if loot.xp > 0, items.count < limit {
                Text("XP +\(Numbers.short(loot.xp))").font(Kit.figure(size - 1)).foregroundStyle(.secondary)
                    .padding(.horizontal, 6).frame(height: size + 10).background(Capsule().fill(Kit.card))
            }
        }
        .fixedSize()
    }
}

/// The day's two chests: at three daily quests done, then five.
struct QuestChests: View {
    let store: AccountStore

    var body: some View {
        let account = store.account, daily = account.quests.quests.filter { $0.span == .day }
        let done = daily.filter { $0.claimed || $0.isDone(account.tally) }.count, total = max(5, daily.count)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                KitIcon(symbol: "shippingbox.fill", color: Kit.gold, size: 32)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(tr("The day's chests", "Coffres du jour")).font(Kit.strong)
                        Spacer(minLength: 4)
                        Text(tr("\(done)/\(total) quests done", "\(done)/\(total) quêtes faites")).font(Kit.small).foregroundStyle(.secondary)
                    }
                    KitBar(share: Double(done) / Double(total), height: 4)
                }
            }
            HStack(spacing: 8) {
                ForEach([3, 5], id: \.self) { n in chest(n, done: done, isOpen: account.quests.chests.contains(n)) }
            }
        }
        .kitCard()
    }

    private func chest(_ n: Int, done: Int, isOpen: Bool) -> some View {
        let isReady = !isOpen && done >= n
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: isOpen ? "checkmark.circle.fill" : isReady ? "gift.fill" : "lock.fill").font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(isReady ? Kit.better : Color.secondary)
                Text(isOpen ? tr("At \(n): received", "À \(n) : reçu") : isReady ? tr("At \(n): to claim", "À \(n) : à récupérer") : tr("At \(n): \(n - done) to go", "À \(n) : encore \(n - done)"))
                    .font(Kit.small).foregroundStyle(isReady ? Kit.better : Color.secondary).lineLimit(1)
            }
            RewardIcons(loot: QuestBook.chest(n), size: 11).opacity(isOpen ? 0.5 : 1)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Kit.card))
    }
}

/// Twenty-eight days of gifts: one for every day the game is opened, seven to a row.
struct QuestCalendar: View {
    let store: AccountStore

    var body: some View {
        let claimed = store.account.calendar.claimed, today = claimed > 0 ? (claimed - 1) % 28 + 1 : 0, round = claimed > 0 ? (claimed - 1) / 28 + 1 : 1
        VStack(alignment: .leading, spacing: 8) {
            KitSection(text: tr("Login calendar", "Calendrier"),
                       trailing: round > 1 ? tr("day \(today) of 28, round \(round)", "jour \(today) sur 28, tour \(round)") : tr("day \(today) of 28", "jour \(today) sur 28"))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 7), spacing: 5) {
                ForEach(1...28, id: \.self) { n in cell(n, isTaken: n <= today, isToday: n == today) }
            }
            Text(tr("A gift for each day the game is open, given at once. A day missed is not lost: the next one waits.", "Un cadeau pour chaque jour où le jeu est ouvert, donné aussitôt. Un jour manqué n'est pas perdu : le suivant attend."))
                .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func cell(_ n: Int, isTaken: Bool, isToday: Bool) -> some View {
        let gift = Calendar28.gift(n), item = gift.items.first.flatMap { id, amount in Item(id: id).map { ($0, amount) } }
        let isBig = n % 7 == 0, shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return VStack(spacing: 3) {
            HStack(spacing: 2) {
                Text("\(n)").font(Kit.figure(10)).foregroundStyle(isToday ? Kit.action : Color.secondary)
                Spacer(minLength: 0)
                if isTaken { Image(systemName: "checkmark").font(.system(size: 8, weight: .bold)).foregroundStyle(.secondary) }
            }
            if let (item, amount) = item {
                ItemIcon(item: item, size: 16)
                Text(Numbers.short(amount)).font(Kit.figure(11)).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .padding(.horizontal, 5).padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(shape.fill(isBig ? (item?.0.color ?? Kit.gold).opacity(0.14) : Kit.card))
        .overlay(shape.strokeBorder(isToday ? Kit.action : Kit.hairline, lineWidth: isToday ? 1.5 : 1))
        .opacity(isTaken && !isToday ? 0.5 : 1)
        .help(item.map { "\($0.0.name.text) × \(Numbers.short($0.1))" } ?? "")
        .accessibilityElement(children: .combine)
        .accessibilityLabel(tr("Day \(n)", "Jour \(n)") + (isTaken ? tr(", received", ", reçu") : ""))
    }
}

// MARK: Missions

/// The long goals, each done once, by kind of deed. Their rewards come by themselves.
struct MissionsPage: View {
    let store: AccountStore
    @State private var shown: Set<String> = []

    /// The kinds of missions, by the start of their ids.
    static var groups: [(id: String, prefixes: [String], name: String, symbol: String)] { [
        ("campaign", ["campaign"], tr("The campaign", "La campagne"), "map.fill"),
        ("heroes", ["own"], tr("Heroes", "Héros"), "person.3.fill"),
        ("growth", ["stars", "level", "ascend", "books", "masteries"], tr("Stars and growth", "Étoiles et progression"), "star.circle.fill"),
        ("gear", ["gear", "set"], tr("Gear", "Équipement"), "shield.fill"),
        ("dungeons", ["dungeon"], tr("Dungeons and keeps", "Donjons et sanctuaires"), "door.left.hand.closed"),
        ("tower", ["tower"], tr("The Spire", "La Flèche"), "building.2.fill"),
        ("trials", ["trial"], tr("Faction trials", "Épreuves de faction"), "flag.2.crossed.fill"),
        ("colossus", ["colossus"], tr("The Colossus", "Le Colosse"), "figure.stand"),
        ("arena", ["arena"], tr("The Arena", "L'Arène"), "trophy.fill"),
        ("index", ["index"], tr("The index", "L'index"), "books.vertical.fill"),
        ("summons", ["summons"], tr("Summons", "Invocations"), "sparkles"),
    ] }

    var body: some View {
        let account = store.account, done = Set(account.missions), total = Missions.all.count, finished = Missions.all.filter { done.contains($0.id) }.count
        let milestones = Missions.all.filter(\.isMilestone), bigDone = milestones.filter { done.contains($0.id) }.count
        PageFrame(title: Topic.missions.title,
                  purpose: tr("Long goals, each done once, from the first stage to the last floor. Their rewards come by themselves.", "Des objectifs au long cours, chacun fait une fois, de la première étape au dernier étage. Leurs récompenses arrivent toutes seules."),
                  topic: .missions) {
            HStack(spacing: 6) {
                KitTile(label: tr("Done", "Faites"), value: "\(finished)/\(total)", symbol: "checkmark")
                KitTile(label: tr("Milestones", "Grands objectifs"), value: "\(bigDone)/\(milestones.count)", symbol: "crown.fill")
            }
            ForEach(MissionsPage.groups, id: \.id) { group in
                let missions = Missions.all.filter { m in group.prefixes.contains { m.id.hasPrefix($0 + ".") } }
                if !missions.isEmpty { section(group, missions, done: done, account: account) }
            }
        }
    }

    @ViewBuilder private func section(_ group: (id: String, prefixes: [String], name: String, symbol: String), _ missions: [Mission], done: Set<String>, account: Account) -> some View {
        let open = missions.filter { !done.contains($0.id) }, closed = missions.filter { done.contains($0.id) }
        let isOpen = shown.contains(group.id), isClosedShown = shown.contains(group.id + ".done"), first = 3
        VStack(alignment: .leading, spacing: 8) {
            KitSection(text: group.name, trailing: tr("\(closed.count)/\(missions.count) done", "\(closed.count)/\(missions.count) faites"))
            VStack(spacing: 0) {
                if open.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.seal.fill").foregroundStyle(Kit.better)
                        Text(tr("All done", "Tout est fait")).font(Kit.small).foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(Kit.padding)
                }
                ForEach(Array((isOpen ? open : Array(open.prefix(first))).enumerated()), id: \.element.id) { k, mission in
                    if k > 0 { Divider().opacity(0.5).padding(.leading, 54).padding(.trailing, Kit.padding) }
                    QuestMissionRow(mission: mission, account: account, isDone: false, symbol: group.symbol)
                }
                if open.count > first {
                    fold(isOpen ? tr("Fewer", "Moins") : tr("\(open.count - first) more to do", "Encore \(open.count - first) à faire"), isOpen: isOpen) { toggle(group.id) }
                }
                if !closed.isEmpty {
                    fold(tr("\(closed.count) done", closed.count > 1 ? "\(closed.count) faites" : "\(closed.count) faite"), isOpen: isClosedShown, symbol: "checkmark.circle.fill") { toggle(group.id + ".done") }
                    if isClosedShown {
                        ForEach(closed, id: \.id) { mission in
                            Divider().opacity(0.5).padding(.leading, 54).padding(.trailing, Kit.padding)
                            QuestMissionRow(mission: mission, account: account, isDone: true, symbol: group.symbol)
                        }
                    }
                }
            }
            .kitCard(padding: 0)
        }
    }

    private func fold(_ text: String, isOpen: Bool, symbol: String? = nil, action: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            Divider().opacity(0.5).padding(.horizontal, Kit.padding)
            Button(action: action) {
                HStack(spacing: 7) {
                    if let symbol { Image(systemName: symbol).font(.system(size: 11)).foregroundStyle(.secondary) }
                    Text(text).font(Kit.small).foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: isOpen ? "chevron.up" : "chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
                }
                .padding(.horizontal, Kit.padding).frame(height: 32).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func toggle(_ id: String) {
        withAnimation(.easeOut(duration: 0.18)) { if shown.contains(id) { shown.remove(id) } else { shown.insert(id) } }
    }
}

/// A mission: what to do, how far, what it gives; a milestone wears a crown. Its reward comes by itself.
struct QuestMissionRow: View {
    let mission: Mission
    let account: Account
    let isDone: Bool
    var symbol = "flag.checkered"

    var body: some View {
        let isReady = !isDone && mission.isDone(account)
        QuestLine(symbol: symbol, text: mission.text.text, state: isDone ? .claimed : isReady ? .ready : .open, progress: mission.progress(account), goal: mission.goal, reward: mission.reward, isMilestone: mission.isMilestone)
    }
}

// MARK: The week's tournament

/// One theme a week: points for its deeds, prizes at each milestone, a part of the month's fusion near the end.
struct EventPage: View {
    let store: AccountStore
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let account = store.account, event = account.event, fusion = Fusion.of(month: account.towerMonth)
        let next = EventState.milestones.first { $0 > event.points }, left = HomeTime.left(.weekOfYear, now: store.now, calendar: store.calendar)
        PageFrame(title: Topic.event.title,
                  purpose: tr("Each week has its theme: its deeds bring points, and points bring prizes. The steward scores for you too.", "Chaque semaine a son thème : ses exploits rapportent des points, et les points des prix. L'intendant marque aussi pour toi."),
                  topic: .event) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 10) {
                    KitIcon(symbol: "calendar.badge.clock", color: Kit.gold)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(event.theme.name.text).font(Kit.title(17)).lineLimit(1).minimumScaleFactor(0.8)
                        Text(tr("Ends in \(left)", "Finit dans \(left)")).font(Kit.small).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(tr("POINTS", "POINTS")).font(Kit.caps).foregroundStyle(.secondary)
                        Text(Numbers.short(event.points)).font(Kit.figure(24))
                    }
                    .fixedSize()
                }
                QuestTrack(points: event.points, claimed: event.claimed, prizes: EventState.milestones.indices.map { EventState.prize($0, fusion: fusion, week: (account.towerMonth + $0) % 4) }, known: Set(account.index))
                Text(next.map { tr("\(Numbers.short($0 - event.points)) points to the next prize. The steward hands over what is won.", "Encore \(Numbers.short($0 - event.points)) points jusqu'au prochain prix. L'intendant remet ce qui est gagné.") }
                     ?? tr("Every prize won this week.", "Tous les prix gagnés cette semaine."))
                    .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .kitCard()
            QuestEventScoring(theme: event.theme)
            QuestFusionParts(store: store, fusion: fusion)
        }
    }
}

/// The milestones on a track: each prize over its mark, taken, waiting or still ahead, told by a symbol.
struct QuestTrack: View {
    let points: Double
    var claimed = 0
    var prizes: [Loot] = []
    var known: Set<String> = []

    var body: some View {
        let marks = EventState.milestones
        VStack(spacing: 6) {
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(Array(marks.indices), id: \.self) { k in
                    prize(k < prizes.count ? prizes[k] : Loot(), isClaimed: k < claimed).frame(maxWidth: .infinity)
                }
            }
            GeometryReader { space in
                let step = space.size.width / Double(marks.count)
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.1)).frame(width: step * Double(marks.count - 1), height: 4).offset(x: step / 2)
                    Capsule().fill(Kit.action).frame(width: max(0, step * reach), height: 4).offset(x: step / 2)
                    ForEach(Array(marks.enumerated()), id: \.offset) { k, goal in
                        mark(k, isClaimed: k < claimed, isReached: points >= goal).position(x: step * (Double(k) + 0.5), y: 11)
                    }
                }
            }
            .frame(height: 22)
            HStack(spacing: 4) {
                ForEach(Array(marks.enumerated()), id: \.offset) { _, goal in
                    Text(Numbers.short(goal)).font(Kit.figure(11)).foregroundStyle(points >= goal ? Color.primary : Color.secondary).frame(maxWidth: .infinity)
                }
            }
        }
    }

    /// How far along the track, in marks from the first.
    private var reach: Double {
        let marks = EventState.milestones
        guard let next = marks.firstIndex(where: { $0 > points }) else { return Double(marks.count - 1) }
        guard next > 0 else { return 0 }
        return Double(next - 1) + max(0, min(1, (points - marks[next - 1]) / (marks[next] - marks[next - 1])))
    }

    private func mark(_ k: Int, isClaimed: Bool, isReached: Bool) -> some View {
        ZStack {
            Circle().fill(isClaimed || isReached ? Kit.action : Kit.ground)
            Circle().strokeBorder(isClaimed || isReached ? Kit.action : Color.white.opacity(0.25), lineWidth: 1.5)
            Image(systemName: isClaimed ? "checkmark" : isReached ? "gift.fill" : "lock.fill").font(.system(size: 9, weight: .bold))
                .foregroundStyle(isClaimed || isReached ? Color.white : Color.secondary)
        }
        .frame(width: 22, height: 22)
        .help(isClaimed ? tr("Received", "Reçu") : isReached ? tr("Won: the steward hands it over", "Gagné : l'intendant le remet") : tr("\(Numbers.short(EventState.milestones[k] - points)) points to go", "Encore \(Numbers.short(EventState.milestones[k] - points)) points"))
    }

    /// A hero card 52 wide is this tall: every prize takes the same height.
    static let prizeHeight: CGFloat = 68

    @ViewBuilder private func prize(_ loot: Loot, isClaimed: Bool) -> some View {
        Group {
            if let kind = loot.heroes.first, let data = Roster.byID[kind] {
                HeroCard(data: data, width: 52, showsName: false, isUnknown: !known.contains(kind))
                    .help(known.contains(kind) ? data.name.text : tr("A part of the month's fusion", "Une pièce de la fusion du mois"))
            } else if let (id, amount) = loot.items.sorted(by: { $0.key > $1.key }).first, let item = Item(id: id) {
                // The rarest thing big; the next one small on top of the cell.
                let second = loot.items.sorted { $0.key > $1.key }.dropFirst().first.flatMap { id, amount in Item(id: id).map { ($0, amount) } }
                TreasureTile(item: item, amount: amount, size: 52, isGift: true, also: second, height: QuestTrack.prizeHeight)
                .help(loot.items.sorted { $0.key > $1.key }.compactMap { id, amount in Item(id: id).map { "\($0.name.text) ×\(Numbers.short(amount))" } }.joined(separator: ", "))
            }
        }
        .opacity(isClaimed ? 0.5 : 1)
    }
}

/// How the week's theme scores: the numbers, as cells or in a line.
struct QuestEventScoring: View {
    let theme: EventState.Theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            InfoSection(text: tr("How to score", "Comment marquer"), topic: .event)
            if theme == .summons {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                    ForEach(Array(zip(Rarity.allCases, [1, 2, 8, 40, 200, 600])), id: \.0) { rarity, points in
                        HStack(spacing: 5) {
                            GearPage.pips(rarity, size: 5)
                            Spacer(minLength: 2)
                            Text("+\(points)").font(Kit.figure(13))
                        }
                        .padding(.horizontal, 9).frame(height: 30)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Kit.card))
                        .help(tr("A \(rarity.name.en.lowercased()) hero summoned: \(points) points", "Un héros \(rarity.name.fr.lowercased()) invoqué : \(points) points"))
                    }
                }
            } else {
                HStack(spacing: 10) {
                    KitIcon(symbol: "plus.circle.fill", color: .secondary, size: 30)
                    Text(line).font(Kit.body).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .kitCard(padding: 10)
            }
        }
    }

    private var line: String {
        switch theme {
        case .summons: tr("Each hero summoned, more for the rarer.", "Chaque héros invoqué, plus pour les plus rares.")
        case .dungeons: tr("Each dungeon or keep won: as many points as its stage.", "Chaque donjon ou sanctuaire gagné : autant de points que son étape.")
        case .ranks: tr("Each star gained: the new stars squared (4 stars: 16).", "Chaque étoile gagnée : les nouvelles étoiles au carré (4 étoiles : 16).")
        case .arena: tr("Each arena win: 1 point.", "Chaque victoire d'Arène : 1 point.")
        case .gear: tr("Each upgrade won: the level reached (+8: 8).", "Chaque amélioration réussie : le niveau atteint (+8 : 8).")
        case .campaign: tr("Each campaign battle won: 1 point.", "Chaque combat de campagne gagné : 1 point.")
        }
    }
}

/// The four heroes of the month's fusion: the fifth prize gives one, the four together make a legendary.
struct QuestFusionParts: View {
    let store: AccountStore
    let fusion: Fusion
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let account = store.account, given = EventState.prize(4, fusion: fusion, week: (account.towerMonth + 4) % 4).heroes.first
        let named = fusion.parts.contains { account.index.contains($0) }
        VStack(alignment: .leading, spacing: 8) {
            KitSection(text: tr("The month's fusion", "La fusion du mois"))
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(Array(fusion.parts.enumerated()), id: \.element) { k, kind in
                        if k > 0 { Spacer(minLength: 4) }
                        if let data = Roster.byID[kind] {
                            let owned = account.heroes.first { $0.kind == kind }, known = account.index.contains(kind)
                            VStack(spacing: named ? 2 : 6) {
                                HeroCard(data: data, hero: owned, width: 80, showsName: named, badge: kind == given ? tr("Prize 5", "Prix 5") : nil, isUnknown: !known)
                                HStack(spacing: 3) {
                                    Image(systemName: owned == nil ? "circle.dashed" : "checkmark.circle.fill").font(.system(size: 10, weight: .bold))
                                    Text(owned == nil ? tr("Missing", "Manquant") : tr("Yours", "À toi")).font(Kit.small)
                                }
                                .foregroundStyle(owned == nil ? Color.secondary : Kit.better)
                            }
                        }
                    }
                }
                .padding(.top, 8)
                Divider().opacity(0.5)
                Button { navigator.go(.summon, .fusion) } label: {
                    HStack(spacing: 6) {
                        Text(tr("See the fusion", "Voir la fusion")).font(Kit.strong)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .kitCard()
        }
    }
}

// MARK: Journal

/// All that happened, the latest first, day by day. Battles in a row at the same place are told once; the last ones can be
/// watched again.
struct JournalPage: View {
    let store: AccountStore
    let stage: StageModel
    @Environment(Navigator.self) private var navigator

    /// A line of the journal, or several battles in a row at the same place.
    enum Line: Identifiable {
        /// A line, or the same line several times in a row (`count`, from `first` to the latest).
        case entry(Entry, count: Int, first: Entry)
        case battle(HomeBattle)
        case battles(key: String, won: Int, lost: Int, first: Entry, last: Entry)

        var id: Int {
            switch self {
            case .entry(let e, _, _): e.id
            case .battle(let b): b.id
            case .battles(_, _, _, _, let last): last.id
            }
        }
    }

    private var days: [(day: String, lines: [Line])] {
        let account = store.account
        let matched = Dictionary(uniqueKeysWithValues: HomeBattle.latest(store).filter { $0.index != nil }.map { ($0.entry.id, $0) })
        var out: [(day: String, lines: [Line])] = []
        for entry in account.journal.reversed() {
            let day = Moment.of(entry.date, calendar: store.calendar).day
            if out.last?.day != day { out.append((day, [])) }
            var lines = out[out.count - 1].lines
            if case .battle(let key, let won, _) = entry.kind {
                if let battle = matched[entry.id] {
                    lines.append(.battle(battle))
                } else if case .battles(let k, let w, let l, _, let last)? = lines.last, k == key {
                    lines[lines.count - 1] = .battles(key: k, won: w + (won ? 1 : 0), lost: l + (won ? 0 : 1), first: entry, last: last)
                } else {
                    lines.append(.battles(key: key, won: won ? 1 : 0, lost: won ? 0 : 1, first: entry, last: entry))
                }
            } else {
                if case .entry(let latest, let count, _)? = lines.last, latest.kind == entry.kind {
                    lines[lines.count - 1] = .entry(latest, count: count + 1, first: entry)
                } else {
                    lines.append(.entry(entry, count: 1, first: entry))
                }
            }
            out[out.count - 1].lines = lines
        }
        return out
    }

    var body: some View {
        let days = days
        PageFrame(title: tr("Journal", "Journal"),
                  purpose: tr("What your heroes went through, the latest first. The last battles can be watched again.", "Ce que tes héros ont vécu, le plus récent en premier. Les derniers combats peuvent être revus.")) {
            if days.isEmpty {
                HStack(spacing: 10) {
                    KitIcon(symbol: "book.pages", color: .secondary)
                    Text(tr("Nothing yet: battles, summons and rewards are written here as they happen.", "Rien pour l'instant : combats, invocations et récompenses s'écrivent ici au fil de l'eau."))
                        .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .kitCard()
            }
            LazyVStack(alignment: .leading, spacing: 8) {
                ForEach(days, id: \.day) { part in
                    KitSection(text: dayName(part.day), trailing: tr("\(part.lines.count) lines", "\(part.lines.count) lignes")).padding(.top, 4)
                    VStack(spacing: 0) {
                        ForEach(Array(part.lines.enumerated()), id: \.element.id) { k, line in
                            if k > 0 { Divider().opacity(0.5).padding(.leading, 46).padding(.trailing, Kit.padding) }
                            row(line)
                        }
                    }
                    .kitCard(padding: 0)
                }
            }
        }
    }

    @ViewBuilder private func row(_ line: Line) -> some View {
        switch line {
        case .battle(let battle):
            HomeBattleRow(battle: battle, store: store) {
                if let fought = battle.fought { stage.watch(fought) }
                navigator.go(.home)
            }
        case .battles(let key, let won, let lost, let first, let last):
            let spot = HomeSpot.of(key, fought: nil, account: store.account)
            HStack(spacing: 10) {
                KitIcon(symbol: "flag.2.crossed.fill", color: .secondary, size: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(won + lost == 1 ? spot.sentence : "\(won + lost) × \(spot.sentence)").font(Kit.body).lineLimit(1).truncationMode(.tail)
                    HStack(spacing: 10) {
                        if won > 0 { outcome(tr("\(won) won", won > 1 ? "\(won) gagnés" : "\(won) gagné"), "checkmark", Kit.better) }
                        if lost > 0 { outcome(tr("\(lost) lost", lost > 1 ? "\(lost) perdus" : "\(lost) perdu"), "xmark", Kit.worse) }
                    }
                }
                Spacer(minLength: 4)
                Text(time(first.date, last.date)).font(Kit.figure(11)).foregroundStyle(.secondary).fixedSize()
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
        case .entry(let entry, let count, let first):
            let words = HomeEntryWords(entry, store)
            HStack(spacing: 10) {
                Group {
                    if let kind = words.hero, let data = Roster.byID[kind] {
                        Face(kind: kind, size: 26).frame(width: 26, height: 26)
                    } else {
                        KitIcon(symbol: words.symbol, color: words.color, size: 26)
                    }
                }
                .frame(width: 26)
                Text(count > 1 ? "\(count) × \(words.text)" : words.text).font(Kit.body).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Text(time(first.date, entry.date)).font(Kit.figure(11)).foregroundStyle(.secondary).fixedSize()
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
        }
    }

    /// Won or lost, with its sign: never the color alone.
    private func outcome(_ text: String, _ symbol: String, _ color: Color) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).font(.system(size: 8.5, weight: .bold))
            Text(text).font(Kit.small)
        }
        .foregroundStyle(color)
    }

    private func dayName(_ day: String) -> String {
        let today = Moment.of(store.now, calendar: store.calendar).day
        let yesterday = Moment.of(store.now.addingTimeInterval(-86_400), calendar: store.calendar).day
        if day == today { return tr("Today", "Aujourd'hui") }
        if day == yesterday { return tr("Yesterday", "Hier") }
        return DayText.full(day)
    }

    private func clock(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Lang.current.locale
        formatter.setLocalizedDateFormatFromTemplate("jmm")
        return formatter.string(from: date)
    }

    /// "14:05" for one, "13:20 to 14:05" for several.
    private func time(_ from: Date, _ to: Date) -> String {
        let a = clock(from), b = clock(to)
        return a == b ? a : tr("\(a) to \(b)", "\(a) à \(b)")
    }
}
