import SwiftUI

/// What a window is heading to: its colors and words never go one without the other.
struct LimitMood {
    let color: Color
    let symbol: String
    /// When it will be full at this pace, if that is before it starts again.
    let fullIn: TimeInterval?

    init(_ window: LimitWindow, now: Date) {
        var full: TimeInterval?
        if let reset = window.reset, let span = window.span, reset > now, window.used > 0, window.used < 100 {
            let left = reset.timeIntervalSince(now), spent = max(60, span - left), rest = (100 - window.used) / window.used * spent
            // Too early to tell anything in the first twentieth.
            if spent > span / 20, rest < left { full = rest }
        }
        fullIn = full
        (color, symbol) = window.used >= 90 ? (Ink.coal, "exclamationmark.triangle.fill") : window.used >= 70 || full != nil ? (Ink.lantern, "flame.fill") : (Ink.tide, "checkmark.circle.fill")
    }
}

extension LimitWindow {
    var name: String {
        switch kind {
        case .session: tr("5 hours", "5 heures")
        case .week: tr("Week", "Semaine")
        case .month: tr("Month", "Mois")
        case .credits: tr("Credits", "Crédits")
        case .named(let name):
            // Two windows of the same models: their length tells them apart.
            switch span {
            case .some(..<86400): tr("\(name), 5 hours", "\(name), 5 heures")
            case .some(..<864_000): tr("\(name), week", "\(name), semaine")
            default: name
            }
        }
    }
}

/// One window: how much is gone, a mark where a steady pace would be, and when it starts again.
struct LimitRow: View {
    let window: LimitWindow
    /// Half the width: no sentence, only the time left.
    var isShort = false
    @Environment(\.frozen) private var frozen

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            let now = frozen ?? timeline.date, mood = LimitMood(window, now: now), left = window.reset.map { max(0, $0.timeIntervalSince(now)) }
            VStack(alignment: .leading, spacing: isShort ? 2 : 3) {
                HStack(alignment: .firstTextBaseline, spacing: isShort ? 5 : 6) {
                    Image(systemName: mood.symbol).font(.system(size: isShort ? 9 : 10)).foregroundStyle(mood.color)
                    Text(window.name).font(Letters.display).lineLimit(1)
                    Text(Numbers.percent(window.used)).font(Letters.display).foregroundStyle(mood.color)
                    Spacer(minLength: 4)
                    Text(isShort ? left.map { Numbers.duration($0) } ?? "" : left.map { tr("starts again in \(Numbers.duration($0))", "repart dans \(Numbers.duration($0))") } ?? tr("starts with your next prompt", "part à ton prochain prompt")).font(.system(size: 11.5)).foregroundStyle(Ink.ash).monospacedDigit().lineLimit(1)
                }
                Gauge(value: window.used / 100, color: mood.color, height: isShort ? 5 : 8)
                    .overlay {
                        if let left, let span = window.span, span > 0, left < span {
                            GeometryReader { space in Capsule().fill(Ink.bone).frame(width: 2, height: isShort ? 9 : 14).position(x: space.size.width * (1 - left / span), y: isShort ? 2.5 : 4) }.help(tr("Where a steady pace would be", "Là où tu serais à un rythme régulier"))
                        }
                    }
                if !isShort, let full = mood.fullIn { Text(tr("At this pace, full in \(Numbers.duration(full)).", "À ce rythme, pleine dans \(Numbers.duration(full)).")).font(.system(size: 11.5)).foregroundStyle(mood.color) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Capsules side by side, the chosen one lit: a tool, or an account. A dot marks the account worked with last.
struct LimitTabs: View {
    struct Item: Identifiable {
        let id: String
        let title: String
        var isMarked = false
    }

    let items: [Item]
    let selected: String?
    let pick: (String) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(items) { item in
                    let isOn = item.id == selected
                    Button { withAnimation(.easeOut(duration: 0.15)) { pick(item.id) } } label: {
                        HStack(spacing: 5) {
                            if item.isMarked { Circle().fill(isOn ? Ink.pit : Ink.lantern).frame(width: 5, height: 5) }
                            Text(item.title).font(Letters.figure(13.5)).lineLimit(1).fixedSize()
                        }
                        .foregroundStyle(isOn ? Ink.pit : Ink.ash).padding(.horizontal, 11).frame(height: 24)
                        .background(isOn ? Ink.bone : Ink.ledge, in: Capsule()).contentShape(Capsule())
                    }
                    .buttonStyle(.plain).accessibilityAddTraits(isOn ? .isSelected : [])
                    .help(item.isMarked ? tr("The one you worked with last: the menu bar follows it", "Celui avec lequel tu as travaillé en dernier : la barre des menus le suit") : "")
                }
            }
        }
        .scrollIndicators(.never).scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }
}

