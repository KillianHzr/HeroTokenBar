import SwiftUI

/// Every token, by week, month or year: how many, through what, at what price, and what the team made of them.
struct TokensPage: View {
    let store: GameStore
    let meter: TokenMeter
    let limits: LimitKeeper
    let settings: AppSettings
    @State private var span = TokenReport.Span.month
    @State private var back = 0
    @State private var picked: String?

    init(store: GameStore, meter: TokenMeter, limits: LimitKeeper, settings: AppSettings, span: TokenReport.Span = .month) {
        self.store = store
        self.meter = meter
        self.limits = limits
        self.settings = settings
        _span = State(initialValue: span)
    }

    var body: some View {
        let report = TokenReport(meter.book, deeds: store.save.deeds, span: span, back: back, today: Date()), colors = ToolInk.colors(meter)
        PageFrame(title: tr("My statistics", "Mes statistiques"), scene: "call", topic: .tokens) {
            Choice(options: [(TokenReport.Span.week, tr("Week", "Semaine")), (.month, tr("Month", "Mois")), (.year, tr("Year", "Année"))], selection: Binding { span } set: { span = $0; back = 0; picked = nil })
            if meter.book.days.isEmpty {
                EmptyState(symbol: "flame", title: tr("Nothing burnt yet", "Rien de brûlé pour l'instant"), line: tr("Claude Code, Codex, Gemini, Cursor, Copilot and others are read on their own, from their local logs. Work as usual.", "Claude Code, Codex, Gemini, Cursor, Copilot et d'autres sont lus tout seuls, dans leurs journaux locaux. Travaille comme d'habitude."))
            } else {
                summary(report, colors)
                LimitCard(limits: limits, settings: settings, names: meter.names)
                deeds(report)
                if report.use.total > 0 {
                    tools(report, colors)
                    kinds(report.use)
                    models(report.use)
                }
                history
            }
            Text(tr("Everything is read on this Mac and stays on it. Cursor alone keeps its counts on its own server: it is asked there, with your session.",
                    "Tout est lu sur ce Mac et y reste. Seul Cursor garde ses comptes sur son propre serveur : on l'interroge là-bas, avec ta session."))
                .font(Letters.small).foregroundStyle(Ink.dust).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// What is there is never told to be nothing.
    static func percent(_ share: Double, digits: Int = 0) -> String {
        let least = pow(10, -Double(digits))
        return share > 0 && share * 100 < least ? "< " + Numbers.percent(least, digits: digits) : Numbers.percent(share * 100, digits: digits)
    }

    // MARK: The period

    private func title(_ report: TokenReport) -> String {
        switch span {
        case .week: "\(DayText.text(report.first, "dMMM")) - \(DayText.text(report.last, "dMMM"))"
        case .month: DayText.full(String(report.first.prefix(7)))
        case .year: String(report.first.prefix(4))
        }
    }

    private func summary(_ report: TokenReport, _ colors: [String: Color]) -> some View {
        let bar = report.bars.first { $0.id == picked }, use = bar?.use ?? report.use, oldest = meter.book.days.keys.min() ?? ""
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                RoundButton(symbol: "chevron.left", label: tr("Before", "Avant"), size: 26) { back += 1; picked = nil }.disabled(report.first <= oldest).opacity(report.first <= oldest ? 0.3 : 1)
                Spacer()
                Text(bar.map { DayText.full($0.id) } ?? title(report)).font(Letters.display)
                Spacer()
                RoundButton(symbol: "chevron.right", label: tr("After", "Après"), size: 26) { back -= 1; picked = nil }.disabled(back == 0).opacity(back == 0 ? 0.3 : 1)
            }
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(Numbers.short(use.total)).font(Letters.depth).monospacedDigit().frame(height: 56)
                    Text(Numbers.full(use.total) + " tokens").font(.system(size: 12)).foregroundStyle(Ink.ash)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    if let cost = use.cost { Text(DayText.money(cost)).font(Letters.figure(26)); Text(tr("at list price", "au tarif public")).font(Letters.small).foregroundStyle(Ink.ash) }
                    if bar == nil, let change = report.change { ChangeChip(change: change, span: span) }
                }
            }
            TokenBars(report: report, colors: colors, picked: $picked)
            if let bar, !bar.deeds.isNothing {
                DeedsRow(deeds: bar.deeds)
            } else if let forecast = report.forecast {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.right.to.line").font(.system(size: 10)).foregroundStyle(Ink.dust)
                    Text(span == .week ? tr("At this pace: \(Numbers.short(forecast)) by the end of the week", "À ce rythme : \(Numbers.short(forecast)) à la fin de la semaine") : span == .month ? tr("At this pace: \(Numbers.short(forecast)) by the end of the month", "À ce rythme : \(Numbers.short(forecast)) à la fin du mois") : tr("At this pace: \(Numbers.short(forecast)) by the end of the year", "À ce rythme : \(Numbers.short(forecast)) à la fin de l'année"))
                }
                .font(.system(size: 12)).foregroundStyle(Ink.ash)
            }
        }
        .slab(padding: 14)
    }

    private func deeds(_ report: TokenReport) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Heading(tr("What your team made of them", "Ce que ton équipe en a fait"))
            VStack(alignment: .leading, spacing: 10) {
                DeedsRow(deeds: report.deeds, isEmpty: tr("Nothing told for this period: the game was not there yet.", "Rien de noté sur cette période : le jeu n'était pas encore là."))
                HStack(spacing: 8) {
                    Image(systemName: "flame.fill").font(.system(size: 12)).foregroundStyle(Ink.lantern)
                    Text(tr("\(Numbers.short(store.guild.delve.cost)) tokens open a room. The more you usually burn, the more a room costs, but a big day always goes further.", "\(Numbers.short(store.guild.delve.cost)) tokens ouvrent une salle. Plus tu brûles d'habitude, plus elle coûte, mais une grosse journée mène toujours plus loin."))
                        .font(.system(size: 12)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                }
            }
            .slab(padding: 14)
        }
    }

    // MARK: Where they went

    private func tools(_ report: TokenReport, _ colors: [String: Color]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Heading(tr("Tools", "Outils"))
            VStack(spacing: 11) {
                ForEach(report.tools, id: \.id) { tool in
                    ShareRow(name: meter.names[tool.id] ?? tool.id, share: Double(tool.use.total) / Double(max(1, report.use.total)), tokens: tool.use.total, cost: tool.use.cost, color: colors[tool.id] ?? Ink.lantern)
                }
            }
            .slab(padding: 14)
        }
    }

    private func kinds(_ use: TokenBook.Use) -> some View {
        let parts: [(String, Int, Color, String)] = [
            (tr("Cache read", "Cache relu"), use.cacheRead, Color(hex: 0x3F86E0), tr("what it already knew", "ce qu'il savait déjà")),
            (tr("Cache written", "Cache écrit"), use.cacheWrite, Ink.tide, tr("what it will remember", "ce qu'il va retenir")),
            (tr("Input", "Entrée"), use.input, Ink.bone, tr("your prompts and files", "tes prompts et tes fichiers")),
            (tr("Output", "Sortie"), use.output, Ink.lantern, tr("what it wrote", "ce qu'il a écrit")),
        ]
        let known = max(1, parts.reduce(0) { $0 + $1.1 })
        return VStack(alignment: .leading, spacing: 8) {
            Heading(tr("What they are made of", "De quoi ils sont faits"))
            VStack(alignment: .leading, spacing: 10) {
                GeometryReader { space in
                    HStack(spacing: 2) { ForEach(parts, id: \.0) { part in if part.1 > 0 { Rectangle().fill(part.2).frame(width: max(3, (space.size.width - 6) * CGFloat(part.1) / CGFloat(known))) } } }
                }
                .frame(height: 16).clipShape(Capsule())
                ForEach(parts, id: \.0) { part in
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 3).fill(part.2).frame(width: 11, height: 11)
                        Text(part.0).font(Letters.display)
                        Text(part.3).font(.system(size: 11.5)).foregroundStyle(Ink.dust).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(TokensPage.percent(Double(part.1) / Double(known), digits: 1)).font(.system(size: 12)).foregroundStyle(Ink.ash)
                        Text(Numbers.short(part.1)).font(Letters.display).frame(width: 56, alignment: .trailing)
                    }
                }
            }
            .slab(padding: 14)
        }
    }

    @ViewBuilder private func models(_ use: TokenBook.Use) -> some View {
        let named = Dictionary(use.models.map { (ModelName.short($0.key), $0.value) }, uniquingKeysWith: +).sorted { ($0.value, $1.key) > ($1.value, $0.key) }, known = max(1, named.reduce(0) { $0 + $1.value })
        if !named.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Heading(tr("Models", "Modèles"))
                VStack(spacing: 11) { ForEach(named.prefix(6), id: \.key) { ShareRow(name: $0.key, share: Double($0.value) / Double(known), tokens: $0.value, color: Ink.essence) } }.slab(padding: 14)
            }
        }
    }

    // MARK: Since the beginning

    private var history: some View {
        let records = meter.book.records(today: LocalUsageReader.todayKey())
        return VStack(alignment: .leading, spacing: 8) {
            Heading(tr("The last six months", "Les six derniers mois")) { Text(tr("\(Numbers.short(records.total)) known in all", "\(Numbers.short(records.total)) connus en tout")).font(Letters.figure(14)).foregroundStyle(Ink.ash) }
            VStack(alignment: .leading, spacing: 12) {
                HeatMap(book: meter.book)
                HStack(alignment: .top, spacing: 0) {
                    if let best = records.best { fact(Numbers.short(best.tokens), tr("best day, \(DayText.text(best.day, "dMMM"))", "record, le \(DayText.text(best.day, "dMMM"))")) }
                    fact(tr("\(records.streak) d", "\(records.streak) j"), tr("in a row now", "d'affilée en ce moment"))
                    fact(tr("\(records.bestStreak) d", "\(records.bestStreak) j"), tr("longest streak", "plus longue série"))
                    fact("\(records.activeDays)", tr("days of work", "jours de travail"))
                }
            }
            .slab(padding: 14)
        }
    }

    private func fact(_ value: String, _ name: String) -> some View {
        VStack(spacing: 0) { Text(value).font(Letters.figure(20)); Text(name).font(Letters.figure(12)).foregroundStyle(Ink.ash).multilineTextAlignment(.center) }.frame(maxWidth: .infinity)
    }
}

