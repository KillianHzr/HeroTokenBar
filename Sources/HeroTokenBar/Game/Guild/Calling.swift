import Foundation

/// One answer to the lantern.
struct Called: Codable, Sendable, Equatable, Identifiable {
    var id: Int
    var figure: String
    var grade: Flame
    /// Never seen before; otherwise they awaken.
    var isNew: Bool
    /// Awakenings once they have answered.
    var stars: Int
    var isPrismatic: Bool
    /// Fully awakened already: what they leave instead.
    var crests = 0
    var date: Date

    var who: Figure { Cast.byID[figure] ?? Cast.all[0] }
}

/// Where the guild stands with the lantern: what it is owed, whom it wishes for.
struct CallState: Codable, Sendable, Equatable {
    var total = 0
    var sinceEpic = 0
    var sinceLegendary = 0
    /// The hero hoped for, legendary or mythic.
    var wish: String?
    /// The last one of that rank was somebody else: the next will not be.
    var isWishSure = false
    /// Those who came and have not been greeted yet.
    var unseen: [Called] = []
    /// The latest, newest first.
    var history: [Called] = []

    static let historyLength = 40
}

/// The rules of the lantern. Heroes are rare on purpose: about one call a day, and the best of them take months.
enum Calling {
    /// An epic comes at the latest after this many calls.
    static let epicPatience = 10

    /// A legendary, or better: each level of the tavern shortens the wait.
    static func legendaryPatience(tavern: Int) -> Int { max(45, 70 - tavern) }

    /// Of those owed or drawn legendary, the share that is mythic.
    static let mythicShare = 0.15

    static func odds(_ grade: Flame, tavern: Int) -> [(Rarity, Double)] {
        let base: [Double] = switch grade {
        case .plain: [88.5, 10.1, 1.2, 0.2]
        case .silver: [66, 29.6, 3.8, 0.6]
        case .gold: [0, 82, 15.5, 2.5]
        }
        // The tavern draws the rare ones a little closer.
        let factor = 1 + 0.02 * Double(min(25, tavern))
        let weights = zip(Cast.rarities, base).map { ($0, $0 >= .epic ? $1 * factor : $1) }
        let total = weights.reduce(0) { $0 + $1.1 }
        return weights.map { ($0.0, $0.1 / total * 100) }
    }

    /// Crests for a hero chosen by name.
    static func pactCost(_ rarity: Rarity) -> Int { [.rare: 100, .epic: 350, .legendary: 1400, .mythic: 5000][rarity] ?? 100 }

    /// Crests left by someone who has nothing more to awaken.
    static func leftover(_ rarity: Rarity) -> Int { pactCost(rarity) / 10 }

    /// Crests for one more awakening.
    static func awakeningCost(_ hero: Hero) -> Int {
        Int((Double(pactCost(hero.rarity)) * 0.4 * (1 + 0.25 * Double(hero.stars))).rounded())
    }

    static let prismaticOdds = 1.0 / 60
}

extension Delver {
    /// The level a newcomer starts at: a little behind the company. The player trains them, and is told who is worth it.
    var newcomerLevel: Int { max(1, (state.marching.map(\.level).max() ?? 1) - 4) }

    /// A flame is given to the lantern, and someone answers.
    @discardableResult
    mutating func call(_ grade: Flame) -> Called? {
        guard state.count(grade) > 0 else { return nil }
        state.flames[grade.rawValue]! -= 1
        if state.flameTotal == 0 { state.waiting["flame"] = nil }
        state.calls.total += 1
        state.tally["calls"] += 1
        var dice = Dice(state.seed, 0xCA11, UInt64(state.calls.total))
        let figure = answer(drawRarity(grade, &dice), &dice)
        return welcome(figure, grade: grade, isPrismatic: dice.chance(Calling.prismaticOdds))
    }

    private mutating func drawRarity(_ grade: Flame, _ dice: inout Dice) -> Rarity {
        var rarity = dice.weighted(Calling.odds(grade, tavern: state.level(.tavern)))
        state.calls.sinceEpic += 1
        state.calls.sinceLegendary += 1
        if state.calls.sinceLegendary >= Calling.legendaryPatience(tavern: state.level(.tavern)), rarity < .legendary {
            rarity = dice.chance(Calling.mythicShare) ? .mythic : .legendary
        } else if state.calls.sinceEpic >= Calling.epicPatience, rarity < .epic {
            rarity = .epic
        }
        if rarity >= .epic { state.calls.sinceEpic = 0 }
        if rarity >= .legendary { state.calls.sinceLegendary = 0 }
        return rarity
    }

