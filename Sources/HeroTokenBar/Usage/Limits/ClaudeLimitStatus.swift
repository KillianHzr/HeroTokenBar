import Foundation

/// The official limits of a Claude account: `api.anthropic.com/api/oauth/usage` and claude.ai answer with the same shape.
struct ClaudeLimitStatus: Decodable, Sendable {
    struct Window: Decodable, Sendable {
        var utilization: Double?
        var resetsAt: String?

        var resetDate: Date? { resetsAt.flatMap(ISO8601Parser.date(from:)) }

        private enum CodingKeys: String, CodingKey {
            case utilization
            case resetsAt = "resets_at"
        }
    }

    /// The newer list. A model's own weekly limit only comes here (`weekly_scoped`).
    struct Entry: Decodable, Sendable {
        struct Scope: Decodable, Sendable {
            struct Model: Decodable, Sendable {
                var displayName: String?
                private enum CodingKeys: String, CodingKey { case displayName = "display_name" }
            }
            var model: Model?
        }

        var kind: String?
        var percent: Double?
        var resetsAt: String?
        var scope: Scope?

        var resetDate: Date? { resetsAt.flatMap(ISO8601Parser.date(from:)) }

        private enum CodingKeys: String, CodingKey {
            case kind, percent, scope
            case resetsAt = "resets_at"
        }
    }

    var fiveHour: Window?
    var sevenDay: Window?
    var sevenDayOpus: Window?
    var sevenDaySonnet: Window?
    var limits: [Entry]?

    // Not in the answer: the provider adds them from the credentials, the profile or the organization.

    var subscriptionType: String?
    var rateLimitTier: String?
    /// The plan as the server names it today.
    var planDisplayName: String?
    /// The token's real owner: two accounts of one Mac may take turns in the same Keychain item.
    var accountEmail: String?
    var accountOrganizationName: String?
    /// The organization these limits are read for, when the source says (a session key).
    var organizationID: String?

    private enum CodingKeys: String, CodingKey {
        case fiveHour = "five_hour"
        case sevenDay = "seven_day"
        case sevenDayOpus = "seven_day_opus"
        case sevenDaySonnet = "seven_day_sonnet"
        case limits
    }

    /// The entries the older fields do not already tell; all of them when those fields are empty.
    var scopedEntries: [Entry] {
        let entries = limits ?? []
        if fiveHour == nil, sevenDay == nil { return entries }
        return entries.filter { $0.kind != "session" && $0.kind != "weekly_all" }
    }

    /// Takes the saved login's name when the answer has none. Limits of another organization than the login's are another
    /// account's: they keep their own.
    mutating func fillIdentity(from saved: AccountIdentity?) {
        guard accountEmail == nil, let saved else { return }
        if let mine = organizationID, let theirs = saved.organizationID, mine != theirs { return }
        accountEmail = saved.email
        accountOrganizationName = saved.organizationName
    }

    /// The plan as people know it. Claude renamed its Max tiers (5x is Max, 20x is Ultra) while the tokens kept the old words.
    var planDisplay: String? {
        if let name = planDisplayName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty { return name }
        guard let subscriptionType, !subscriptionType.isEmpty else { return nil }
        let base = subscriptionType.prefix(1).uppercased() + subscriptionType.dropFirst()
        guard let tier = rateLimitTier, let multiplier = Self.tierMultiplier(from: tier) else { return base }
        guard subscriptionType.lowercased() == "max" else { return "\(base) \(multiplier)" }
        switch multiplier {
        case "5x": return "Max"
        case "20x": return "Ultra"
        default: return "Max \(multiplier)"
        }
    }

    private static func tierMultiplier(from tier: String) -> String? {
        for part in tier.split(separator: "_") where part.hasSuffix("x") {
            let digits = part.dropLast()
            if !digits.isEmpty, digits.allSatisfy(\.isNumber) { return String(part) }
        }
        return nil
    }

    /// One account, whatever the folder it is signed in from. A team and a personal plan may share an email.
    var accountKey: String? { accountEmail.map { "\($0)\n\(accountOrganizationName ?? "")" } }

    /// The organization of a team, the email of a personal plan (its organization's name only repeats it). A session key
    /// knows its organization, not its email.
    var accountTitle: String? {
        let organization = accountOrganizationName.flatMap { $0.isEmpty ? nil : $0 }
        guard let email = accountEmail, !email.isEmpty else { return organization }
        if let organization, !organization.contains(email) { return organization }
        return email
    }
}

extension ClaudeLimitStatus: LimitAnswer {
    func windows(at now: Date) -> [LimitWindow] {
        var out: [LimitWindow] = []
        func add(_ id: String, _ kind: LimitWindow.Kind, _ window: Window?, _ span: TimeInterval) {
            guard let window, let used = window.utilization else { return }
            out.append(LimitWindow(id: id, kind: kind, used: used, reset: window.resetDate, span: span))
        }
        add("five_hour", .session, fiveHour, LimitSpan.session)
        add("seven_day", .week, sevenDay, LimitSpan.week)
        add("seven_day_opus", .named("Opus"), sevenDayOpus, LimitSpan.week)
        add("seven_day_sonnet", .named("Sonnet"), sevenDaySonnet, LimitSpan.week)
        for (index, entry) in scopedEntries.enumerated() {
            guard let used = entry.percent else { continue }
            let model = entry.scope?.model?.displayName, kind = entry.kind ?? "limit"
            let shown: LimitWindow.Kind, span: TimeInterval?
            switch kind {
            case "session": (shown, span) = (.session, LimitSpan.session)
            case "weekly_all": (shown, span) = (.week, LimitSpan.week)
            case "weekly_scoped": (shown, span) = (.named(model ?? "weekly scoped"), LimitSpan.week)
            default: (shown, span) = (.named([kind.replacingOccurrences(of: "_", with: " "), model].compactMap { $0 }.joined(separator: " ")), nil)
            }
            out.append(LimitWindow(id: "\(kind).\(model ?? "").\(index)", kind: shown, used: used, reset: entry.resetDate, span: span))
        }
        return out
    }
}
