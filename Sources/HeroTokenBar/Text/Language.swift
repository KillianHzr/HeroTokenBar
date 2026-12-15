import Foundation
import HeroRules

/// The languages the game speaks.
enum Language: String, Codable, CaseIterable, Sendable {
    case en, fr

    /// Its own name, for the settings.
    var label: String {
        switch self {
        case .en: "English"
        case .fr: "Français"
        }
    }

    /// The Mac's first language the game knows, English otherwise.
    static func preferred(_ identifiers: [String] = Locale.preferredLanguages) -> Language {
        for identifier in identifiers {
            if let match = Language(rawValue: String(identifier.prefix(2)).lowercased()) { return match }
        }
        return .en
    }

    var locale: Locale { Locale(identifier: self == .fr ? "fr_FR" : "en_US") }
}

/// The language in use. Written on the main thread when the player changes it, read by every text.
enum Lang {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var value = Language.preferred()

    static var current: Language {
        get { lock.withLock { value } }
        set { lock.withLock { value = newValue } }
    }

    /// The colon and its spaces.
    static var colon: String { current == .fr ? "\u{00A0}: " : ": " }
}

/// A text in every language of the game.
struct Phrase: Sendable, Equatable, Hashable {
    let en: String
    let fr: String

    init(_ en: String, _ fr: String) {
        self.en = en
        self.fr = fr
    }

    func `in`(_ language: Language) -> String {
        switch language {
        case .en: en
        case .fr: fr
        }
    }

    var text: String { self.in(Lang.current) }
}

/// The text in the language in use.
func tr(_ en: @autoclosure () -> String, _ fr: @autoclosure () -> String) -> String {
    switch Lang.current {
    case .en: en()
    case .fr: fr()
    }
}

/// A count and its noun: `count(3, "room", "rooms", "salle", "salles")`. French keeps the singular under two.
func count(_ n: Int, _ one: String, _ many: String, _ un: String, _ des: String) -> String {
    switch Lang.current {
    case .en: "\(Numbers.short(n)) \(n == 1 ? one : many)"
    case .fr: "\(Numbers.short(n)) \(abs(n) < 2 ? un : des)"
    }
}

extension HeroRules.Phrase {
    /// The text in the language in use.
    var text: String { Lang.current == .en ? en : fr }
}
