import Foundation

/// What each Claude account of this Mac burnt, today and this month, and when it was last used.
struct ClaudeShares: Sendable, Equatable {
    var byAccount: [String: ClaudeAccountUsage] = [:]
    /// What no login's history explains: print mode, the SDK, sessions older than the history.
    var unattributed = ClaudeAccountUsage()
    /// Each account's own 5-hour block.
    var blocks: [String: BlockUsage] = [:]
    var lastPrompt: [String: Date] = [:]

    /// The account worked with last, the one the menu bar follows. Nil with a single account.
    var latest: String? { lastPrompt.max { $0.value < $1.value }?.key }

    static func == (a: ClaudeShares, b: ClaudeShares) -> Bool {
        a.byAccount == b.byAccount && a.unattributed == b.unattributed && a.lastPrompt == b.lastPrompt && a.blocks.mapValues(\.totalTokens) == b.blocks.mapValues(\.totalTokens)
    }
}
