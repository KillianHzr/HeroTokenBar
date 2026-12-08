import Foundation

/// One way to get a flame of a kind, and how far the guild is from it.
struct FlameSource: Identifiable {
    enum Place: Hashable { case missions, map, rift, bestiary(Biome) }

    let place: Place
    let text: String
    /// "3-7", "12 / 25".
    let count: String
    /// 0 to 1; nothing when it is a matter of luck or of waiting.
    let share: Double?

    var id: Place { place }

    /// Every way to one, the closest first.
    static func of(_ grade: Flame, _ guild: GuildState) -> [FlameSource] {
        var out: [FlameSource] = []
        let floor = region(grade, after: guild.delve.record), goal = Waypoint(floor: floor)
        let name = goal.campaign == guild.waypoint.campaign ? "\(goal.region)" : tr("\(goal.region) of campaign \(Waypoint.roman(goal.campaign))", "\(goal.region) de la campagne \(Waypoint.roman(goal.campaign))")
        out.append(FlameSource(place: .map, text: tr("Conquer region \(name)", "Conquérir la région \(name)"), count: tr("now \(guild.waypoint.text)", "tu es en \(guild.waypoint.text)"), share: Double(guild.delve.record) / Double(floor + 1)))
        if grade != .gold {
            let odds = Numbers.percent(BountyBoard.silverOdds * 100), done = guild.board.bounties.filter(\.isPaid).count
            let text = grade == .plain ? tr("Finish the three daily missions", "Finir les trois missions du jour") : tr("Daily missions: \(odds) chance of a silver one", "Missions du jour : \(odds) de chances qu'elle soit d'argent")
            out.append(FlameSource(place: .missions, text: text, count: guild.board.isBonusPaid ? tr("tomorrow", "demain") : "\(done) / 3", share: grade == .plain && !guild.board.isBonusPaid ? Double(done) / 3 : nil))
        }
        if let step = stride(from: 5, through: 100, by: 5).first(where: { Rift.reward(step: $0) == .flame(grade) }) {
            let isOpen = guild.bestEver >= Rift.opensAt, isTaken = guild.rift.rewarded >= step
            out.append(FlameSource(place: .rift, text: tr("Reach step \(step) of the Rift, once a week", "Atteindre le palier \(step) de la Faille, une fois par semaine"),
                                   count: !isOpen ? tr("after region 1", "après la région 1") : isTaken ? tr("next week", "semaine prochaine") : "\(guild.rift.best) / \(step)", share: isOpen && !isTaken ? Double(guild.rift.best) / Double(step) : nil))
        }
        if let (biome, goal, have) = page(grade, guild) {
            let all = Bestiary.creatures(of: biome).count
            out.append(FlameSource(place: .bestiary(biome), text: tr("Bestiary, \(biome.name.en): \(Perk.lowered(BestiaryPage.meaning(goal)))", "Bestiaire, \(biome.name.fr) : \(Perk.lowered(BestiaryPage.meaning(goal)))"), count: "\(have) / \(all)", share: Double(have) / Double(all)))
        }
        return out.sorted { ($0.share ?? -1) > ($1.share ?? -1) }
    }

    /// The last floor of the next region whose boss carries one.
    static func region(_ grade: Flame, after record: Int) -> Int {
        var floor = DelveRules.bossFloor(after: record)
        while DelveRules.flame(floor: floor) != grade { floor += Biome.floors }
        return floor
    }

    /// The page of the bestiary closest to giving one.
    private static func page(_ grade: Flame, _ guild: GuildState) -> (Biome, Bestiary.Goal, Int)? {
        let goals: [Bestiary.Goal] = [.plain: [.met], .silver: [.mastered], .gold: [.strange, .gilded]][grade]!
        var best: (Biome, Bestiary.Goal, Int)?
        for biome in Biome.allCases {
            for goal in goals where !guild.tally.pages.contains(Bestiary.key(biome, goal)) {
                let have = Bestiary.progress(goal, of: biome, in: guild.tally)
                if have > best?.2 ?? -1 { best = (biome, goal, have) }
            }
        }
        return best
    }
}
