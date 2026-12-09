import Observation
import SwiftUI

enum Tab: String, CaseIterable {
    case descent, team, call, collection, guild

    var name: String {
        switch self {
        case .descent: tr("Adventure", "Aventure")
        case .team: tr("Heroes", "Héros")
        case .call: tr("Summon", "Invoquer")
        case .collection: tr("Collection", "Collection")
        case .guild: tr("Citadel", "Citadelle")
        }
    }

    var symbol: String {
        switch self {
        case .descent: "map.fill"
        case .team: "person.3.fill"
        case .call: "flame.fill"
        case .collection: "books.vertical.fill"
        case .guild: "house.lodge.fill"
        }
    }
}

/// A page opened over a tab. One page, one subject.
enum Page: Hashable {
    /// Someone of the cast, whether they answered yet or not.
    case hero(String)
    case map
    case items
    case item(String)
    case relics
    case blessing
    case path
    case effects
    case bestiary(Biome)
    case creature(String)
    case tokens
    case journal
    case sky
    case newAge
    case settings
    case accounts
    case news
    case odds
    case wish
    case help
}

@MainActor @Observable
final class Navigator {
    enum CollectionPart: Hashable { case heroes, bestiary, relics, feats }
    enum HeroPart: Hashable { case summary, gear, skills, talents }

    var tab = Tab.descent { didSet { if tab != oldValue { path = []; topic = nil } } }
    var path: [Page] = []
    var collectionPart = CollectionPart.heroes
    /// What a hero's page opens on.
    var heroPart = HeroPart.summary
    /// The building the guild's page opens on.
    var building: Building?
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

    /// Where a decision is made.
    func decide(_ decision: Decision, _ guild: GuildState) {
        switch decision {
        case .greet, .summon: go(.call)
        case .blessing: open(.blessing)
        case .path: open(.path)
        case .relic: open(.relics)
        case .talent(let hero):
            heroPart = .talents
            open(.hero(guild.hero(hero)?.cast ?? hero))
        case .training: go(.team)
        case .building(let building):
            self.building = building
            go(.guild)
        }
    }
}
