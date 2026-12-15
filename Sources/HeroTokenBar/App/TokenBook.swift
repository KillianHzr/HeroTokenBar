import Foundation

/// What the tools burnt, day by day: how much, of what kind, through which models, at what price. Kept apart from the save: it
/// belongs to the player's work, not to the game.
struct TokenBook: Codable, Sendable, Equatable {
    /// A tool's day, or several added up.
    struct Use: Codable, Sendable, Equatable {
        var total = 0, input = 0, output = 0, cacheWrite = 0, cacheRead = 0
        /// At list price; nil when nothing of it has a known price.
        var cost: Double?
        var models: [String: Int] = [:]

        init(total: Int = 0, input: Int = 0, output: Int = 0, cacheWrite: Int = 0, cacheRead: Int = 0, cost: Double? = nil, models: [String: Int] = [:]) {
            (self.total, self.input, self.output, self.cacheWrite, self.cacheRead, self.cost, self.models) = (total, input, output, cacheWrite, cacheRead, cost, models)
        }

        init(_ day: DailyUsage) {
            self.init(total: day.totalTokens, input: day.inputTokens, output: day.outputTokens, cacheWrite: day.cacheCreationTokens, cacheRead: day.cacheReadTokens,
                      cost: day.costCoverage.hasKnown ? day.totalCost : nil, models: day.modelUsage?.mapValues(\.total) ?? day.models ?? [:])
        }

        init(from decoder: Decoder) throws {
            let box = try decoder.container(keyedBy: CodingKeys.self)
            func number(_ key: CodingKeys) throws -> Int { try box.decodeIfPresent(Int.self, forKey: key) ?? 0 }
            self.init(total: try number(.total), input: try number(.input), output: try number(.output), cacheWrite: try number(.cacheWrite), cacheRead: try number(.cacheRead),
                      cost: try box.decodeIfPresent(Double.self, forKey: .cost), models: try box.decodeIfPresent([String: Int].self, forKey: .models) ?? [:])
        }

        static func + (a: Use, b: Use) -> Use {
            Use(total: a.total + b.total, input: a.input + b.input, output: a.output + b.output, cacheWrite: a.cacheWrite + b.cacheWrite, cacheRead: a.cacheRead + b.cacheRead,
                cost: a.cost == nil && b.cost == nil ? nil : (a.cost ?? 0) + (b.cost ?? 0), models: a.models.merging(b.models, uniquingKeysWith: +))
        }
    }

    /// By day, then by tool.
    private(set) var days: [String: [String: Use]] = [:]
    /// The months from before the game were read, once.
    var isPastRead = false

    static let history = 800

    /// A day only grows: logs get cleaned up, what they said stays.
    mutating func note(_ use: Use, tool: String, day: String) {
        guard use.total > 0 else { return }
        let before = days[day]?[tool]
        guard use.total >= before?.total ?? 0 else { return }
        var use = use
        // A quick read of the day does not tell the models: the last full one did.
        if use.models.isEmpty, let before { use.models = before.models }
        guard use != before else { return }
        days[day, default: [:]][tool] = use
        if days.count > TokenBook.history { for day in days.keys.sorted().dropLast(TokenBook.history) { days[day] = nil } }
    }

    func use(_ day: String) -> Use { (days[day] ?? [:]).values.reduce(Use(), +) }

    // MARK: Over time

    struct Records: Equatable {
        var total = 0, activeDays = 0, streak = 0, bestStreak = 0
        var best: (day: String, tokens: Int)?

        static func == (a: Records, b: Records) -> Bool {
            (a.total, a.activeDays, a.streak, a.bestStreak, a.best?.day, a.best?.tokens) == (b.total, b.activeDays, b.streak, b.bestStreak, b.best?.day, b.best?.tokens)
        }
    }

    func records(today: String) -> Records {
        var out = Records(), run = 0, last = ""
        for day in days.keys.sorted() {
            let total = use(day).total
            guard total > 0 else { continue }
            out.total += total
            out.activeDays += 1
            run = last == TokenLedger.day(day, offset: -1) ? run + 1 : 1
            out.bestStreak = max(out.bestStreak, run)
            if total > out.best?.tokens ?? 0 { out.best = (day, total) }
            last = day
        }
        // Today may not have started yet.
        out.streak = last == today || last == TokenLedger.day(today, offset: -1) ? run : 0
        return out
    }
}

/// What the heroes did with a day's tokens: battles fought and won, levels gained, heroes summoned.
struct Deeds: Codable, Sendable, Equatable {
    var rooms = 0, kills = 0, bosses = 0, heroes = 0

    var isNothing: Bool { self == Deeds() }

    static func + (a: Deeds, b: Deeds) -> Deeds { Deeds(rooms: a.rooms + b.rooms, kills: a.kills + b.kills, bosses: a.bosses + b.bosses, heroes: a.heroes + b.heroes) }

    /// What changed between two moments of an account: battles (`rooms`), wins (`kills`), levels (`bosses`), summons (`heroes`).
    init(from before: [String: Double], to after: [String: Double]) {
        func grown(_ keys: [String]) -> Int { max(0, Int(keys.reduce(0) { $0 + (after[$1] ?? 0) - (before[$1] ?? 0) })) }
        rooms = grown(["battles.campaign", "battles.dungeon", "battles.arena", "hits.colossus"])
        kills = grown(["wins.campaign", "wins.dungeon", "wins.arena", "wins.tower"])
        bosses = grown(["levels"])
        heroes = grown(["summons"])
    }