/// More or less than before: a sign, an arrow and a color, never the color alone.
private struct ChangeChip: View {
    let change: Double
    let span: TokenReport.Span

    var body: some View {
        let isMore = change >= 1
        HStack(spacing: 4) {
            Image(systemName: isMore ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill").font(.system(size: 8))
            Text(change >= 10 ? "×\(Numbers.short(change))" : Numbers.signedPercent((change - 1) * 100, digits: 0)).font(Letters.display)
        }
        .foregroundStyle(isMore ? Ink.tide : Ink.coal).padding(.horizontal, 9).frame(height: 23).background(Ink.slab, in: Capsule())
        .help(span == .week ? tr("Against the same days of the week before", "Par rapport aux mêmes jours de la semaine d'avant") : span == .month ? tr("Against the same days of the month before", "Par rapport aux mêmes jours du mois d'avant") : tr("Against the same days of the year before", "Par rapport aux mêmes jours de l'année d'avant"))
    }
}

/// A part of the whole: its name, its bar, its weight.
private struct ShareRow: View {
    let name: String
    let share: Double
    let tokens: Int
    var cost: Double?
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(name).font(Letters.display).lineLimit(1)
                Text(TokensPage.percent(share)).font(.system(size: 12)).foregroundStyle(Ink.ash)
                Spacer(minLength: 4)
                if let cost, cost > 0 { Text(DayText.money(cost)).font(.system(size: 12)).foregroundStyle(Ink.ash) }
                Text(Numbers.short(tokens)).font(Letters.display)
            }
            Gauge(value: share, color: color, height: 7)
        }
    }
}

