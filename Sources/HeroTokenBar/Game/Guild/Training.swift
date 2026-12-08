import Foundation

/// The training yard: someone at home learns much faster there, until they are level with the company.
enum Training {
    /// Against what the others at home learn.
    static let factor = 3.0
    /// The library opens the second place.
    static let secondPlace = 10

    static func places(library: Int) -> Int { library >= secondPlace ? 2 : 1 }
}

extension GuildState {
    var trainingPlaces: Int { Training.places(library: level(.library)) }
    /// The level trainees leave at: the best of the company's.
    var trainingGoal: Int { marching.map(\.level).max() ?? 1 }

    func canTrain(_ hero: Hero) -> Bool { !company.contains(hero.id) && !training.contains(hero.id) && hero.level < trainingGoal }

    /// Who would gain the most from it: those at home who would be better than some of the four, the best first.
    var promising: [(hero: Hero, weaker: [Hero])] {
        let team = marching
        return resting.filter(canTrain).map { ($0, StewardMind.outgrown(by: $0, team)) }.filter { !$0.1.isEmpty }
            .sorted { ($0.1.count, $0.0.rarity, $0.0.level, $0.0.id) > ($1.1.count, $1.0.rarity, $1.0.level, $1.0.id) }
    }
}

extension Delver {
    /// Sends someone to the yard. When it is full, they take the place of whoever came first.
    mutating func train(_ id: String) {
        guard let hero = state.hero(id), state.canTrain(hero) else { return }
        if state.training.count >= state.trainingPlaces { state.training.removeFirst(state.training.count - state.trainingPlaces + 1) }
        state.training.append(id)
        state.waiting["training"] = nil
    }

    /// Those who march, left or caught up free their place; a free place waits for the player, then for the steward.
    mutating func tendTraining(after patience: TimeInterval) {
        let guild = state
        state.training.removeAll { id in guild.hero(id).map { guild.company.contains(id) || $0.level >= guild.trainingGoal } ?? true }
        guard state.training.count < state.trainingPlaces, let next = state.promising.first else {
            state.waiting["training"] = nil
            return
        }
        let since = state.waiting["training"] ?? now
        state.waiting["training"] = since
        if state.steward.decides, now.timeIntervalSince(since) >= patience { train(next.hero.id) }
    }
}
