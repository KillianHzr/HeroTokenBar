import XCTest
@testable import HeroTokenBar

final class TokenBookTests: XCTestCase {
    private typealias Use = TokenBook.Use
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        calendar.firstWeekday = 2
        return calendar
    }

    /// Tuesday the 8th of December 2026, at noon.
    private var today: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 12))! }

    private func use(_ total: Int, cost: Double? = nil, models: [String: Int] = [:]) -> Use { Use(total: total, input: total / 10, output: total / 20, cacheWrite: total / 10, cacheRead: total * 3 / 4, cost: cost, models: models) }

    func testADayOnlyGrows() {
        var book = TokenBook()
        book.note(use(100, cost: 1, models: ["a": 100]), tool: "claude_code", day: "2026-12-08")
        // The quick read of the day knows the total only.
        book.note(use(140, cost: 2), tool: "claude_code", day: "2026-12-08")
        XCTAssertEqual(book.use("2026-12-08").total, 140)
        XCTAssertEqual(book.use("2026-12-08").models, ["a": 100])
        // Logs get cleaned up.
        book.note(use(20), tool: "claude_code", day: "2026-12-08")
        XCTAssertEqual(book.use("2026-12-08").total, 140)
        book.note(use(60), tool: "codex", day: "2026-12-08")
        XCTAssertEqual(book.use("2026-12-08").total, 200)
        XCTAssertEqual(book.use("2026-12-08").cost, 2, "what has no price adds nothing to the price")
        book.note(Use(), tool: "cursor", day: "2026-12-07")
        XCTAssertNil(book.days["2026-12-07"], "nothing burnt, nothing written")
    }

    func testPeriodsCoverTheirDays() {
        var book = TokenBook()
        for back in 0..<400 { book.note(use(1000), tool: "claude_code", day: TokenLedger.day("2026-12-08", offset: -back)) }
        func report(_ span: TokenReport.Span, _ back: Int = 0) -> TokenReport { TokenReport(book, deeds: [:], span: span, back: back, today: today, calendar: calendar) }
        let week = report(.week)
        XCTAssertEqual([week.first, week.last], ["2026-12-07", "2026-12-13"])
        XCTAssertEqual(week.bars.map(\.total), [1000, 1000, 0, 0, 0, 0, 0])
        XCTAssertEqual(week.bars.map(\.isNow), [false, true, false, false, false, false, false])
        XCTAssertEqual(week.bars.filter(\.isAhead).count, 5)
        XCTAssertEqual(week.change, 1, "two days against the same two")
        XCTAssertEqual(week.forecast, 7000)
        let month = report(.month)
        XCTAssertEqual([month.bars.count, month.use.total, month.forecast], [31, 8000, 31000])
        XCTAssertEqual(report(.month, 1).use.total, 30000)
        XCTAssertNil(report(.month, 1).forecast)
        XCTAssertEqual(report(.month, 1).change ?? 0, 30.0 / 31, accuracy: 0.001, "a whole month against a whole month")
        let year = report(.year)
        XCTAssertEqual([year.bars.count, year.use.total], [12, 342_000])
        XCTAssertEqual(year.bars.last?.isNow, true)
    }

    func testToolsAndDeedsAreAddedUp() {
        var book = TokenBook()
        book.note(use(300), tool: "codex", day: "2026-12-07")
        book.note(use(500), tool: "claude_code", day: "2026-12-07")
        book.note(use(100), tool: "codex", day: "2026-12-08")
        let deeds = ["2026-12-07": Deeds(rooms: 4, kills: 9, bosses: 1), "2026-12-08": Deeds(rooms: 2, heroes: 1), "2026-11-30": Deeds(rooms: 50)]
        let week = TokenReport(book, deeds: deeds, span: .week, back: 0, today: today, calendar: calendar)
        XCTAssertEqual(week.tools.map(\.id), ["claude_code", "codex"])
        XCTAssertEqual(week.tools.map(\.use.total), [500, 400])
        XCTAssertEqual(week.deeds, Deeds(rooms: 6, kills: 9, bosses: 1, heroes: 1))
        XCTAssertEqual(week.bars[0].deeds.bosses, 1)
        XCTAssertNil(week.change, "nothing the week before")
    }

    func testRecords() {
        var book = TokenBook()
        for (day, total) in [("2026-11-20", 10), ("2026-11-21", 10), ("2026-11-22", 90), ("2026-12-06", 10), ("2026-12-07", 10)] { book.note(use(total), tool: "codex", day: day) }
        let records = book.records(today: "2026-12-08")
        XCTAssertEqual([records.total, records.activeDays, records.streak, records.bestStreak], [130, 5, 2, 3], "today is not over: yesterday's streak holds")
        XCTAssertEqual(records.best?.day, "2026-11-22")
        XCTAssertEqual(book.records(today: "2026-12-09").streak, 0)
    }

    func testTheBookIsReadBack() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("book-\(UUID().uuidString)", isDirectory: true), file = TokenBookFile(folder: folder)
        defer { try? FileManager.default.removeItem(at: folder) }
        XCTAssertNil(file.load())
        var book = TokenBook()
        book.note(use(100, cost: 1.5, models: ["claude-opus-5-5": 100]), tool: "claude_code", day: "2026-12-08")
        book.isPastRead = true
        file.write(book)
        XCTAssertEqual(file.load(), book)
        // A field this build does not know, another it misses.
        try Data(#"{"days":{"2026-12-08":{"codex":{"total":5,"later":1}}},"isPastRead":false}"#.utf8).write(to: file.url)
        XCTAssertEqual(file.load()?.use("2026-12-08").total, 5)
    }

    func testModelsHaveNames() {
        XCTAssertEqual(ModelName.short("claude-opus-5-5-20261001"), "Opus 5.5")
        XCTAssertEqual(ModelName.short("claude-fable-5-2[1m]"), "Fable 5.2")
        XCTAssertEqual(ModelName.short("claude-3-5-sonnet-20241022"), "Sonnet 3.5")
        XCTAssertEqual(ModelName.short("openai/gpt-5.5-codex"), "gpt-5.5-codex")
    }

    /// What the team does is written on the day it does it, and what was burnt is told by tool.
    @MainActor func testTokensBecomeDeeds() {
        let store = GameStore(file: nil)
        store.found(name: "", founders: Founders.all[0], seed: 5)
        let day = LocalUsageReader.todayKey(), before = store.save.deeds[day]?.rooms ?? 0
        _ = store.step(store.guild.delve.cost * 3, rooms: 3)
        XCTAssertGreaterThan(store.save.deeds[day]?.rooms ?? 0, before)
        XCTAssertEqual(store.take(["codex": [day: 500]]), [:], "seen for the first time on the founding day: it was there before")
        XCTAssertEqual(store.take(["codex": [day: 1700]]), ["codex": 1200])
        XCTAssertEqual(store.take(["codex": [day: 1700]]), [:])
    }

    @MainActor func testGiftsInARowAreOne() {
        let stage = StageModel(), now = Date()
        stage.offer(100, from: "Codex", at: now)
        stage.offer(50, from: "Codex", at: now.addingTimeInterval(0.4))
        XCTAssertEqual(stage.offering?.tokens, 150)
        stage.offer(70, from: "Codex", at: now.addingTimeInterval(5))
        XCTAssertEqual(stage.offering?.tokens, 70)
        stage.offer(0, from: "Claude Code", at: now.addingTimeInterval(6))
        XCTAssertEqual(stage.offering?.tool, "Codex")
    }

    /// The higher the day, the higher the fire; and always the same one in a picture.
    func testTheFireFollowsTheDay() throws {
        func height(_ strength: Double) throws -> Int {
            let field = FireField()
            field.hold(columns: 60, rows: 30, strength: strength)
            let picture = try XCTUnwrap(field.picture), data = try XCTUnwrap(picture.dataProvider?.data as Data?)
            return (0..<30).first { y in (0..<60).contains { data[(y * 60 + $0) * 4 + 3] > 120 } }.map { 30 - $0 } ?? 0
        }
        let heights = try [0.0, 0.3, 0.7, 1.2].map(height)
        XCTAssertEqual(heights, heights.sorted())
        XCTAssertLessThan(heights[0], 6)
        XCTAssertGreaterThan(heights[3], 18)
        XCTAssertEqual(try height(0.7), heights[2])
    }
}
