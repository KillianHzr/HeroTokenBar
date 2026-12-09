import Foundation
import Observation

/// What the player set about the app itself, kept apart from the guild.
@MainActor @Observable
final class AppSettings {
    enum MenuText: String, CaseIterable { case depth, tokens, both, none }

    @ObservationIgnored private let defaults: UserDefaults

    var language: Language { didSet { defaults.set(language.rawValue, forKey: "language"); Lang.current = language } }
    var menuText: MenuText { didSet { defaults.set(menuText.rawValue, forKey: "menuText") } }
    var animatesMenu: Bool { didSet { defaults.set(animatesMenu, forKey: "animatesMenu") } }
    var tellsChoices: Bool { didSet { defaults.set(tellsChoices, forKey: "tellsChoices") } }
    var tellsFinds: Bool { didSet { defaults.set(tellsFinds, forKey: "tellsFinds") } }
    var tellsFights: Bool { didSet { defaults.set(tellsFights, forKey: "tellsFights") } }

    /// Asks for the official limits with the logins of the tools. Off until the player says so.
    var readsLimits: Bool { didSet { defaults.set(readsLimits, forKey: "readsLimits") } }

    var tellsLimits: Bool { didSet { defaults.set(tellsLimits, forKey: "tellsLimits") } }
    /// The fullest 5-hour window, next to the rest in the menu bar.
    var showsLimitInMenu: Bool { didSet { defaults.set(showsLimitInMenu, forKey: "showsLimitInMenu") } }
    /// The Claude folders added by hand, one a line.
    var claudeFolders: String { didSet { defaults.set(claudeFolders, forKey: ClaudeAccountRoots.addedKey) } }
    /// What was already said of the limits.
    var limitAlarm: LimitAlarm { didSet { if limitAlarm != oldValue { defaults.set(try? JSONEncoder().encode(limitAlarm), forKey: "limitAlarm") } } }

    /// Asks GitHub for a newer version now and then.
    var checksUpdates: Bool { didSet { defaults.set(checksUpdates, forKey: "checksUpdates") } }
    /// The app left for a new version: it opens where the player was looking.
    var returnsFromUpdate: Bool { didSet { defaults.set(returnsFromUpdate, forKey: "returnsFromUpdate") } }

    /// The first card was read.
    var knowsTheRopes: Bool { didSet { defaults.set(knowsTheRopes, forKey: "readTheWelcome") } }
    /// The last version whose news were read.
    var newsRead: String { didSet { defaults.set(newsRead, forKey: "newsRead") } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        func flag(_ key: String) -> Bool { defaults.object(forKey: key) == nil || defaults.bool(forKey: key) }
        language = defaults.string(forKey: "language").flatMap(Language.init) ?? .preferred()
        menuText = defaults.string(forKey: "menuText").flatMap(MenuText.init) ?? .both
        animatesMenu = flag("animatesMenu")
        tellsChoices = flag("tellsChoices")
        tellsFinds = flag("tellsFinds")
        tellsFights = flag("tellsFights")
        checksUpdates = flag("checksUpdates")
        readsLimits = defaults.bool(forKey: "readsLimits")
        tellsLimits = flag("tellsLimits")
        showsLimitInMenu = defaults.bool(forKey: "showsLimitInMenu")
        claudeFolders = defaults.string(forKey: ClaudeAccountRoots.addedKey) ?? ""
        limitAlarm = defaults.data(forKey: "limitAlarm").flatMap { try? JSONDecoder().decode(LimitAlarm.self, from: $0) } ?? LimitAlarm()
        returnsFromUpdate = defaults.bool(forKey: "returnsFromUpdate")
        knowsTheRopes = defaults.bool(forKey: "readTheWelcome")
        newsRead = defaults.string(forKey: "newsRead") ?? ""
        Lang.current = language
    }
}
