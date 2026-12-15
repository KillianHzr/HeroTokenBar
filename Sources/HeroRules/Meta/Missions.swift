import Foundation

/// The long list of goals, from the first stage to the last floor. Each is done once, and gives once.
public struct Mission: Sendable, Identifiable {
    public let id: String
    public let text: Phrase
    public let reward: Loot
    /// A big one: the player hears of it.
    public let isMilestone: Bool
    let measure: @Sendable (Account) -> Double
    public let goal: Double

    public func progress(_ account: Account) -> Double { min(goal, measure(account)) }
    public func isDone(_ account: Account) -> Bool { measure(account) >= goal }
}

public enum Missions {
    static func loot(_ pairs: [(Item, Double)]) -> Loot {
        var l = Loot()
        for (item, amount) in pairs { l.add(item, amount) }
        return l
    }

    public static let all: [Mission] = make()

    static func make() -> [Mission] {
        var out: [Mission] = []
        func add(_ id: String, _ text: Phrase, _ goal: Double, _ reward: [(Item, Double)], milestone: Bool = false, _ measure: @escaping @Sendable (Account) -> Double) {
            out.append(Mission(id: id, text: text, reward: loot(reward), isMilestone: milestone, measure: measure, goal: goal))
        }
        // The campaign, chapter by chapter along the road.
        for d in Difficulty.allCases {
            for c in 1...Campaign.chapters {
                let id = StageID(c, Campaign.stages, d)
                let place = Campaign.place(id).name
                add("campaign.\(d.rawValue).\(c)", Phrase("Finish chapter \(id.number), \(Phrase.inSentence(place.en))", "Terminer le chapitre \(id.number), \(Phrase.inSentence(place.fr))"), 1,
                    [(.crystals, Double(20 + 10 * d.rawValue)), (.shard(c == Campaign.chapters && d >= .brutal ? .primal : c % 3 == 0 ? .ancient : .common), 1)], milestone: c == Campaign.chapters) { a in
                    a.campaign[id.order] != nil ? 1 : 0
                }
            }
        }
        // Heroes owned, by rarity.
        for (rarity, steps) in [(Rarity.rare, [1, 5, 10, 25, 50]), (.epic, [1, 3, 10, 20]), (.legendary, [1, 3, 8]), (.mythic, [1, 3])] {
            for n in steps {
                add("own.\(rarity.rawValue).\(n)", Phrase("Own \(n) \(rarity.name.en.lowercased()) \(n > 1 ? "heroes" : "hero")", "Posséder \(n) héros \(rarity.name.fr.lowercased())\(n > 1 ? "s" : "")"), Double(n),
                    [(.crystals, Double(10 * n)), (.shard(rarity >= .epic ? .sacred : .ancient), rarity >= .legendary ? 1 : 0)], milestone: n == 1 && rarity >= .legendary) { a in
                    Double(Set(a.heroes.filter { $0.data.rarity == rarity }.map(\.kind)).count)
                }
            }
        }
        // Stars.
        for stars in 3...6 {
            for n in [1, 3, 5] {
                add("stars.\(stars).\(n)", Phrase("Have \(n) \(n > 1 ? "heroes" : "hero") at \(stars) stars", "Avoir \(n) héros à \(stars) étoiles"), Double(n),
                    [(.spirit(stars: min(5, stars)), 1), (.crystals, Double(stars * 10))], milestone: stars == 6 && n == 1) { a in Double(a.heroes.filter { $0.stars >= stars }.count) }
            }
        }
        // Levels, ascension, books, masteries.
        for level in [20, 40, 60] {
            add("level.\(level)", Phrase("Take a hero to level \(level)", "Monter un héros au niveau \(level)"), 1, [(.gold, Double(level * 2_000))]) { a in
                a.heroes.contains { ($0.stars - 1) * 10 + $0.level >= level + ($0.stars - 1) * 10 && $0.level >= min(level, $0.cap) && $0.stars * 10 >= level } ? 1 : 0
            }
        }
        for n in [1, 3, 6] { add("ascend.\(n)", Phrase("Ascend a hero \(n) times", "Faire \(n) ascensions à un même héros"), Double(n), [(.potion(.void, size: 2), 2)]) { a in Double(a.heroes.map(\.ascension).max() ?? 0) } }
        for n in [5, 20, 50] { add("books.\(n)", Phrase("Read \(n) skill books", "Lire \(n) grimoires"), Double(n), [(.book(.rare), 2)]) { a in a.tally["books"] ?? 0 } }
        for n in [3, 12, 24] { add("masteries.\(n)", Phrase("Learn \(n) masteries", "Apprendre \(n) maîtrises"), Double(n), [(.scroll(.advanced), 5)]) { a in a.tally["masteries"] ?? 0 } }
        // Gear.
        for (level, n) in [(8, 6), (12, 6), (16, 1), (16, 9)] {
            add("gear.\(level).\(n)", Phrase("Have \(n) \(n > 1 ? "pieces" : "piece") at +\(level)", "Avoir \(n) \(n > 1 ? "pièces" : "pièce") à +\(level)"), Double(n), [(.gold, Double(level * 3_000))], milestone: level == 16 && n == 9) { a in
                Double(a.pieces.filter { $0.level >= level }.count)
            }
        }
        for set in GearSet.allCases where set.pieces == 4 {
            add("set.\(set.rawValue)", Phrase("Complete a \(set.name.en) set", "Compléter un set \(set.name.fr)"), 1, [(.crystals, 30)]) { a in
                a.heroes.contains { GearSet.complete(a.gear(of: $0)).contains { $0.0 == set } } ? 1 : 0
            }
        }
        // Dungeons.
        for d in Dungeon.allCases {
            for stage in [5, 10, 15, 20, 25] {
                add("dungeon.\(d.rawValue).\(stage)", Phrase("\(d.name.en): stage \(stage)", "\(d.name.fr) : étape \(stage)"), 1,
                    [(.crystals, Double(stage * 2)), (.shard(stage == 25 ? .sacred : .ancient), stage >= 20 ? 1 : 0)], milestone: stage == 25) { a in (a.dungeons[d.rawValue] ?? 0) >= stage ? 1 : 0 }
            }
        }
        // The spire, the trials, the colossus, the arena.
        for floor in stride(from: 10, through: Tower.floors, by: 10) {
            add("tower.\(floor)", Phrase("Spire: floor \(floor)", "Flèche : étage \(floor)"), 1, [(.crystals, Double(floor / 2))], milestone: floor == Tower.floors) { a in a.tower >= floor ? 1 : 0 }
        }
        for faction in Faction.all {
            for stage in [7, 14, 21] {
                add("trial.\(faction.id).\(stage)", Phrase("\(faction.name.en) trial: stage \(stage)", "Épreuve \(faction.name.fr) : étape \(stage)"), 1, [(.crystals, Double(stage * 3))], milestone: stage == 21) { a in
                    (a.trials[faction.id] ?? 0) >= stage ? 1 : 0
                }
            }
        }
        for level in Colossus.Level.allCases {
            add("colossus.\(level.rawValue)", Phrase("The Colossus, \(level.name.en.lowercased()): best chest", "Le Colosse, \(level.name.fr.lowercased())\u{00A0}: meilleur coffre"), 1,
                [(.shard(level.rawValue >= 3 ? .sacred : .ancient), 1)], milestone: level.rawValue >= 4) { a in (a.colossus[level.rawValue] ?? 0) >= level.chests[5] ? 1 : 0 }
        }
        for league in Arena.League.allCases.dropFirst() {
            add("arena.\(league.rawValue)", Phrase("Arena: reach \(league.name.en)", "Arène : atteindre \(league.name.fr)"), 1, [(.medals, Double(100 * league.rawValue)), (.crystals, 50)], milestone: true) { a in
                a.arena.bestLeague >= league.rawValue ? 1 : 0
            }
        }
        // The index.
        for n in [25, 50, 100, 200, 400, 693] {
            add("index.\(n)", Phrase("Index: \(n) heroes", "Index : \(n) héros"), Double(n), [(.shard(n >= 400 ? .primal : n >= 200 ? .sacred : .ancient), 1), (.crystals, Double(n))], milestone: n >= 200) { a in Double(a.index.count) }
        }
        for n in [10, 50, 100, 300, 1_000] {
            add("summons.\(n)", Phrase("Summon \(n) heroes", "Invoquer \(n) héros"), Double(n), [(.shard(.ancient), Double(max(1, n / 50)))]) { a in a.tally["summons"] ?? 0 }
        }
        return out
    }
}
