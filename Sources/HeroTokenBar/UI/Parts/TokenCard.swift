import HeroRules
import SwiftUI

/// Colors of the tools, told apart by their light as well as their hue, and always named next to it.
@MainActor
enum ToolInk {
    private static let colors: [Color] = [Ink.lantern, Color(hex: 0x3F86E0), Ink.bone, Color(hex: 0xC4552F), Ink.essence, Color(hex: 0x4F6A8F)]

    /// The most used first: the same order everywhere, whatever the period shown.
    static func colors(_ meter: TokenMeter) -> [String: Color] {
        var totals: [String: Int] = [:]
        for day in meter.book.days.values { for (tool, use) in day { totals[tool, default: 0] += use.total } }
        return Dictionary(uniqueKeysWithValues: totals.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.enumerated().map { ($1.key, colors[$0 % colors.count]) })
    }
}

/// Dates as the book writes them, for people.
enum DayText {
    static func date(_ key: String) -> Date? { LocalUsageReader.localDayFormatter().date(from: key.count == 7 ? key + "-01" : key) }

    static func text(_ key: String, _ format: String) -> String {
        guard let date = date(key) else { return key }
        let formatter = DateFormatter()
        formatter.locale = Lang.current.locale
        formatter.setLocalizedDateFormatFromTemplate(format)
        return formatter.string(from: date)
    }

    /// "Tuesday, December 8", or "December 2026" for a month.
    static func full(_ key: String) -> String {
        let text = key.count == 7 ? text(key, "yMMMM") : text(key, "EEEEdMMMM")
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    /// Every digit of it: a price is not a score.
    static func money(_ cost: Double) -> String {
        let text = cost < 10 ? Numbers.decimal(cost, 2) : cost < 1_000_000 ? Numbers.full(Int(cost.rounded())) : Numbers.short(cost)
        return Lang.current == .fr ? "\(text)\u{00A0}$" : "$\(text)"
    }
}

/// Under the stage, before anything else: what was burnt today, this week and this month. As low as it can be, for the game goes on
/// below; charts, details and what the team made of them are on their own page (`TokensPage`).
struct TokenCard: View {
    let store: AccountStore
    let meter: TokenMeter
    let limits: LimitKeeper
    let settings: AppSettings
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let use = meter.today
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    KitSection(text: tr("Tokens today", "Tokens du jour"))
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(Numbers.short(use.total)).font(Kit.figure(30)).contentTransition(.numericText(value: Double(use.total))).animation(.easeOut(duration: 0.6), value: use.total)
                        if let cost = use.cost, cost > 0 {
                            Text(DayText.money(cost)).font(Kit.small).foregroundStyle(.secondary)
                                .help(tr("At list price. A subscription costs what it costs.", "Au tarif public. Un abonnement coûte ce qu'il coûte."))
                        }
                    }
                }
                Spacer(minLength: 6)
                span(tr("week", "semaine"), .week)
                span(tr("month", "mois"), .month)
                Button { navigator.open(.tokens) } label: {
                    Image(systemName: "chart.bar.fill").font(.system(size: 12, weight: .semibold)).foregroundStyle(Kit.action)
                        .frame(width: 28, height: 28).background(Circle().fill(Kit.action.opacity(0.15))).contentShape(Circle())
                }
                .buttonStyle(.plain).help(tr("My statistics", "Mes statistiques")).accessibilityLabel(tr("My statistics", "Mes statistiques"))
            }
            LimitCard(limits: limits, settings: settings, meter: meter, isShort: true)
        }
        .kitCard()
        .accessibilityElement(children: .contain)
    }

    private func span(_ name: String, _ span: TokenReport.Span) -> some View {
        let use = TokenReport(meter.book, deeds: [:], span: span, back: 0, today: Date()).use
        return VStack(alignment: .trailing, spacing: 0) {
            Text(Numbers.short(use.total)).font(Kit.figure(16)).lineLimit(1)
            Text(name).font(Kit.small).foregroundStyle(.secondary).lineLimit(1)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// What tokens were worth in the game, in a row.
struct DeedsRow: View {
    let deeds: Deeds
    var isEmpty = ""

    var body: some View {
        if deeds.isNothing {
            if !isEmpty.isEmpty { Text(isEmpty).font(.system(size: 12.5)).foregroundStyle(Ink.ash) }
        } else {
            HStack(spacing: 0) {
                fact("figure.fencing", deeds.rooms, deeds.rooms == 1 ? tr("battle", "combat") : tr("battles", "combats"))
                fact("checkmark.seal.fill", deeds.kills, deeds.kills == 1 ? tr("win", "victoire") : tr("wins", "victoires"))
                fact("arrow.up.circle.fill", deeds.bosses, deeds.bosses == 1 ? tr("level", "niveau") : tr("levels", "niveaux"))
                fact("sparkles", deeds.heroes, deeds.heroes == 1 ? tr("summon", "invocation") : tr("summons", "invocations"))
            }
        }
    }

    private func fact(_ symbol: String, _ count: Int, _ name: String) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 5) { Image(systemName: symbol).font(.system(size: 11)).foregroundStyle(count > 0 ? Ink.lantern : Ink.dust); Text(Numbers.short(count)).font(Letters.figure(21)).foregroundStyle(count > 0 ? Ink.bone : Ink.dust) }
            Text(name).font(Letters.figure(12.5)).foregroundStyle(Ink.ash).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }
}

