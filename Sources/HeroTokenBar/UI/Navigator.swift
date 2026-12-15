import HeroRules
import Observation
import SwiftUI

enum Tab: String, CaseIterable {
    case home, heroes, places, summon, citadel

    var name: String {
        switch self {
        case .home: tr("Home", "Accueil")
        case .heroes: tr("Heroes", "Héros")
        case .places: tr("Places", "Lieux")
        case .summon: tr("Summon", "Invoquer")
        case .citadel: tr("Citadel", "Citadelle")
        }
    }

    var symbol: String {
        switch self {
        case .home: "house.fill"
        case .heroes: "person.2.fill"
        case .places: "map.fill"
        case .summon: "sparkles"
        case .citadel: "building.columns.fill"
        }
    }
}

/// A page opened over a tab. One page, one subject.
enum Page: Hashable {
    /// A hero the player owns, by its id.
    case hero(String)
    /// Someone of the roster, owned or not, by roster id.
    case index(String)
    /// The whole roster, owned or not.
    case indexAll
    /// A venue's team and its programme.
    case team(String)
    case campaign
    case chapter(Int)
    case dungeon(Dungeon)
    case colossus
    case tower
    case trials
    case trial(String)
    case arena
    case battle(Int)
    case programme
    case gear
    case piece(String)
    case hall
    case market
    case quests
    case missions
    case event
    case odds(ShardKind)
    case fusion
    case journal
    case tokens
    case settings
    case accounts
    case news
    case help
}

@MainActor @Observable
final class Navigator {
    enum HeroPart: Hashable { case summary, skills, gear, masteries, growth }

    var tab = Tab.home { didSet { if tab != oldValue { path = []; topic = nil } } }
    var path: [Page] = []
    /// What a hero's page opens on.
    var heroPart = HeroPart.summary
    /// The account whose limits are shown, on the first page as on the statistics.
    var limitGroup: String?
    /// The word being explained, over the page.
    var topic: Topic?

    func open(_ page: Page) {
        topic = nil
        path.append(page)
    }

    func back() { if topic != nil { topic = nil } else if !path.isEmpty { path.removeLast() } }

    func go(_ tab: Tab, _ page: Page? = nil) {
        self.tab = tab
        topic = nil
        path = page.map { [$0] } ?? []
    }
}
