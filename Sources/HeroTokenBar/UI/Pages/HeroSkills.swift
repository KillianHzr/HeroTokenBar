import HeroRules
import SwiftUI

/// A hero's skills, one row each: its name, its cooldown, its level, what it does first; the rest behind a tap. Then its gift
/// as a leader. The steward reads the books.
struct HeroSkillsPart: View {
    let store: AccountStore
    let hero: Hero

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                KitSection(text: tr("Skills", "Compétences"),
                           trailing: hero.booksLeft > 0 ? tr("\(hero.booksLeft) books to the top", "encore \(hero.booksLeft) grimoires") : tr("all at their best", "toutes au mieux"))
                InfoButton(.skills)
            }
            ForEach(Array(hero.skills.enumerated()), id: \.offset) { k, skill in
                if k > 0 { Divider().opacity(0.5) }
                HeroSkillRow(skill: skill, level: hero.skillLevels.indices.contains(k) ? hero.skillLevels[k] : 1)
            }
            Divider().opacity(0.5)
            HeroLeaderRow(lead: hero.data.lead)
        }
        .kitCard()
    }
}

/// One skill in a row: its symbol, name, cooldown and level, then its first sentence; a tap shows the rest and what books add.
struct HeroSkillRow: View {
    let skill: SkillData
    /// The level reached, or nil for the roster's skill.
    var level: Int?
    @State private var isOpen = false

    var body: some View {
        let lines = HeroWords.sentences(skill), top = skill.upgrades.count + 1
        let first = HeroWords.opening(skill)
        let more = lines.count > 1 || !skill.upgrades.isEmpty
        Button { if more { withAnimation(.easeOut(duration: 0.15)) { isOpen.toggle() } } } label: {
            HStack(alignment: .top, spacing: 10) {
                KitIcon(symbol: HeroWords.symbol(skill), color: skill.kind == .passive ? Kit.rarity(.common) : Kit.action, size: 30)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(skill.name.text).font(Kit.strong).lineLimit(2).fixedSize(horizontal: false, vertical: true).layoutPriority(1)
                        HStack(spacing: 3) {
                            if skill.kind == .active { Image(systemName: "arrow.clockwise").font(.system(size: 8.5, weight: .bold)) }
                            Text(HeroWords.short(skill))
                        }
                        .font(.system(size: 10.5, weight: .semibold)).foregroundStyle(.secondary).lineLimit(1).fixedSize()
                        .padding(.horizontal, 6).frame(height: 17).background(Capsule().fill(Kit.raised))
                        .help(skill.kind == .active ? tr("Waits this many turns between two uses", "Attend autant de tours entre deux usages") : "")
                        Spacer(minLength: 4)
                        if let level {
                            Text("\(level) / \(top)").font(.system(size: 11.5, weight: .semibold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.secondary).fixedSize()
                                .help(tr("Its level: each skill book raises it", "Son niveau : chaque grimoire le monte"))
                        }
                        // Every row keeps the chevron's place, so that the levels stay in line.
                        Image(systemName: "chevron.down").font(.system(size: 9.5, weight: .bold)).foregroundStyle(.tertiary)
                            .rotationEffect(.degrees(isOpen ? 180 : 0)).frame(width: 12).opacity(more ? 1 : 0)
                    }
                    Text(first).font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if isOpen {
                        HeroSkillLines(skill: skill, skipsFirst: true).padding(.top, 2)
                        if !skill.upgrades.isEmpty {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Image(systemName: "book.closed.fill").font(.system(size: 9.5)).foregroundStyle(.secondary)
                                Text(skill.upgrades.enumerated().map { k, u in (level.map { k + 1 < $0 } ?? false ? "✓ " : "") + HeroWords.upgrade(u) }.joined(separator: " · "))
                                    .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.top, 2)
                        }
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// What a skill does, sentence by sentence: the same words on the hero's page and in the index.
struct HeroSkillLines: View {
    let skill: SkillData
    /// The first sentence is already shown in its row.
    var skipsFirst = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(Array(HeroWords.sentences(skill).enumerated().dropFirst(skipsFirst ? 1 : 0)), id: \.offset) { _, line in
                Text(line).font(Kit.small).foregroundStyle(.primary.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Its gift as a leader, or that it has none.
struct HeroLeaderRow: View {
    let lead: Lead?

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            KitIcon(symbol: "crown.fill", color: lead == nil ? Kit.rarity(.common) : Kit.gold, size: 30)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(tr("Leader", "Chef")).font(Kit.strong)
                    Spacer(minLength: 4)
                    InfoButton(.leader).padding(.vertical, -4)
                }
                Text(lead.map(HeroWords.lead) ?? tr("No gift: rare heroes and better have one.", "Aucun talent : les héros rares et mieux en ont un."))
                    .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
