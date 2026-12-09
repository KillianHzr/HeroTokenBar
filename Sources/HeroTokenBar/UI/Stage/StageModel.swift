import Observation
import SwiftUI

/// What the stage shows: the company on its way, then each room as it is crossed.
@MainActor @Observable
final class StageModel {
    enum Scene {
        case walk
        case battle(BattleFilm)
        case room(RoomReport, floor: Int)
    }

    private(set) var scene = Scene.walk
    /// When the scene began.
    private(set) var start = Date()
    /// What the last room gave, shown over the ground for a while.
    private(set) var gains: Gains?
    /// How far the company has walked, in points, when the walk began.
    @ObservationIgnored private(set) var ground = 0.0
    /// Tokens that just came in, and whose: they fall on the team from the menu bar.
    private(set) var offering: Offering?
    @ObservationIgnored private var queue: [(LogEntry, BattleRecord?)] = []
    @ObservationIgnored private var lastSeen = -1
    @ObservationIgnored private var play: Task<Void, Never>?
    /// Tokens came in lately: the company walks; otherwise it waits by the lantern.
    var isMoving = false

    struct Offering: Equatable {
        var tokens: Int
        var tool: String
        var date: Date
    }

    static let offeringLength = 3.2
    static let walkSpeed = 26.0
    static let gainsLength = 2.4
    static let roomLength = 2.6
    /// The company walks this long after the last tokens, then waits by the lantern.
    static let restAfter: TimeInterval = 240

    /// Tokens went into the lantern a moment ago.
    static func walks(lastBurn: Date?, now: Date) -> Bool {
        guard let lastBurn else { return false }
        return now.timeIntervalSince(lastBurn) < restAfter
    }

    /// From now on, rooms crossed are shown. `replaying`: the last battle first.
    func begin(_ store: GameStore, replaying: Bool) {
        lastSeen = store.guild.nextEntry - 1
        queue = []
        if replaying, let last = store.battles.last { watch(last, store) }
    }

    func follow(_ store: GameStore) {
        let fresh = store.guild.journal.filter { $0.id > lastSeen }
        guard !fresh.isEmpty else { return }
        lastSeen = store.guild.nextEntry - 1
        for entry in fresh {
            guard case .room(let room) = entry.kind else { continue }
            queue.append((entry, room.kind.isBattle ? store.battles.first { $0.id == entry.id } : nil))
        }
        // Too many to watch: the latest are enough.
        if queue.count > 3 { queue.removeFirst(queue.count - 3) }
        next(store)
    }

    func watch(_ record: BattleRecord, _ store: GameStore) {
        play?.cancel()
        play = nil
        queue = []
        show(record, store)
    }

    private func next(_ store: GameStore) {
        guard play == nil else { return }
        guard !queue.isEmpty else {
            walk()
            return
        }
        let (entry, record) = queue.removeFirst()
        guard case .room(let room) = entry.kind else { return }
        if let record {
            show(record, store)
        } else {
            gains = room.gains.isEmpty ? nil : room.gains
            set(.room(room, floor: entry.floor))
            finish(after: StageModel.roomLength, store)
        }
    }

    private func show(_ record: BattleRecord, _ store: GameStore) {
        for hero in store.guild.heroes { BattleFilm.heroes[hero.id] = hero }
        let film = BattleFilm(record)
        gains = nil
        set(.battle(film))
        play = Task {
            try? await Task.sleep(for: .seconds(film.length))
            guard !Task.isCancelled else { return }
            let entry = store.guild.journal.first { $0.id == record.id }
            if case .room(let room)? = entry?.kind, !room.gains.isEmpty { gains = room.gains }
            try? await Task.sleep(for: .seconds(film.won ? StageModel.gainsLength : 1.2))
            guard !Task.isCancelled else { return }
            play = nil
            next(store)
        }
    }

    private func finish(after seconds: Double, _ store: GameStore) {
        play = Task {
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            play = nil
            next(store)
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
        gains = nil
        set(.walk)
    }

    /// Where the walls are: they slide while the company walks, and stand still while it fights.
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
