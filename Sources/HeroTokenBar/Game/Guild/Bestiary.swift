import Foundation

/// What the guild knows of the creatures below: a book to fill, a page for each layer of the Delve.
enum Bestiary {
    /// More damage against a known monster, percent for each step of knowledge.
    static let step = 3.0

    /// Kills for each step of knowledge; a boss is rarer, and teaches more.
    static func next(_ step: Int, isBoss: Bool) -> Int { isBoss ? [1, 3, 8, 20, 50][min(step, 4)] * Int(pow(3, Double(max(0, step - 4)))) : 10 * Int(pow(5, Double(min(step, 8)))) }

    static func knowledge(kills: Int, isBoss: Bool) -> Int {
        var steps = 0
        while steps < 9, kills >= next(steps, isBoss: isBoss) { steps += 1 }
        return steps
    }

    // MARK: Pages

    /// What fills a page, one goal after the other.
    enum Goal: Int, CaseIterable, Sendable {
        case met, studied, mastered, strange, gilded

        var name: Phrase {
            switch self {
            case .met: Phrase("All met", "Tous croisés")
            case .studied: Phrase("All studied", "Tous étudiés")
            case .mastered: Phrase("All mastered", "Tous maîtrisés")
            case .strange: Phrase("All strange", "Tous étranges")
            case .gilded: Phrase("All gilded", "Tous dorés")
            }
        }

        /// What to do to reach it.
        var meaning: Phrase {
            switch self {
            case .met: Phrase("Beat each creature once", "Battre chaque créature une fois")
            case .studied: Phrase("Beat each one 10 times, bosses once", "Battre chacune 10 fois, les boss une fois")
            case .mastered: Phrase("Beat each one 250 times, bosses 8 times", "Battre chacune 250 fois, les boss 8 fois")
            case .strange: Phrase("Beat a variant of each one", "Battre une variante de chacune")
            case .gilded: Phrase("Beat each one gilded or prismatic", "Battre chacune dorée ou prismatique")
            }
        }

        /// Knowledge every creature of the page must reach.
        var knowledge: Int { [0, 1, 3, 0, 0][rawValue] }
    }

    static func creatures(of biome: Biome) -> [Monster] { biome.data.monsters + biome.data.bosses }

    static func reaches(_ goal: Goal, _ monster: Monster, in tally: Tally) -> Bool {
        let kills = tally.kills[monster.id] ?? 0
        switch goal {
        case .met: return kills > 0
        case .studied, .mastered: return knowledge(kills: kills, isBoss: monster.isBoss) >= goal.knowledge
        case .strange: return Variant.allCases.contains { tally.slain($0, monster.id) > 0 }
        case .gilded: return tally.slain(.gilded, monster.id) + tally.slain(.prismatic, monster.id) > 0
        }
    }

    static func progress(_ goal: Goal, of biome: Biome, in tally: Tally) -> Int {
        creatures(of: biome).filter { reaches(goal, $0, in: tally) }.count
    }

    static func key(_ biome: Biome, _ goal: Goal) -> String { "\(biome.rawValue).\(goal.rawValue)" }

    /// Each goal reached is worth this for good, in percent of damage for the whole company.
    static let lore = 1.0

    static func perks(_ tally: Tally) -> [Perk] { tally.pages.isEmpty ? [] : [.aura(.damage, lore * Double(tally.pages.count))] }

    /// Every goal of every page: what the whole book is worth.
    static let total = Biome.allCases.count * Goal.allCases.count
}

extension Delver {
    /// Notes the creatures slain, then the page they fill.
    mutating func study(_ slain: [(Monster, Variant?)]) {
        for (monster, variant) in slain {
            if state.tally.kills[monster.id] == nil {
                state.tally.firstMet[monster.id] = now
                if monster.rarity >= .rare {
                    notices.append(.rareMonster(monster.id))
                    state.crests += monster.rarity == .epic ? 30 : 8
                }
            }
            state.tally.kills[monster.id, default: 0] += 1
            guard let variant else { continue }
            let isFirst = state.tally.slain(variant, monster.id) == 0
            if isFirst { notices.append(.variant(monster.id, variant)) }
            state.crests += isFirst ? variant.crests.first : variant.crests.again
            if variant == .strange { state.tally.strange[monster.id, default: 0] += 1 } else { state.tally.variants[variant.key(monster.id), default: 0] += 1 }
            state.tally["strange"] = Double(state.tally.strange.count + state.tally.variants.count)
        }
        state.tally["bestiary"] = Double(state.tally.kills.count)
        for biome in Set(slain.compactMap { Monster.home[$0.0.id] }).sorted(by: { $0.rawValue < $1.rawValue }) {
            for goal in Bestiary.Goal.allCases where !state.tally.pages.contains(Bestiary.key(biome, goal)) {
                guard Bestiary.creatures(of: biome).allSatisfy({ Bestiary.reaches(goal, $0, in: state.tally) }) else { continue }
                state.tally.pages.insert(Bestiary.key(biome, goal))
                switch goal {
                case .met: giveFlame(.plain)
                case .studied: state.crests += 40
                case .mastered: giveFlame(.silver)
                case .strange:
                    var dice = Dice(state.seed, Dice.hash("page:" + biome.rawValue))
                    giveFlame(.gold)
                    offerRelics(luck: 150, &dice)
                case .gilded:
                    giveFlame(.gold)
                    state.crests += 500
                }
                state.log(.page(biome.rawValue, goal: goal.rawValue), at: now)
                notices.append(.page(biome, goal))
            }
        }
    }
}
