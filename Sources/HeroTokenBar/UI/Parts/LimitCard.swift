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

/// The official limits of every account, or the way to turn them on.
struct LimitCard: View {
    let limits: LimitKeeper
    let settings: AppSettings
    let names: [String: String]
    /// On the first page: the two windows that count, once they are on. Nothing is proposed there.
    var isShort = false

    var body: some View {
        if !settings.readsLimits {
            if !isShort { invitation }
        } else if isShort {
            // Only the accounts at work: the others are on the statistics page.
            let shown = limits.groups.filter { $0.windows.contains { $0.used > 0 } || $0.problem == .needsPermission }.prefix(2)
            if !shown.isEmpty { VStack(alignment: .leading, spacing: 7) { ForEach(shown) { group in strip(group, isNamed: shown.count > 1) } } }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Heading(tr("Official limits", "Limites officielles")) {
                    Button(limits.isReading ? tr("Reading...", "Lecture...") : tr("Refresh", "Actualiser")) { Task { await limits.refresh(byHand: needsHand) } }.buttonStyle(.stone(.quiet)).disabled(limits.isReading)
                }
                VStack(alignment: .leading, spacing: 14) {
                    if limits.groups.isEmpty { Text(limits.isReading ? tr("Asking for your limits...", "Je demande tes limites...") : tr("No account with limits was found on this Mac.", "Aucun compte avec des limites n'a été trouvé sur ce Mac.")).foregroundStyle(Ink.ash) }
                    ForEach(limits.groups) { content($0) }
                }
                .frame(maxWidth: .infinity, alignment: .leading).slab(padding: 14)
            }
        }
    }

    /// The keychain is only opened again when a login is missing: whoever answered once is left alone.
    private var needsHand: Bool { limits.groups.isEmpty || limits.groups.contains { $0.problem == .needsPermission || $0.problem == .expired } }

    private var invitation: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "gauge.with.dots.needle.67percent").font(.system(size: 16)).foregroundStyle(Ink.tide)
                Text(tr("See your 5-hour and weekly limits", "Voir tes limites 5 heures et semaine")).font(Letters.display)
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

    /// An account in one row: its two windows side by side.
    private func strip(_ group: LimitGroup, isNamed: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            if isNamed { Text([names[group.tool] ?? group.tool, group.account].compactMap { $0 }.joined(separator: ", ")).font(Letters.figure(12)).foregroundStyle(Ink.dust).lineLimit(1) }
            let windows = group.windows.filter { $0.kind == .session || $0.kind == .week }
            if !windows.isEmpty { HStack(spacing: 14) { ForEach(windows) { LimitRow(window: $0, isShort: true) } } }
            if group.problem == .needsPermission { trouble(.needsPermission, group) }
        }
    }

    private func content(_ group: LimitGroup) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text(names[group.tool] ?? group.tool).font(Letters.figure(14)).foregroundStyle(Ink.ash)
                if let account = group.account { Text(account).font(Letters.figure(13)).foregroundStyle(Ink.bone).padding(.horizontal, 7).frame(height: 18).background(Ink.ledge, in: Capsule()) }
            }
            ForEach(group.windows) { LimitRow(window: $0) }
            if let problem = group.problem { trouble(problem, group) }
        }
    }

    private func trouble(_ problem: LimitProblem, _ group: LimitGroup) -> some View {
        let text = switch problem {
        case .needsPermission: tr("macOS has to let the game read this login.", "macOS doit laisser le jeu lire cette connexion.")
        case .expired: tr("This login has expired: use the tool once, then refresh.", "Cette connexion a expiré : sers-toi de l'outil une fois, puis actualise.")
        case .unreachable: tr("No answer. The last known values are shown.", "Pas de réponse. Les dernières valeurs connues sont affichées.")
        case .rateLimited(let until): until.map { tr("Asked too often: next try at \(LimitCard.hour($0)).", "Demandé trop souvent : prochain essai à \(LimitCard.hour($0)).") } ?? tr("Asked too often: it will try again later.", "Demandé trop souvent : nouvel essai plus tard.")
        }
        return HStack(spacing: 6) {
            Image(systemName: "info.circle").font(.system(size: 10)).foregroundStyle(Ink.coal)
            Text(text).font(.system(size: 11.5)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
            if problem == .needsPermission { Spacer(minLength: 4); Button(tr("Allow", "Autoriser")) { Task { await limits.refresh(byHand: true, tool: group.tool) } }.buttonStyle(.stone).fixedSize() }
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