/// The official limits of every account, or the way to turn them on. One tool at a time, one account at a time, as Tokedex
/// shows them.
struct LimitCard: View {
    let limits: LimitKeeper
    let settings: AppSettings
    let meter: TokenMeter
    /// On the first page: the accounts at work, the two windows that count, once they are on. Nothing is proposed there.
    var isShort = false
    @Environment(Navigator.self) private var navigator

    private var names: [String: String] { meter.names }

    /// The account followed when nothing was picked: the one worked with last, else the fullest.
    static func tracked(_ groups: [LimitGroup], _ shares: ClaudeShares) -> LimitGroup? {
        groups.first { $0.id == shares.latest } ?? groups.max { ($0.windows.first { $0.kind == .session }?.used ?? -1) < ($1.windows.first { $0.kind == .session }?.used ?? -1) }
    }

    private func title(_ group: LimitGroup) -> String { group.account ?? names[group.tool] ?? group.tool }

    var body: some View {
        if !settings.readsLimits {
            if !isShort { invitation }
        } else if isShort {
            short
        } else {
            full
        }
    }

    // MARK: On the first page

    @ViewBuilder private var short: some View {
        let shown = limits.groups.filter { $0.windows.contains { $0.used > 0 } || $0.problem == .needsPermission }
        if !shown.isEmpty {
            let tracked = LimitCard.tracked(shown, meter.claudeShares), chosen = shown.first { $0.id == navigator.limitGroup } ?? tracked ?? shown[0]
            VStack(alignment: .leading, spacing: 8) {
                if shown.count > 1 { LimitTabs(items: shown.map { .init(id: $0.id, title: title($0), isMarked: $0.id == meter.claudeShares.latest) }, selected: chosen.id) { navigator.limitGroup = $0 } }
                let windows = chosen.windows.filter { $0.kind == .session || $0.kind == .week }
                if !windows.isEmpty { HStack(spacing: 14) { ForEach(windows) { LimitRow(window: $0, isShort: true) } } }
                if chosen.problem == .needsPermission { trouble(.needsPermission, chosen) }
            }
        }
    }

    // MARK: On the statistics page

