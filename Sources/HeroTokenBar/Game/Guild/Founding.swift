import Foundation

/// The two who dare first: what a new player chooses between.
struct Founders: Sendable, Identifiable {
    let id: String
    let name: Phrase
    let line: Phrase
    let cast: [String]

    var figures: [Figure] { cast.compactMap { Cast.byID[$0] } }

    static let all: [Founders] = [
        Founders(id: "shield", name: Phrase("Shield, prayer", "Bouclier, prière"),
                 line: Phrase("Slow, sure, and still standing at the end.", "Lents, sûrs, et encore debout à la fin."), cast: ["pell", "solivar"]),
        Founders(id: "axe", name: Phrase("Axe, flame", "Hache, flamme"),
                 line: Phrase("It will be quick, one way or the other.", "Ce sera rapide, dans un sens ou dans l'autre."), cast: ["brannok", "cendra"]),
        Founders(id: "knife", name: Phrase("Fist, arrow", "Poing, flèche"),
                 line: Phrase("Never where the blow lands.", "Jamais là où le coup tombe."), cast: ["tavi", "rosalind"]),
    ]

    /// The founders themselves, with something to hold.
    func heroes(seed: UInt64, now: Date) -> [Hero] {
        var dice = Dice(seed, Dice.hash("founders:" + id))
        return figures.map { figure in
            var hero = Hero(id: figure.id, cast: figure.id)
            hero.joined = now
            for slot in [Slot.weapon, .armor] {
                hero[slot] = LootMaker.item(level: 1, rarity: .common, for: figure.heroClass, slot: slot, id: figure.id + slot.rawValue, dice: &dice)
            }
            return hero
        }
    }
}

extension GuildState {
    /// A new guild: two founders, a lantern, and two flames to fill the table.
    static func found(name: String, founders: Founders, seed: UInt64, pace: Double, now: Date) -> GuildState {
        var state = GuildState()
        state.name = name
        state.seed = seed
        state.founded = now
        state.pace = max(Pace.floor, pace)
        state.heroes = founders.heroes(seed: seed, now: now)
        state.company = state.heroes.map(\.id)
        state.flames = [Flame.plain.rawValue: 2]
        state.waiting["flame"] = now
        state.tally["heroes"] = Double(state.heroes.count)
        state.tally.classes = Set(state.heroes.map(\.heroClass.rawValue))
        state.tally["classes"] = Double(state.tally.classes.count)
        state.tally["depth"] = 1
        state.gold = 60
        state.log(.founded, at: now)
        var delver = Delver(state, now: now)
        delver.prepare()
        return delver.state
    }
}

extension Delver {
    /// Raises whatever building is cheapest, as long as the gold lasts, then tempers the worst-tempered gear of the four.
    mutating func invest() {
        while let next = Building.allCases.min(by: { $0.cost(level: state.level($0)) < $1.cost(level: state.level($1)) }),
              raise(next) {}
        while true {
            let worn = state.company.compactMap { id in state.index(id) }.flatMap { k in Slot.allCases.compactMap { slot in state.heroes[k][slot].map { (k, slot, $0) } } }
            let open = worn.filter { $0.2.temper < Hall.temperCap(state.level(.forge)) && $0.2.rarity >= .rare }
            guard let next = open.min(by: { Forge.temperCost($0.2) < Forge.temperCost($1.2) }), temper(next.2.id) else { break }
        }
    }

    @discardableResult
    mutating func raise(_ building: Building) -> Bool {
        let cost = building.cost(level: state.level(building))
        guard state.gold >= cost else { return false }
        state.gold -= cost
        state.hall[building.rawValue, default: 0] += 1
        return true
    }

    @discardableResult
    mutating func temper(_ id: String) -> Bool {
        guard let place = place(of: id) else { return false }
        var item = self[place]
        let cost = Forge.temperCost(item)
        guard item.temper < Hall.temperCap(state.level(.forge)), state.essence >= cost else { return false }
        state.essence -= cost
        item.temper += 1
        self[place] = item
        state.tally["temper"] += 1
        return true
    }

    /// Where an item is: on a hero or in the armory.
    enum Place { case worn(Int, Slot), stashed(Int) }

    func place(of id: String) -> Place? {
        if let k = state.stash.firstIndex(where: { $0.id == id }) { return .stashed(k) }
        for (k, hero) in state.heroes.enumerated() {
            for slot in Slot.allCases where hero[slot]?.id == id { return .worn(k, slot) }
        }
        return nil
    }

    subscript(_ place: Place) -> Item {
        get {
            switch place {
            case .worn(let k, let slot): state.heroes[k][slot]!
            case .stashed(let k): state.stash[k]
            }
        }
        set {
            switch place {
            case .worn(let k, let slot): state.heroes[k][slot] = newValue
            case .stashed(let k): state.stash[k] = newValue
            }
        }
    }
}

/// What the forge asks.
enum Forge {
    /// Essence for the next temper.
    static func temperCost(_ item: Item) -> Double {
        (3 * [1, 1.3, 1.8, 2.8, 4.5, 7][item.rarity.rawValue] * pow(Double(item.temper + 1), 1.6) * (1 + Double(item.level) / 40)).rounded(.up)
    }

    /// Essence to draw one property again.
    static func reforgeCost(_ item: Item) -> Double {
        (8 * [1, 1.3, 2, 3.5, 7, 12][item.rarity.rawValue] * (1 + Double(item.level) / 40)).rounded(.up)
    }
}
