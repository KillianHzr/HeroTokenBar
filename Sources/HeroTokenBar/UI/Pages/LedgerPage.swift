import SwiftUI

/// What the tools burnt: the fuel of it all.
struct LedgerPage: View {
    let store: GameStore
    let meter: TokenMeter

    private var ledger: TokenLedger { store.save.ledger }

    var body: some View {
        PageFrame(title: tr("My token use", "Ma consommation"), scene: "call", purpose: tr("The tokens of your coding tools are what makes your team move.", "Les jetons de tes outils de code sont ce qui fait avancer ton équipe."), topic: .tokens) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: -4) {
                    Text(Numbers.short(meter.todayTotal)).font(Letters.depth).frame(height: 54)
                    Text(tr("tokens burnt today", "jetons brûlés aujourd'hui")).foregroundStyle(Ink.ash)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text(tr("One room costs \(Numbers.short(store.guild.delve.cost))", "Une salle coûte \(Numbers.short(store.guild.delve.cost))"))
                    Text(tr("Your usual day: \(Numbers.short(store.guild.pace))", "Ta journée habituelle : \(Numbers.short(store.guild.pace))")).font(Letters.small).foregroundStyle(Ink.ash)
                }
            }
            chart
            Text(tr("A room costs more for those who burn more, but not as much more: a heavy day goes further, and a light one still goes somewhere.",
                    "Une salle coûte plus cher à qui brûle davantage, mais pas d'autant : une grosse journée mène plus loin, et une petite mène toujours quelque part."))
                .font(Letters.small).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
            Heading(tr("Tools", "Outils"))
            if meter.tools.isEmpty {
                Text(tr("No coding tool has written anything yet. Claude Code, Codex, Gemini, Cursor, Copilot and others are read on their own, from their local logs.",
                        "Aucun outil de code n'a encore rien écrit. Claude Code, Codex, Gemini, Cursor, Copilot et d'autres sont lus tout seuls, dans leurs journaux locaux."))
                    .foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true).slab()
            }
            ForEach(meter.tools) { tool in
                VStack(alignment: .leading, spacing: 3) {
                    HStack { Text(tool.name).font(Letters.display); Spacer(); Text(Numbers.short(tool.today)).font(Letters.display).foregroundStyle(tool.today > 0 ? Ink.lantern : Ink.dust) }
                    HStack(spacing: 12) {
                        Text(tr("Week \(Numbers.short(tool.week))", "Semaine \(Numbers.short(tool.week))"))
                        Text(tr("Month \(Numbers.short(tool.month))", "Mois \(Numbers.short(tool.month))"))
                        Spacer()
                        if let cost = tool.monthCost, cost > 0 { Text(tr("about $\(Numbers.short(cost)) at list price", "environ \(Numbers.short(cost)) $ au tarif public")).help(tr("An estimate of this month, from public prices. A subscription costs what it costs.", "Une estimation du mois, au tarif public. Un abonnement coûte ce qu'il coûte.")) }
                    }
                    .font(Letters.small).foregroundStyle(Ink.ash)
                }
                .slab()
            }
            Text(tr("Everything is read on this Mac and stays on it. Cursor alone keeps its counts on its own server: it is asked there, with your session.",
                    "Tout est lu sur ce Mac et y reste. Seul Cursor garde ses comptes sur son propre serveur : on l'interroge là-bas, avec ta session."))
                .font(Letters.small).foregroundStyle(Ink.dust).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Four weeks, a bar a day.
    private var chart: some View {
        let today = LocalUsageReader.todayKey()
        let days = (0..<28).reversed().map { TokenLedger.day(today, offset: -$0) }
        let top = max(1, days.map { ledger.days[$0] ?? 0 }.max() ?? 1)
        return VStack(spacing: 3) {
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(days, id: \.self) { day in
                    let value = ledger.days[day] ?? 0
                    Capsule().fill(day == today ? Ink.lantern : value > 0 ? Ink.lantern.opacity(0.45) : Ink.ledge)
                        .frame(height: max(2, 84 * CGFloat(value) / CGFloat(top))).frame(maxWidth: .infinity)
                        .help("\(day): \(Numbers.short(value))").accessibilityLabel(day).accessibilityValue(Numbers.short(value))
                }
            }
            .frame(height: 84, alignment: .bottom)
            HStack { Text(tr("4 weeks ago", "Il y a 4 semaines")); Spacer(); Text(tr("Top: \(Numbers.short(top))", "Maximum : \(Numbers.short(top))")); Spacer(); Text(tr("Today", "Aujourd'hui")) }.font(Letters.small).foregroundStyle(Ink.dust)
        }
        .slab(padding: 14)
    }
}
