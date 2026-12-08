import Foundation

/// What was burnt and what was already put in the lantern, day by day and tool by tool, so that no token counts twice and
/// none is lost, the app closed or not.
struct TokenLedger: Codable, Sendable, Equatable {
    /// The day the guild was founded: what was burnt before belongs to no one.
    var since = ""
    /// Tokens already credited, by tool then by day.
    var claimed: [String: [String: Int]] = [:]
    /// Every day's tokens, all tools together, for the pace and the ledger's page.
    var days: [String: Int] = [:]
    /// Each tool's tokens since the founding.
    var tools: [String: Int] = [:]
    var costs: [String: Double] = [:]

    /// Days back a forgotten evening can still be credited.
    static let memory = 14
    static let history = 400

    init(since: String = "") { self.since = since }

    /// Starts counting from now: today's tokens so far are claimed without being credited.
    mutating func open(_ observed: [String: [String: Int]], today: String) {
        since = today
        claimed = observed.mapValues { days in days[today].map { [today: $0] } ?? [:] }
        note(observed)
    }

    /// Takes what the tools report, by tool then by day, and returns the tokens never credited yet.
    mutating func credit(_ observed: [String: [String: Int]], today: String) -> Int {
        note(observed)
        let oldest = TokenLedger.day(today, offset: -TokenLedger.memory)
        var fresh = 0
        for (tool, days) in observed {
            for (day, total) in days where total > 0 && day >= since && day >= oldest && day <= today {
                guard let before = claimed[tool]?[day] else {
                    // On the founding day, a tool seen for the first time may have been at work since the morning.
                    claimed[tool, default: [:]][day] = total
                    if day > since {
                        fresh += total
                        tools[tool, default: 0] += total
                    }
                    continue
                }
                // A total that dips then recovers is never paid twice: only what passes the day's highest counts.
                guard total > before else { continue }
                claimed[tool]![day] = total
                tools[tool, default: 0] += total - before
                fresh += total - before
            }
            claimed[tool] = claimed[tool]?.filter { $0.key >= oldest }
        }
        return fresh
    }

    private mutating func note(_ observed: [String: [String: Int]]) {
        var totals: [String: Int] = [:]
        for days in observed.values { for (day, total) in days { totals[day, default: 0] += total } }
        for (day, total) in totals where total > 0 { days[day] = max(days[day] ?? 0, total) }
        if days.count > TokenLedger.history { for day in days.keys.sorted().dropLast(TokenLedger.history) { days[day] = nil } }
    }

    /// What a usual day of work burns: the active days of the last three weeks, today aside. Nil when nothing is known.
    func pace(today: String) -> Double? {
        let from = TokenLedger.day(today, offset: -21)
        let active = days.filter { $0.key >= from && $0.key < today }.map { Double($0.value) }.sorted()
        guard !active.isEmpty else { return days[today].map { Double($0) * 1.5 } }
        // A day of a few messages says nothing of a day of work.
        let busy = active.filter { $0 >= (active.last ?? 0) * 0.05 }
        return busy.reduce(0, +) / Double(busy.count)
    }

    static func day(_ day: String, offset: Int) -> String {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return day }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        guard let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
              let moved = calendar.date(byAdding: .day, value: offset, to: date) else { return day }
        let out = calendar.dateComponents([.year, .month, .day], from: moved)
        return String(format: "%04d-%02d-%02d", out.year!, out.month!, out.day!)
    }
}
