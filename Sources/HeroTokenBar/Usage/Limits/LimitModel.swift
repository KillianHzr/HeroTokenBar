import Foundation

/// One official limit of a coding tool: how much of it is used and when it starts again.
struct LimitWindow: Sendable, Equatable, Identifiable {
    /// `session` is the five-hour window and `week` the weekly one, for everything the account does. A named window is a
    /// part of it (a model, a group of models): its length is in `span`, and two of them may share a name.
    enum Kind: Sendable, Hashable {
        case session, week, named(String)

        /// Windows no tool names. The interface has its own words for these two; every other name is shown as it comes.
        static let month = Kind.named("month")
        static let credits = Kind.named("credits")
    }

    let id: String
    var kind: Kind
    /// 0 to 100.
    var used: Double
    /// Nil when nothing runs yet: the window opens with the next prompt.
    var reset: Date?
    /// How long the whole window lasts, when it is known.
    var span: TimeInterval?

    init(id: String, kind: Kind, used: Double, reset: Date? = nil, span: TimeInterval? = nil) {
        self.id = id
        self.kind = kind
        self.used = used.isFinite ? min(100, max(0, used)) : 0
        self.reset = reset
        self.span = span
    }
}

/// The limits of one account of one tool.
struct LimitGroup: Sendable, Equatable, Identifiable {
    let id: String
    /// The tool, as `TokenMeter` calls it.
    let tool: String
    /// Whose limits, only when the tool has several accounts here.
    var account: String?
    /// The last ones read, kept through a failure. Empty until a first answer.
    var windows: [LimitWindow]
    /// When `windows` were read, or when a first read was tried.
    var updated: Date
    var problem: LimitProblem?
    /// The plan, when the tool says.
    var plan: String? = nil
}

/// Why a group is not fresh.
enum LimitProblem: Sendable, Equatable {
    /// The login is in the Keychain, which is only opened by hand (`LimitKeeper.refresh(byHand:)`).
    case needsPermission
    /// The login was refused: the tool renews it when it runs, a claude.ai session key has to be pasted again.
    case expired
    case unreachable
    /// Asked too often. `until`: when it is asked again, if that is known.
    case rateLimited(until: Date?)
}

/// What a tool answered, whatever its shape.
protocol LimitAnswer: Sendable {
    /// `now` matters to the tools that keep telling of a window already over.
    func windows(at now: Date) -> [LimitWindow]
}

enum LimitSpan {
    static let session: TimeInterval = 5 * 3600
    static let week: TimeInterval = 7 * 24 * 3600
}
