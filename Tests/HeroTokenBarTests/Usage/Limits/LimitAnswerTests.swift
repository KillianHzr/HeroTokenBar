import XCTest
@testable import HeroTokenBar

/// What each tool answers, and the windows it becomes.
final class LimitAnswerTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_790_000_000)

    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T { try JSONDecoder().decode(type, from: Data(json.utf8)) }
    private func text(_ date: Date) -> String { ISO8601DateFormatter().string(from: date) }

    func testAWindowStaysBetweenNothingAndFull() {
        XCTAssertEqual([-3, 42.5, 180, .nan].map { LimitWindow(id: "", kind: .week, used: $0).used }, [0, 42.5, 100, 0])
    }

    // MARK: Claude

    func testClaudeWindows() throws {
        let status = try decode(ClaudeLimitStatus.self, """
        {"five_hour":{"utilization":23.0,"resets_at":"2026-06-10T11:10:00.034464+00:00"},
        "seven_day":{"utilization":16.0,"resets_at":"2026-06-14T03:00:01.034496+00:00"},
        "seven_day_opus":null,
        "seven_day_sonnet":{"utilization":0.0,"resets_at":null},
        "seven_day_omelette":{"utilization":0.0,"resets_at":null},
        "extra_usage":{"is_enabled":false}}
        """)
        let windows = status.windows(at: now)
        XCTAssertEqual(windows.map(\.kind), [.session, .week, .named("Sonnet")])
        XCTAssertEqual(windows.map(\.used), [23, 16, 0])
        XCTAssertEqual(windows.map(\.span), [LimitSpan.session, LimitSpan.week, LimitSpan.week])
        XCTAssertEqual(windows[0].reset?.timeIntervalSince1970 ?? 0, 1_781_089_800, accuracy: 1, "microseconds are read")
        XCTAssertNil(windows[2].reset, "not started: the next prompt opens it")
    }

    /// The newer list repeats the two usual windows; only a model's own one is added.
    func testAModelsOwnWeekComesFromTheList() throws {
        let status = try decode(ClaudeLimitStatus.self, """
        {"five_hour":{"utilization":32.0,"resets_at":"2026-07-10T04:10:00.497904+00:00"},
        "seven_day":{"utilization":7.0,"resets_at":"2026-07-12T03:00:00.497928+00:00"},
        "limits":[
        {"kind":"session","group":"session","percent":32,"severity":"normal","resets_at":"2026-07-10T04:10:00.497904+00:00","scope":null,"is_active":true},
        {"kind":"weekly_all","group":"weekly","percent":7,"resets_at":"2026-07-12T03:00:00.497928+00:00","scope":null},
        {"kind":"weekly_scoped","group":"weekly","percent":41,"resets_at":"2026-07-12T03:00:00.498239+00:00","scope":{"model":{"id":null,"display_name":"Fable"},"surface":null}}
        ]}
        """)
        XCTAssertEqual(status.windows(at: now).map(\.kind), [.session, .week, .named("Fable")])
        XCTAssertEqual(status.windows(at: now).last?.used, 41)
    }

    func testTheListAloneIsEnough() throws {
        let status = try decode(ClaudeLimitStatus.self, """
        {"five_hour":null,"seven_day":null,"limits":[{"kind":"session","percent":10},{"kind":"weekly_all","percent":5},{"kind":"month_extra","percent":1}]}
        """)
        XCTAssertEqual(status.windows(at: now).map(\.kind), [.session, .week, .named("month extra")])
        XCTAssertEqual(Set(status.windows(at: now).map(\.id)).count, 3)
    }

    func testAnAccountIsNamedByItsTeamOrItsEmail() {
        XCTAssertEqual(claudeStatus(1, email: "me@corp.example", organization: "Corp").accountTitle, "Corp")
        XCTAssertEqual(claudeStatus(1, email: "me@example.com", organization: "me@example.com's Organization").accountTitle, "me@example.com")
        XCTAssertEqual(claudeStatus(1, organization: "Corp").accountTitle, "Corp", "a session key knows its organization only")
        XCTAssertNil(claudeStatus(1).accountTitle)
    }

    /// The main folder's login turned personal while the session key still read the team's limits: the team must not take
    /// the personal name, which would hide the personal account as its double.
    func testLimitsOfAnotherOrganizationNeverTakeTheSavedLogin() {
        let login = AccountIdentity(email: "me@example.com", organizationName: nil, organizationID: "org-personal")
        for (organization, email) in [("org-team", nil), ("org-personal", "me@example.com"), (nil, "me@example.com")] {
            var status = claudeStatus(1)
            status.organizationID = organization
            status.fillIdentity(from: login)
            XCTAssertEqual(status.accountEmail, email)
        }
        var named = claudeStatus(1, email: "profile@example.com")
        named.fillIdentity(from: login)
        XCTAssertEqual(named.accountEmail, "profile@example.com", "the token's owner wins over the saved login")
    }

    // MARK: Codex

    func testCodexWindows() throws {
        let bucket = """
        {"limitId":"codex","limitName":null,
        "primary":{"usedPercent":86,"windowDurationMins":300,"resetsAt":1781694161},
        "secondary":{"usedPercent":58,"windowDurationMins":10080,"resetsAt":1781855658},
        "credits":{"hasCredits":false,"unlimited":false,"balance":null},"individualLimit":null,"planType":"team"}
        """
        let status = try decode(CodexRateLimitStatus.self, #"{"rateLimits":\#(bucket),"rateLimitsByLimitId":{"codex":\#(bucket)}}"#)
        let windows = status.windows(at: now)
        XCTAssertEqual(windows.map(\.kind), [.session, .week], "the same bucket twice is shown once")
        XCTAssertEqual(windows.map(\.used), [86, 58])
        XCTAssertEqual(windows.map(\.span), [18_000, 604_800])
        XCTAssertEqual(windows[0].reset, Date(timeIntervalSince1970: 1_781_694_161))
        XCTAssertTrue(status.isUsed)
    }

    /// Nothing used on the main bucket, everything on the other: both are shown.
    func testCodexOtherBucketsKeepTheirName() throws {
        func bucket(_ id: String, _ five: Int, _ week: Int) -> String {
            #"{"limitId":"\#(id)","primary":{"usedPercent":\#(five),"windowDurationMins":300},"secondary":{"usedPercent":\#(week),"windowDurationMins":10080}}"#
        }
        let status = try decode(CodexRateLimitStatus.self, """
        {"rateLimits":\(bucket("codex", 0, 0)),"rateLimitsByLimitId":{"codex":\(bucket("codex", 0, 0)),"codex_other":\(bucket("codex_other", 41, 93))}}
        """)
        let windows = status.windows(at: now)
        XCTAssertEqual(windows.map(\.kind), [.session, .week, .named("Codex other"), .named("Codex other")])
        XCTAssertEqual(windows.map(\.used), [0, 0, 41, 93])
        XCTAssertEqual(Set(windows.map(\.id)).count, 4)
    }

    func testANamelessCodexBucketIsNotShownTwice() throws {
        let bucket = #"{"limitId":null,"primary":{"usedPercent":30,"windowDurationMins":300,"resetsAt":1}}"#
        XCTAssertEqual(try decode(CodexRateLimitStatus.self, #"{"rateLimits":\#(bucket),"rateLimitsByLimitId":{"codex":\#(bucket)}}"#).snapshots.count, 1)
    }

    /// One field reshaped leaves the others: decoded as a whole, it froze every bar.
    func testCodexDecodesEachPartOnItsOwn() throws {
        let status = try decode(CodexRateLimitStatus.self, """
        {"rateLimits":{"limitId":"codex",
        "primary":{"windowDurationMins":300,"resetsAt":1781694161},
        "secondary":{"usedPercent":58.5,"windowDurationMins":"10080","resetsAt":1781855658},
        "individualLimit":{"limit":"10","remainingPercent":40},"planType":"plus","rateLimitReachedType":7},
        "rateLimitsByLimitId":{"codex_other":"unknown","codex_spark":{"limitId":"codex_spark","primary":{"usedPercent":12,"windowDurationMins":300}}}}
        """)
        XCTAssertNil(status.rateLimits.primary, "a window without its percentage is unknown")
        XCTAssertEqual(status.rateLimits.secondary?.usedPercent, 59)
        XCTAssertNil(status.rateLimits.secondary?.windowDurationMins)
        XCTAssertNil(status.rateLimits.individualLimit)
        XCTAssertEqual(status.snapshots.map(\.limitId), ["codex", "codex_spark"])
        XCTAssertEqual(status.windows(at: now).map(\.kind), [.named("Codex"), .named("Codex spark")], "a window of unknown length takes the bucket's name")
    }

    func testCodexPersonalLimitIsInCredits() throws {
        let status = try decode(CodexRateLimitStatus.self, #"{"rateLimits":{"individualLimit":{"limit":"10","used":"6","remainingPercent":40,"resetsAt":1781855658}}}"#)
        XCTAssertEqual(status.windows(at: now).map(\.kind), [.credits])
        XCTAssertEqual(status.windows(at: now).map(\.used), [60])
        XCTAssertFalse(status.isUsed)
    }

    // MARK: Antigravity

    func testAntigravityWindows() throws {
        let status = try decode(AntigravityRateLimitStatus.self, """
        {"groups":[
          {"displayName":"Gemini Models","description":"Gemini Flash, Gemini Pro","buckets":[
            {"bucketId":"gemini-weekly","displayName":"Weekly Limit Remaining","window":"weekly","resetTime":"2026-08-25T08:01:13Z","remainingFraction":0.94},
            {"bucketId":"gemini-5h","displayName":"Five Hour Limit Remaining","resetTime":"2026-08-21T04:46:04Z","remainingFraction":0.85}]},
          {"displayName":"Claude and GPT models","buckets":[
            {"bucketId":"3p-5h","displayName":"Five Hour","window":"5h","remainingFraction":0.5},
            {"bucketId":"3p-weekly","displayName":"Weekly","window":"weekly"}]}]}
        """)
        let windows = status.windows(at: now)
        XCTAssertEqual(windows.map(\.kind), [.named("Gemini Models"), .named("Gemini Models"), .named("Claude and GPT models")],
                       "a bucket without what remains is unknown, not empty")
        XCTAssertEqual(windows.map { $0.used.rounded() }, [6, 15, 50])
        XCTAssertEqual(windows.map(\.span), [LimitSpan.week, LimitSpan.session, LimitSpan.session], "its length is in its window, or in its name")
        XCTAssertNotNil(windows[0].reset)
        XCTAssertThrowsError(try decode(AntigravityRateLimitStatus.self, #"{"groups":[{"buckets":[]}]}"#))
    }

    // MARK: Cursor

    func testCursorWindows() throws {
        let status = try decode(CursorRateLimitStatus.self, """
        {"billingCycleEnd":"1771077734000","planUsage":{"remaining":16778,"limit":40000,"totalPercentUsed":58.055,"autoPercentUsed":12,"apiPercentUsed":130}}
        """)
        let windows = status.windows(at: now)
        XCTAssertEqual(windows.map(\.kind), [.month, .named("Auto"), .named("API")])
        XCTAssertEqual(windows.map(\.used), [58.055, 12, 100])
        XCTAssertEqual(windows[0].reset, Date(timeIntervalSince1970: 1_771_077_734))
        let spend = CursorRateLimitStatus(billingCycleEnd: "1771077734", planUsage: CursorPlanUsage(includedSpend: 10_000, limit: 40_000))
        XCTAssertEqual(spend.windows(at: now).map(\.used), [25], "without a percentage, what was spent of the limit")
        XCTAssertEqual(spend.resetDate, status.resetDate, "in seconds too")
        XCTAssertEqual(CursorRateLimitStatus(planUsage: CursorPlanUsage(autoPercentUsed: 3)).windows(at: now), [], "a plan without an allowance")
    }

    // MARK: Grok

    func testGrokWindow() throws {
        let status = try decode(GrokCreditStatus.self, """
        {"config":{"currentPeriod":{"type":"USAGE_PERIOD_TYPE_WEEKLY","start":"2026-10-28T20:51:37.352+00:00","end":"2026-11-04T20:51:37.352+00:00"},
        "creditUsagePercent":12.0,"productUsage":[{"product":"GrokBot","usagePercent":7.0}],"isUnifiedBillingUser":true}}
        """)
        let during = try XCTUnwrap(ISO8601Parser.date(from: "2026-10-30T00:00:00Z"))
        let window = try XCTUnwrap(status.windows(at: during).first)
        XCTAssertEqual(window.kind, .week)
        XCTAssertEqual(window.used, 12)
        XCTAssertEqual(window.span ?? 0, 7 * 86_400, accuracy: 1)
        XCTAssertNotNil(window.reset)
        let after = try XCTUnwrap(status.windows(at: during.addingTimeInterval(30 * 86_400)).first)
        XCTAssertEqual(after.used, 0, "an answer kept past its period counts for nothing")
        XCTAssertNil(after.reset)
        XCTAssertEqual(try decode(GrokCreditStatus.self, #"{"config":{"currentPeriod":{"type":"USAGE_PERIOD_TYPE_SOMETHING_NEW"}}}"#).windows(at: now), [])
        XCTAssertEqual(GrokCreditStatus(currentPeriod: .init(type: "USAGE_PERIOD_TYPE_MONTHLY"), creditUsagePercent: 1).windows(at: now).map(\.kind), [.month])
        XCTAssertEqual(GrokCreditStatus(creditUsagePercent: 1).windows(at: now).map(\.kind), [.credits])
    }

    // MARK: OpenCode Go

    func testOpenCodeGoWindows() throws {
        let status = try decode(OpenCodeGoRateLimitStatus.self, """
        {"usage":{"rolling":{"status":"ok","percent":36,"resetsAt":"\(text(now.addingTimeInterval(-60)))"},
        "weekly":{"status":"exceeded","percent":101.5,"resetsAt":"\(text(now.addingTimeInterval(3600)))"},"monthly":{"status":"ok","percent":30}}}
        """)
        let windows = status.windows(at: now)
        XCTAssertEqual(windows.map(\.kind), [.session, .week, .month])
        XCTAssertEqual(windows.map(\.used), [0, 100, 30], "the server still tells of a window already over")
        XCTAssertEqual(windows.map(\.reset), [nil, now.addingTimeInterval(3600), nil])
        XCTAssertEqual(try decode(OpenCodeGoRateLimitStatus.self, #"{"usage":{}}"#).windows(at: now), [])
    }
}
