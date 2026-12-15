import HeroRules
import SwiftUI

/// Something that waits for the player, listed on the home page. Each says what it is and goes where it is done.
enum Decision: Hashable, Identifiable {
    case shards(ShardKind, Int)
    case fusion
    case rankUp(String)
    case ascend(String)
    case training
    case hall
    case books(String)

    var id: String {
        switch self {
        case .shards(let k, _): "shards.\(k.rawValue)"
        case .fusion: "fusion"
        case .rankUp(let h): "rank.\(h)"
        case .ascend(let h): "ascend.\(h)"
        case .training: "training"
        case .hall: "hall"
        case .books(let h): "books.\(h)"
        }
    }

    @MainActor
    static func open(_ store: AccountStore) -> [Decision] {
        let account = store.account
        var out: [Decision] = []
        for kind in ShardKind.allCases where account.wallet[.shard(kind)] >= 1 { out.append(.shards(kind, Int(account.wallet[.shard(kind)]))) }
        let fusion = Fusion.of(month: account.towerMonth)
        if fusion.parts.allSatisfy({ part in account.heroes.contains { $0.kind == part } }) { out.append(.fusion) }
        // The rest (stars, ascensions, books, the hall, training seats) the steward does by itself.
        return out
    }

    @MainActor
    func title(_ store: AccountStore) -> String {
        func name(_ id: String) -> String { store.hero(id)?.data.name.text ?? "" }
        switch self {
        case .shards(let kind, let n): return tr("\(n) × \(kind.name.en) to open", "\(n) × \(kind.name.fr) à ouvrir")
        case .fusion: return tr("A fusion is ready", "Une fusion est prête")
        case .rankUp(let h): return tr("\(name(h)) can gain a star", "\(name(h)) peut gagner une étoile")
        case .ascend(let h): return tr("\(name(h)) can ascend", "\(name(h)) peut faire une ascension")
        case .training: return tr("A training seat is free", "Une place d'entraînement est libre")
        case .hall: return tr("The hall can grow", "Le hall peut grandir")
        case .books(let h): return tr("A book for \(name(h))", "Un grimoire pour \(name(h))")
        }
    }

    var symbol: String {
        switch self {
        case .shards: "seal.fill"
        case .fusion: "atom"
        case .rankUp: "star.circle.fill"
        case .ascend: "flask.fill"
        case .training: "figure.martial.arts"
        case .hall: "building.columns.fill"
        case .books: "book.closed.fill"
        }
    }

    @MainActor
    func go(_ navigator: Navigator) {
        switch self {
        case .shards: navigator.go(.summon)
        case .fusion: navigator.go(.summon, .fusion)
        case .rankUp(let h), .ascend(let h), .books(let h):
            navigator.heroPart = .growth
            navigator.go(.heroes, .hero(h))
        case .training: navigator.go(.heroes, .team("training"))
        case .hall: navigator.go(.citadel, .hall)
        }
    }
}