/// A bar a day, or a month of the year: the tools on top of each other, a crown on the days a boss fell.
struct TokenBars: View {
    let report: TokenReport
    let colors: [String: Color]
    var height: CGFloat = 110
    @Binding var picked: String?

    var body: some View {
        let top = max(1, report.bars.map(\.total).max() ?? 1), order = report.tools.map(\.id), isDense = report.bars.count > 12
        HStack(alignment: .bottom, spacing: isDense ? 3 : 8) {
            ForEach(report.bars) { bar in
                VStack(spacing: 3) {
                    Image(systemName: "crown.fill").font(.system(size: isDense ? 6.5 : 9)).foregroundStyle(Ink.gold).opacity(bar.deeds.bosses > 0 ? 1 : 0).fixedSize().frame(width: 4, height: isDense ? 7 : 10)
                    VStack(spacing: 1) {
                        ForEach(order.reversed(), id: \.self) { tool in
                            if let part = bar.tools[tool], part > 0 { Rectangle().fill(colors[tool] ?? Ink.lantern).frame(height: max(1, height * CGFloat(part) / CGFloat(top))) }
                        }
                        if bar.total == 0 { Rectangle().fill(Ink.seam.opacity(bar.isAhead ? 0.45 : 1)).frame(height: 2) }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: isDense ? 2 : 4))
                    .opacity(picked == nil ? (bar.isNow || bar.total == 0 ? 1 : 0.72) : picked == bar.id ? 1 : 0.4)
                    Text(label(bar)).font(Letters.figure(isDense ? 10.5 : 13)).foregroundStyle(bar.isNow ? Ink.lantern : Ink.dust).fixedSize().frame(width: 4, height: 12)
                }
                .frame(minWidth: 0, maxWidth: .infinity).frame(height: height + 28, alignment: .bottom).contentShape(Rectangle())
                .onHover { picked = $0 && bar.total > 0 ? bar.id : picked == bar.id ? nil : picked }
                .accessibilityElement().accessibilityLabel(DayText.full(bar.id)).accessibilityValue(Numbers.short(bar.total))
            }
        }
        .animation(.easeOut(duration: 0.12), value: picked)
    }

    private func label(_ bar: TokenReport.Bar) -> String {
        switch report.span {
        case .week: return DayText.text(bar.id, "EEE")
        case .year: return DayText.text(bar.id, "MMMMM")
        case .month:
            // One a week, and today; never two side by side.
            let day = Int(bar.id.suffix(2)) ?? 0, now = report.bars.first(where: \.isNow).flatMap { Int($0.id.suffix(2)) }
            return bar.isNow || (day % 7 == 1 && abs(day - (now ?? -9)) > 1) ? "\(day)" : ""
        }
    }
}