/// Twenty-six weeks, a square a day: the brighter, the more was burnt.
struct HeatMap: View {
    let book: TokenBook
    private static let weeks = 26

    var body: some View {
        let calendar = LocalUsageReader.gregorianCalendar(), formatter = LocalUsageReader.localDayFormatter(), today = formatter.string(from: Date())
        let start = calendar.date(byAdding: .weekOfYear, value: 1 - HeatMap.weeks, to: LocalUsageReader.startOfWeek(Date())) ?? Date()
        let days = (0..<HeatMap.weeks * 7).map { formatter.string(from: calendar.date(byAdding: .day, value: $0, to: start) ?? start) }
        // Against a good day, not the single best one: an odd record would leave all the others dark.
        let busy = days.map { book.use($0).total }.filter { $0 > 0 }.sorted(), top = Double(max(1, busy.isEmpty ? 1 : busy[busy.count * 9 / 10]))
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 3) {
                ForEach(0..<HeatMap.weeks, id: \.self) { week in
                    VStack(spacing: 3) {
                        ForEach(0..<7, id: \.self) { day in
                            let key = days[week * 7 + day], total = book.use(key).total
                            RoundedRectangle(cornerRadius: 2.5).fill(total > 0 ? Ink.lantern.opacity(0.22 + 0.78 * min(1, Double(total) / top)) : Ink.ledge.opacity(key > today ? 0.25 : 0.7))
                                .aspectRatio(1, contentMode: .fit).overlay { if key == today { RoundedRectangle(cornerRadius: 2.5).strokeBorder(Ink.bone, lineWidth: 1.2) } }
                                .help(key > today ? "" : "\(DayText.full(key)): \(Numbers.short(total))")
                        }
                    }
                }
            }
            HStack(spacing: 0) {
                ForEach(0..<HeatMap.weeks, id: \.self) { week in
                    let key = days[week * 7], isFirst = week == 0 || key.prefix(7) != days[(week - 1) * 7].prefix(7)
                    Text(isFirst && week < HeatMap.weeks - 1 ? DayText.text(key, "MMM") : "").font(Letters.figure(11)).foregroundStyle(Ink.dust).fixedSize().frame(maxWidth: .infinity, alignment: .leading).frame(width: nil, height: 12)
                }
            }
        }
        .accessibilityElement().accessibilityLabel(tr("Tokens day by day over six months", "Tokens jour par jour sur six mois"))
    }
}
