import Foundation

/// The four who march, ready to fight: every perk counted once, for them and against their foes.
struct Company: Sendable {
    let heroes: [Hero]
    let sheets: [Sheet]
    let foePerks: [Perk]
    var gold = 0.0, luck = 0.0, insight = 0.0
    var recovery = Hall.recovery
    var flaskHealing = Hall.flaskHealing
    var flasks = Hall.flasks
    /// What a trap's damage is multiplied by.
    var trapShare = 1.0

    init(_ heroes: [Hero], shared: [Perk]) {
        let own = heroes.map(\.perks)
        // Auras reach everyone, their holder included.
        let resonance = Origin.resonances(heroes).flatMap { $0.origin.resonance($0.count) }
        let common = shared + resonance + own.flatMap { $0 }.filter { if case .aura = $0 { return true }; return false }
        self.heroes = heroes
        sheets = heroes.map { Sheet($0, shared: common) }
        let everything = shared + own.flatMap { $0 }
        foePerks = everything.filter { if case .foes = $0 { return true }; return false }
        var traps = 0.0, flaskPower = 0.0
        for perk in everything {
            switch perk {
            case .stat(.gold, let v): gold += v
            case .stat(.luck, let v): luck += v
            case .stat(.insight, let v): insight += v
            case .recovery(let v): recovery += v
            case .flaskPower(let v): flaskPower += v
            case .flasks(let n): flasks += n
            case .trapSense(let v): traps += v
            default: break
            }
        }
        for hero in heroes { insight += hero.heroClass.data.points[.insight] ?? 0 }
        flaskHealing *= 1 + flaskPower / 100
        trapShare = min(2.5, max(0.1, 1 - traps / 100))
        flasks = max(0, flasks)
    }

    init(_ state: GuildState, at date: Date, inRift: Bool = false) {
        self.init(state.marching, shared: state.sharedPerks(at: date, inRift: inRift))
    }

    var fighters: [Fighter] { zip(heroes, sheets).map { $1.fighter($0) } }

    var isDown: Bool { heroes.allSatisfy(\.isDown) }

    /// The company's strength in one number.
    var rating: Double { zip(heroes, sheets).reduce(0) { $0 + $1.1.rating($1.0.heroClass, level: $1.0.level) } }
}