    private mutating func answer(_ rarity: Rarity, _ dice: inout Dice) -> Figure {
        var pool = Cast.of(rarity)
        // While the table is still filling, whoever it lacks comes first.
        if state.heroes.count < GuildState.companySize {
            let missing = [Role.tank, .healer].filter { role in !state.heroes.contains { $0.heroClass.role == role } }
            let fitting = pool.filter { figure in !state.heroes.contains { $0.heroClass == figure.heroClass } && (missing.isEmpty || missing.contains(figure.heroClass.role)) }
            if !fitting.isEmpty { pool = fitting }
        }
        if let wish = state.calls.wish.flatMap({ Cast.byID[$0] }), wish.rarity == rarity {
            if state.calls.isWishSure || dice.chance(0.5) {
                state.calls.isWishSure = false
                return wish
            }
            state.calls.isWishSure = true
            pool.removeAll { $0.id == wish.id }
        }
        // A new face is a little likelier than one already known.
        let known = Set(state.heroes.map(\.cast))
        return dice.weighted(pool.map { ($0, known.contains($0.id) ? 1 : 1.5) })
    }

    /// Someone new joins; someone known awakens.
    @discardableResult
    mutating func welcome(_ figure: Figure, grade: Flame, isPrismatic: Bool = false) -> Called {
        let isNew: Bool
        var crests = 0
        if let k = state.heroes.firstIndex(where: { $0.cast == figure.id }) {
            isNew = false
            if state.heroes[k].stars < Hero.starCap {
                state.heroes[k].stars += 1
            } else {
                crests = Calling.leftover(figure.rarity)
                state.crests += crests
            }
            if isPrismatic, !state.heroes[k].isPrismatic { state.heroes[k].isPrismatic = true }
        } else {
            isNew = true
            var hero = Hero(id: figure.id, cast: figure.id)
            if state.hero(hero.id) != nil { hero.id = state.makeID("h") }
            hero.level = newcomerLevel
            hero.joined = now
            hero.isPrismatic = isPrismatic
            state.heroes.append(hero)
            if !hero.openTiers.isEmpty { state.waiting["talent:\(hero.id)"] = now }
            if state.company.count < GuildState.companySize {
                state.company.append(hero.id)
                if state.steward.equips { equipAll([hero.id]) }
            }
        }
        state.tally["heroes"] = Double(state.heroes.count)
        state.tally["awakenings"] = Double(state.heroes.reduce(0) { $0 + $1.stars })
        state.tally["prismatics"] = Double(state.heroes.filter(\.isPrismatic).count)
        state.tally.classes.insert(figure.heroClass.rawValue)
        state.tally["classes"] = Double(state.tally.classes.count)
        let called = Called(id: state.calls.total, figure: figure.id, grade: grade, isNew: isNew, stars: state.heroes.first { $0.cast == figure.id }?.stars ?? 0,
                            isPrismatic: isPrismatic, crests: crests, date: now)
        state.calls.unseen.append(called)
        state.calls.history.insert(called, at: 0)
        if state.calls.history.count > CallState.historyLength { state.calls.history.removeLast(state.calls.history.count - CallState.historyLength) }
        state.log(.recruit(figure.id), at: now)
        checkFeats()
        return called
    }

    /// Every flame at once; whoever comes waits to be greeted.
    mutating func callAll() {
        while let grade = Flame.allCases.last(where: { state.count($0) > 0 }) { call(grade) }
        state.waiting["flame"] = nil
    }

    /// A hero chosen by name, for crests.
    @discardableResult
    mutating func makePact(_ id: String) -> Called? {
        guard let figure = Cast.byID[id], !state.heroes.contains(where: { $0.cast == id }), state.crests >= Calling.pactCost(figure.rarity) else { return nil }
        state.crests -= Calling.pactCost(figure.rarity)
        state.calls.total += 1
        return welcome(figure, grade: .gold)
    }

    @discardableResult
    mutating func awaken(_ id: String) -> Bool {
        guard let k = state.index(id), state.heroes[k].stars < Hero.starCap, state.crests >= Calling.awakeningCost(state.heroes[k]) else { return false }
        state.crests -= Calling.awakeningCost(state.heroes[k])
        state.heroes[k].stars += 1
        state.tally["awakenings"] += 1
        return true
    }
}
