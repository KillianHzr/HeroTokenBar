import Foundation

/// Every hero of the game, read once from `Data/roster.json` (made by `scripts/make-roster.py`), with stats and skills
/// made here from what the file says.
public enum Roster {
    struct Entry: Decodable {
        struct Words: Decodable { let en: String; let fr: String }
        let id: String
        let name: Words
        let title: Words
        let faction: String
        let affinity: Affinity
        let rarity: String
        let role: Role
        let tribe: String?
        let cardAttack: Int
        let cardHealth: Int
        let isBoss: Bool
        let isGiven: Bool
        let size: [Int]
    }

    public static let all: [HeroData] = load()
    public static let byID: [String: HeroData] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    public static func of(_ rarity: Rarity) -> [HeroData] { all.filter { $0.rarity == rarity } }
    public static func of(faction: String) -> [HeroData] { all.filter { $0.faction == faction } }

    static func load() -> [HeroData] {
        guard let url = file(), let data = try? Data(contentsOf: url), let entries = try? JSONDecoder().decode([Entry].self, from: data) else { return [] }
        return entries.map(make)
    }

    /// Where the roster is: beside the app's own resources in a packed app, in SwiftPM's bundle otherwise.
    static func file() -> URL? {
        let name = "HeroTokenBar_HeroRules.bundle"
        let beside = Bundle.main.executableURL?.resolvingSymlinksInPath().deletingLastPathComponent()
        for base in [Bundle.main.resourceURL, Bundle.main.bundleURL, beside].compactMap({ $0 }) {
            for root in [base.appendingPathComponent(name), base.appendingPathComponent(name).appendingPathComponent("Contents/Resources")] {
                let url = root.appendingPathComponent("Data/roster.json")
                if FileManager.default.fileExists(atPath: url.path) { return url }
            }
        }
        return Bundle.module.url(forResource: "roster", withExtension: "json", subdirectory: "Data")
    }

    static let rarities: [String: Rarity] = ["common": .common, "uncommon": .uncommon, "rare": .rare, "epic": .epic, "legendary": .legendary, "mythic": .mythic]

    static func make(_ e: Entry) -> HeroData {
        let rarity = rarities[e.rarity] ?? .rare
        var dice = Dice(Dice.hash("base:" + e.id))
        var base = BaseStats.of(e.role, rarity: rarity, dice: &dice)
        // The card's own build leans the hero: a sturdy card more health, a fierce one more attack.
        let attack = Double(max(1, e.cardAttack)), health = Double(max(1, e.cardHealth)), lean = (attack - health) / (attack + health)
        base[.attack] = (base[.attack] * (1 + 0.12 * lean)).rounded()
        base[.health] = (base[.health] * (1 - 0.12 * lean)).rounded()
        if e.isBoss { base[.health] *= 1.3 }
        let theme = Faction.byID[e.faction]?.theme ?? Kit.Theme([Phrase("of Legend", "de légende")])
        let kit = Kit.make(id: e.id, role: e.role, rarity: rarity, theme: theme)
        return HeroData(id: e.id, name: Phrase(e.name.en, e.name.fr), title: Phrase(e.title.en, e.title.fr), faction: e.faction, affinity: e.affinity,
                        rarity: rarity, role: e.role, tribe: e.tribe, base: base, skills: kit.skills, lead: kit.lead, isGiven: e.isGiven, isBoss: e.isBoss)
    }
}