    private var full: some View {
        let groups = limits.groups, tools = groups.map(\.tool).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        let picked = groups.first { $0.id == navigator.limitGroup } ?? LimitCard.tracked(groups, meter.claudeShares) ?? groups.first
        let tool = picked?.tool ?? tools.first, mates = groups.filter { $0.tool == tool }
        return VStack(alignment: .leading, spacing: 8) {
            Heading(tr("Official limits", "Limites officielles")) {
                HStack(spacing: 6) {
                    Button(tr("Accounts", "Comptes")) { navigator.open(.accounts) }.buttonStyle(.stone(.quiet))
                    Button(limits.isReading ? tr("Reading...", "Lecture...") : tr("Refresh", "Actualiser")) { Task { await limits.refresh(byHand: needsHand) } }.buttonStyle(.stone(.quiet)).disabled(limits.isReading)
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                if groups.isEmpty { Text(limits.isReading ? tr("Asking for your limits...", "Je demande tes limites...") : tr("No account with limits was found on this Mac.", "Aucun compte avec des limites n'a été trouvé sur ce Mac.")).foregroundStyle(Ink.ash) }
                if tools.count > 1 { LimitTabs(items: tools.map { .init(id: $0, title: names[$0] ?? $0) }, selected: tool) { id in navigator.limitGroup = groups.first { $0.tool == id }.map { LimitCard.tracked(groups.filter { $0.tool == id }, meter.claudeShares)?.id ?? $0.id } } }
                if mates.count > 1 { LimitTabs(items: mates.map { .init(id: $0.id, title: title($0), isMarked: $0.id == meter.claudeShares.latest) }, selected: picked?.id) { navigator.limitGroup = $0 } }
                if let picked { detail(picked, isOneOfMany: mates.count > 1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading).slab(padding: 14)
            if tool == "claude_code", mates.count > 1, meter.claudeShares.unattributed.monthTokens > 0 {
                Text(tr("\(Numbers.short(meter.claudeShares.unattributed.monthTokens)) tokens this month belong to no account: print mode, the SDK, or sessions older than their history.", "\(Numbers.short(meter.claudeShares.unattributed.monthTokens)) tokens ce mois-ci n'appartiennent à aucun compte : mode print, SDK, ou sessions plus vieilles que leur historique."))
                    .font(Letters.small).foregroundStyle(Ink.dust).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func detail(_ group: LimitGroup, isOneOfMany: Bool) -> some View {
        let share = meter.claudeShares.byAccount[group.id], block = meter.claudeShares.blocks[group.id]
        return VStack(alignment: .leading, spacing: 9) {
            let who = [group.plan, group.account].compactMap { $0 }
            if !who.isEmpty { Text(who.joined(separator: " · ")).font(Letters.figure(13.5)).foregroundStyle(Ink.ash).lineLimit(1) }
            if isOneOfMany, let share, !share.isEmpty {
                HStack(spacing: 16) {
                    sum(tr("Today", "Aujourd'hui"), share.todayTokens, share.todayCost)
                    sum(tr("This month", "Ce mois-ci"), share.monthTokens, share.monthCost)
                    Spacer(minLength: 0)
                }
            }
            ForEach(group.windows) { LimitRow(window: $0) }
            if let block, block.totalTokens > 0 {
                HStack(spacing: 6) {
                    Text(tr("5-hour block under way", "Bloc de 5 heures en cours")).foregroundStyle(Ink.ash)
                    Text(Numbers.short(block.totalTokens)).font(Letters.display)
                    Spacer(minLength: 0)
                }
                .font(.system(size: 12))
            }
            if let problem = group.problem { trouble(problem, group) }
        }
    }

    private func sum(_ name: String, _ tokens: Int, _ cost: UsageCost) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(name).font(.system(size: 12)).foregroundStyle(Ink.ash)
            Text(Numbers.short(tokens)).font(Letters.display)
            if cost.coverage.hasKnown, cost.amount > 0 { Text(DayText.money(cost.amount)).font(.system(size: 11.5)).foregroundStyle(Ink.ash) }
        }
    }

    /// The keychain is only opened again when a login is missing: whoever answered once is left alone.
    private var needsHand: Bool { limits.groups.isEmpty || limits.groups.contains { $0.problem == .needsPermission || $0.problem == .expired } }

    private var invitation: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "gauge.with.dots.needle.67percent").font(.system(size: 16)).foregroundStyle(Ink.tide)
                Text(tr("See your limits (5 hours and week)", "Voir tes limites (5 heures et semaine)")).font(Letters.display)
                Spacer(minLength: 0)
            }
            Text(tr("The game uses the login of your tools, the one in your Mac's keychain for Claude Code, to ask for your limits and nothing else. macOS will ask you to allow it.", "Le jeu se sert de la connexion de tes outils, celle du trousseau du Mac pour Claude Code, pour demander tes limites et rien d'autre. macOS va te demander l'autorisation."))
                .font(.system(size: 12)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
            Button(tr("Show my limits", "Afficher mes limites")) {
                settings.readsLimits = true
                Task { await limits.refresh(byHand: true) }
            }
            .buttonStyle(.stone(.main, wide: true))
        }
        .slab(padding: 14)
    }

    private func trouble(_ problem: LimitProblem, _ group: LimitGroup) -> some View {
        let text = switch problem {
        case .needsPermission where group.tool == "claude_code": tr("macOS has to let the game in. With a key, never again.", "macOS doit laisser entrer le jeu. Avec une clé, plus jamais.")
        case .needsPermission: tr("macOS has to let the game read this login.", "macOS doit laisser le jeu lire cette connexion.")
        case .expired: tr("This login has expired: use the tool once, then refresh.", "Cette connexion a expiré : sers-toi de l'outil une fois, puis actualise.")
        case .unreachable: tr("No answer. The last known values are shown.", "Pas de réponse. Les dernières valeurs connues sont affichées.")
        case .rateLimited(let until): until.map { tr("Asked too often: next try at \(LimitCard.hour($0)).", "Demandé trop souvent : prochain essai à \(LimitCard.hour($0)).") } ?? tr("Asked too often: it will try again later.", "Demandé trop souvent : nouvel essai plus tard.")
        }
        return HStack(spacing: 6) {
            Image(systemName: "info.circle").font(.system(size: 10)).foregroundStyle(Ink.coal)
            Text(text).font(.system(size: 11.5)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
            if problem == .needsPermission {
                Spacer(minLength: 4)
                if group.tool == "claude_code" { Button(tr("Key", "Clé")) { navigator.open(.accounts) }.buttonStyle(.stone).fixedSize() }
                Button(tr("Allow", "Autoriser")) { Task { await limits.refresh(byHand: true, tool: group.tool) } }.buttonStyle(.stone).fixedSize()
            }
        }
    }

    private static func hour(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Lang.current.locale
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: date)
    }
}
