import HeroRules
import Observation
import SwiftUI

/// What the stage shows: the team on its way, then each battle as it is fought.
@MainActor @Observable
final class StageModel {
    enum Scene {
        case walk
        case battle(BattleFilm, venue: String, loot: Loot)
    }

    private(set) var scene = Scene.walk
    /// When the scene began.
    private(set) var start = Date()
    /// How far the team has walked, in points, when the walk began.
    @ObservationIgnored private(set) var ground = 0.0
    /// Tokens that just came in, and whose: they fall on the team from the menu bar.
    private(set) var offering: Offering?
    @ObservationIgnored private var queue: [Play.Fought] = []
    @ObservationIgnored private var lastSeen = 0
    @ObservationIgnored private var play: Task<Void, Never>?
    /// Tokens came in lately: the team walks; otherwise it waits by the lantern.
    var isMoving = false

    struct Offering: Equatable {
        var tokens: Int
        var tool: String
        var date: Date
    }

    static let offeringLength = 3.2
    static let walkSpeed = 26.0
    /// The team walks this long after the last tokens, then waits by the lantern.
    static let restAfter: TimeInterval = 240

    /// Tokens went into the lantern a moment ago.
    static func walks(lastBurn: Date?, now: Date) -> Bool {
        guard let lastBurn else { return false }
        return now.timeIntervalSince(lastBurn) < restAfter
    }

    /// From now on, battles fought are shown. `replaying`: the last one first.
    func begin(_ store: AccountStore, replaying: Bool) {
        lastSeen = store.foughtCount
        queue = []
        if replaying, let last = store.battles.last { watch(last) }
    }

    /// New battles go in line; too many, the latest are enough.
    func follow(_ store: AccountStore) {
        let fresh = store.battles.suffix(max(0, min(store.battles.count, store.foughtCount - lastSeen)))
        lastSeen = store.foughtCount
        queue.append(contentsOf: fresh)
        if queue.count > 2 { queue.removeFirst(queue.count - 2) }
        next()
    }

    func watch(_ fought: Play.Fought) {
        play?.cancel()
        play = nil
        queue = []
        show(fought)
    }

    private func next() {
        guard play == nil else { return }
        guard !queue.isEmpty else { return walk() }
        show(queue.removeFirst())
    }

    private func show(_ fought: Play.Fought) {
        let film = BattleFilm(fought)
        set(.battle(film, venue: fought.venue, loot: fought.loot))
        play = Task {
            try? await Task.sleep(for: .seconds(film.length))
            guard !Task.isCancelled else { return }
            play = nil
            next()
        }
    }

    /// Several reads in a row are one gift that grows.
    func offer(_ tokens: Int, from tool: String, at date: Date = Date()) {
        guard tokens > 0 else { return }
        if var last = offering, last.tool == tool, date.timeIntervalSince(last.date) < 1 {
            last.tokens += tokens
            offering = last
        } else {
            offering = Offering(tokens: tokens, tool: tool, date: date)
        }
    }

    private func set(_ new: Scene) {
        ground = distance(at: Date())
        scene = new
        start = Date()
    }

    private func walk() {
        if case .walk = scene { return }
        set(.walk)
    }

    /// Where the walls are: they slide while the team walks, and stand still while it fights.
    func distance(at date: Date) -> Double {
        guard case .walk = scene, isMoving else { return ground }
        return ground + date.timeIntervalSince(start) * StageModel.walkSpeed
    }

    /// Nothing left to show.
    var isIdle: Bool { if case .walk = scene { queue.isEmpty && play == nil } else { false } }

    func setMoving(_ moving: Bool) {
        guard moving != isMoving else { return }
        ground = distance(at: Date())
        if case .walk = scene { start = Date() }
        isMoving = moving
    }
}