    init(rooms: Int = 0, kills: Int = 0, bosses: Int = 0, heroes: Int = 0) { (self.rooms, self.kills, self.bosses, self.heroes) = (rooms, kills, bosses, heroes) }
}

/// A week, a month or a year of tokens, ready to be shown.
struct TokenReport: Equatable {
    enum Span: String, CaseIterable { case week, month, year }

    /// A day, or a month of a year.
    struct Bar: Equatable, Identifiable {
        let id: String
        var tools: [String: Int] = [:]
        var use = TokenBook.Use()
        var deeds = Deeds()
        var isNow = false
        var isAhead = false
        var total: Int { use.total }
    }

    let span: Span
    let first: String
    let last: String
    private(set) var bars: [Bar] = []
    private(set) var use = TokenBook.Use()
    private(set) var deeds = Deeds()
    /// Each tool's part, the biggest first.
    private(set) var tools: [(id: String, use: TokenBook.Use)] = []
    /// Against as many days of the period before: 1.2 is a fifth more. Nil without anything to compare with.
    private(set) var change: Double?
    /// Where the period ends at this pace; nil once it is over.
    private(set) var forecast: Int?

    static func == (a: TokenReport, b: TokenReport) -> Bool { a.first == b.first && a.last == b.last && a.bars == b.bars && a.change == b.change }

    /// `back`: how many periods ago, 0 for the one under way.
    init(_ book: TokenBook, deeds: [String: Deeds], span: Span, back: Int, today: Date, calendar: Calendar = LocalUsageReader.gregorianCalendar()) {
        self.span = span
        let formatter = LocalUsageReader.localDayFormatter(timeZone: calendar.timeZone), unit: Calendar.Component = [.week: .weekOfYear, .month: .month, .year: .year][span]!
        let now = formatter.string(from: today)
        func days(_ back: Int) -> [String] {
            let moment = calendar.date(byAdding: unit, value: -back, to: today) ?? today
            guard let whole = calendar.dateInterval(of: unit, for: moment) else { return [now] }
            var out: [String] = [], cursor = whole.start
            while cursor < whole.end {
                out.append(formatter.string(from: cursor))
                cursor = calendar.date(byAdding: .day, value: 1, to: cursor) ?? whole.end
            }
            return out
        }
        let mine = days(back)
        first = mine.first ?? now
        last = mine.last ?? now
        for day in mine {
            let id = span == .year ? String(day.prefix(7)) : day
            if bars.last?.id != id { bars.append(Bar(id: id, isNow: now.hasPrefix(id), isAhead: day > now)) }
            let k = bars.count - 1
            for (tool, use) in book.days[day] ?? [:] {
                bars[k].tools[tool, default: 0] += use.total
                bars[k].use = bars[k].use + use
            }
            bars[k].deeds = bars[k].deeds + (deeds[day] ?? Deeds())
        }
        use = bars.reduce(TokenBook.Use()) { $0 + $1.use }
        self.deeds = bars.reduce(Deeds()) { $0 + $1.deeds }
        var parts: [String: TokenBook.Use] = [:]
        for day in mine { for (tool, use) in book.days[day] ?? [:] { parts[tool] = (parts[tool] ?? TokenBook.Use()) + use } }
        tools = parts.map { ($0.key, $0.value) }.sorted { ($0.1.total, $1.0) > ($1.1.total, $0.0) }
        let lived = mine.filter { $0 <= now }.count, before = days(back + 1).prefix(back == 0 ? lived : .max).reduce(0) { $0 + book.use($1).total }
        if before > 0, use.total > 0 { change = Double(use.total) / Double(before) }
        if back == 0, lived < mine.count, lived > 1 { forecast = Int(Double(use.total) / Double(lived) * Double(mine.count)) }
    }
}

/// The book on disk, next to the save.
struct TokenBookFile: Sendable {
    let url: URL

    init(folder: URL = AppStatePaths.directory()) { url = folder.appendingPathComponent("tokens.json") }

    func load() -> TokenBook? { (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(TokenBook.self, from: $0) } }

    func write(_ book: TokenBook) {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(book).write(to: url, options: .atomic)
        } catch { AppLog.write("tokens.json: \(error)") }
    }
}

/// "claude-opus-5-5-20261001" is for machines.
enum ModelName {
    static func short(_ id: String) -> String {
        var name = id.split(separator: "/").last.map(String.init) ?? id
        name = name.replacingOccurrences(of: #"(-\d{8}|-latest|\[[^\]]*\])+$"#, with: "", options: .regularExpression)
        guard name.hasPrefix("claude-") else { return name.isEmpty ? tr("Unknown", "Inconnu") : name }
        let parts = name.dropFirst("claude-".count).split(separator: "-").map(String.init)
        let words = parts.filter { Int($0) == nil }.map { $0.prefix(1).uppercased() + $0.dropFirst() }, numbers = parts.filter { Int($0) != nil }
        return (words + (numbers.isEmpty ? [] : [numbers.joined(separator: ".")])).joined(separator: " ")
    }
}
