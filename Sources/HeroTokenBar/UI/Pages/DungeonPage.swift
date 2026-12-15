import HeroRules
import SwiftUI

/// A gear dungeon, the labyrinth or a keep: its kin to switch to, where it stands with its boss in the painting, its wall if
/// it holds, the team, its twenty-five stages, what it drops, its boss's skills, the last battles there.
struct DungeonPage: View {
    let store: AccountStore
    let dungeon: Dungeon
    @Environment(Navigator.self) private var navigator

    private var account: Account { store.account }
    private var best: Int { account.dungeons[dungeon.rawValue] ?? 0 }
    private var next: Int { min(Dungeon.stages, best + 1) }
    private var isOpen: Bool { account.campaign.count >= ModeGate.stages(dungeon) }
    private var key: String { "dungeon.\(dungeon.rawValue)" }

    var body: some View {
        PageFrame(title: dungeon.name.text, purpose: purpose, topic: dungeon.keep != nil ? .keeps : .dungeons) {
            kin
            head
            if isOpen {
                ModeWall(store: store, key: key)
                ModeTeam(store: store, venue: .dungeon(dungeon, stage: next))
                stages
                drops
                boss
                ModeBattles(store: store, keys: [dungeon.keep != nil ? "keep" : key]) { battle in
                    guard dungeon.keep != nil else { return true }
                    if case .dungeon(let d?, _) = HomeSpot.of(battle.key, fought: battle.fought, account: store.account) { return d == dungeon }
                    return battle.fought == nil
                }
            } else {
                ModeLocked(store: store, needed: ModeGate.stages(dungeon))
                drops
            }
        }
    }

    private var purpose: String {
        switch dungeon {
        case .labyrinth: tr("Twenty-five stages, a boss at the end of each: mastery scrolls, better the deeper.", "Vingt-cinq étapes, un boss au bout de chacune\u{00A0}: des parchemins de maîtrise, meilleurs plus on descend.")
        case .tideKeep, .emberKeep, .groveKeep, .voidKeep: tr("Its guardian and every foe share its affinity: bring the one that beats it. Potions for ascension.", "Son gardien et tous les ennemis ont son affinité\u{00A0}: amène celle qui la bat. Des potions pour l'ascension.")
        default: tr("Twenty-five stages, a boss at the end of each: gear of its sets, rarer and with more stars the deeper. From stage 20, two pieces a win.", "Vingt-cinq étapes, un boss au bout de chacune\u{00A0}: l'équipement de ses sets, plus rare et étoilé plus on descend. Dès l'étape 20, deux pièces par victoire.")
        }
    }

    // MARK: Its kin

    /// The places of the same kind, each by its painting and how far it is: the way from one to the other.
    private var kin: some View {
        let all = Dungeon.allCases.filter { ($0.keep != nil) == (dungeon.keep != nil) }
        return HStack(spacing: 8) {
            ForEach(all, id: \.self) { d in
                let isOn = d == dungeon, reached = account.dungeons[d.rawValue] ?? 0
                let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
                Button {
                    guard !isOn else { return }
                    if case .dungeon = navigator.path.last { navigator.path[navigator.path.count - 1] = .dungeon(d) } else { navigator.open(.dungeon(d)) }
                } label: {
                    VStack(spacing: 4) {
                        Scene(VenuePlace.of(d, account).scene).frame(height: 40).frame(maxWidth: .infinity).clipShape(shape)
                            .overlay(shape.strokeBorder(isOn ? Kit.action : Kit.hairline, lineWidth: isOn ? 2 : 1))
                        HStack(spacing: 3) {
                            if let affinity = d.keep { Image(systemName: affinity.symbol).font(.system(size: 9, weight: .bold)).foregroundStyle(affinity.color) }
                            Text("\(reached)/\(Dungeon.stages)").font(Kit.figure(11.5)).foregroundStyle(isOn ? Color.primary : Color.secondary)
                        }
                        .lineLimit(1).fixedSize()
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(d.name.text)
                .accessibilityLabel(d.name.text)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    // MARK: Where it stands

    private var head: some View {
        let play = store.play()
        let line = dungeon.keep != nil
            ? PlaceLine(id: key, place: VenuePlace.of(dungeon, account), name: dungeon.name.text, state: play.state(key, venue: .dungeon(dungeon, stage: next)), line: "", value: "\(next)", unit: "", page: .dungeon(dungeon))
            : PlaceLine.dungeon(dungeon, store, play)
        let text = dungeon.keep != nil ? keepLine(line.state, play) : line.headLine
        let level = Foes.standing(dungeon.tier(next)).level
        return VenueHead(place: VenuePlace.of(dungeon, account), boss: dungeon.boss, state: line.state, line: text,
                         value: "\(next)", unit: tr("stage", "étape"),
                         progress: (Double(best) / Double(Dungeon.stages), tr("\(best) of \(Dungeon.stages) won · boss level \(level + 4) · \(dungeon.energy(next)) energy", "\(best) gagnées sur \(Dungeon.stages) · boss niveau \(level + 4) · \(dungeon.energy(next)) points d'énergie"))) {
            if isOpen { ModeSteward(store: store, venue: .dungeon(dungeon, stage: next)) }
        }
    }

    /// A keep's line: its own state, as a dungeon says it.
    private func keepLine(_ state: VenueState, _ play: Play) -> String {
        if state == .held { return account.walls[key].map { PlaceWords.since($0, now: store.now) } ?? "" }
        return PlaceLine.line(state, key: key, best: best, gate: ModeGate.keeps, store)
    }

    // MARK: Stages

    private var stages: some View {
        let wall = account.walls[key], held = wall?.isHeld == true
        return ModeStages(title: tr("Stages", "Étapes"), count: tr("\(best) of \(Dungeon.stages) won", "\(best) gagnées sur \(Dungeon.stages)"), columns: 5, numbers: Array(1...Dungeon.stages),
                          legend: dungeon.sets.isEmpty ? tr("Each opens when the one before is won.", "Chacune s'ouvre quand la précédente est gagnée.")
                                                       : tr("Each opens when the one before is won. From 20, two pieces a win.", "Chacune s'ouvre quand la précédente est gagnée. Dès 20, deux pièces par victoire.")) { n in
            let standing: ModeStageTile.Standing = n <= best ? .won : n == best + 1 ? (held ? .held : .next) : .ahead
            ModeStageTile(number: n, state: standing, prize: n == 20 && !dungeon.sets.isEmpty ? "plus.square.on.square" : nil)
                .help(tr("Stage \(n): foes level \(Foes.standing(dungeon.tier(n)).level), \(dungeon.energy(n)) energy", "Étape \(n)\u{00A0}: ennemis niveau \(Foes.standing(dungeon.tier(n)).level), \(dungeon.energy(n)) points d'énergie"))
        }
    }

    // MARK: What it drops

    private var drops: some View {
        let fragments = ModeCell(label: tr("fragments", "fragments"), tip: Item.fragment(dungeon.boss).name.text, width: dungeon.sets.isEmpty ? 58 : 66,
                                 tint: Roster.byID[dungeon.boss].map { Kit.rarity($0.rarity) }) { Face(kind: dungeon.boss, size: 36) }
        let trailing: String? = dungeon.sets.isEmpty ? (dungeon.keep != nil ? tr("potions by stage", "potions par étape") : tr("scrolls by stage", "parchemins par étape")) : nil
        return ModeDrops(title: tr("Drops", "Butin"), trailing: trailing, topic: dungeon.sets.isEmpty ? (dungeon.keep != nil ? .ascension : .masteries) : .sets) {
            if !dungeon.sets.isEmpty {
                // Set names are long: five to a row, the boss's fragments under them.
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top, spacing: 6) {
                        ForEach(dungeon.sets, id: \.self) { set in
                            ModeCell(label: set.name.text, tip: "\(set.name.text): \(set.effect.text) " + tr("(\(set.pieces) pieces)", "(\(set.pieces) pièces)"), width: 66) {
                                Image(systemName: DungeonText.symbol(set)).font(.system(size: 17, weight: .semibold)).foregroundStyle(.secondary)
                            }
                        }
                    }
                    fragments
                }
            } else if let keep = dungeon.keep {
                ForEach(1...3, id: \.self) { size in
                    ModeCell(label: ["1-8", "9-17", "18-25"][size - 1], tip: Item.potion(keep, size: size).name.text) {
                        ItemIcon(item: .potion(keep, size: size), size: 14 + CGFloat(size) * 4)
                    }
                }
                fragments
            } else {
                ForEach(Array([Mastery.Scroll.plain, .advanced, .divine].enumerated()), id: \.offset) { k, scroll in
                    ModeCell(label: ["1-9", "10-19", "20-25"][k], tip: Item.scroll(scroll).name.text) {
                        ItemIcon(item: .scroll(scroll), size: 22)
                    }
                }
                fragments
            }
        }
    }

    // MARK: Its boss

    private var boss: some View {
        let big = dungeon.waves(next).last?.first
        return VStack(alignment: .leading, spacing: 10) {
            KitSection(text: tr("Its boss", "Son boss"), trailing: big.map { tr("\($0.affinity.name.en) affinity", "affinité \($0.affinity.name.fr)") })
            ForEach(big?.skills ?? [], id: \.id) { skill in
                KitRow(title: skill.name.text, detail: DungeonText.ways(skill)) {
                    KitIcon(symbol: skill.kind == .passive ? "shield.lefthalf.filled" : skill.cooldown > 0 ? "flame.fill" : "hand.raised.fill", color: Kit.worse, size: 30)
                } trail: { EmptyView() }
            }
        }
        .kitCard()
    }
}

/// A boss's skill, said in a few words; a set, by what it gives.
enum DungeonText {
    /// Each set its own symbol, from what it gives.
    static func symbol(_ set: GearSet) -> String {
        switch set {
        case .vigor: "heart.fill"
        case .assault: "flame.fill"
        case .bulwark: "shield.fill"
        case .haste: "hare.fill"
        case .precision: "scope"
        case .tenacity: "lock.shield.fill"
        case .keenness: "eye.fill"
        case .ruin: "burst.fill"
        case .leech: "drop.fill"
        case .shatter: "hammer.fill"
        case .momentum: "arrow.clockwise"
        case .reprisal: "arrow.uturn.backward"
        case .frost: "snowflake"
        case .venom: "allergens"
        case .daze: "tornado"
        case .everlasting: "infinity"
        case .aegis: "shield.lefthalf.filled"
        case .fury: "bolt.fill"
        }
    }

    @MainActor
    static func ways(_ skill: SkillData) -> String {
        var parts: [String] = []
        let all = skill.aim == .enemies
        for action in skill.actions {
            switch action {
            case .hit(_, let scaling, _, let hits):
                let on = scaling == .defense ? tr(" from its defense", " avec sa défense") : ""
                parts.append(all ? tr("strikes the whole team\(on)", "frappe toute l'équipe\(on)") : hits > 1 ? tr("strikes \(hits) times\(on)", "frappe \(hits) fois\(on)") : tr("strikes one hero hard\(on)", "frappe fort un héros\(on)"))
            case .apply(let kind, let reach, _, let turns, let chance):
                let odds = chance < 1 ? tr(" (\(Numbers.percent(chance * 100)) chance)", " (\(Numbers.percent(chance * 100)) de chances)") : ""
                let span = turns >= 99 ? tr(" for the whole battle", " tout le combat") : turns == 1 ? tr(" for 1 turn", " pendant 1 tour") : tr(" for \(turns) turns", " pendant \(turns) tours")
                parts.append(reach == .me ? tr("\(kind.name.en) on itself\(span)", "\(kind.name.fr) sur lui\u{2011}même\(span)") : tr("\(kind.name.en) on its targets\(odds)", "\(kind.name.fr) sur ses cibles\(odds)"))
            case .meter(_, let delta, let chance):
                parts.append(delta < 0 ? tr("pushes turn meters back (\(Numbers.percent(chance * 100)) chance)", "fait reculer les jauges de tour (\(Numbers.percent(chance * 100)) de chances)") : tr("speeds itself", "s'accélère"))
            case .heal: parts.append(tr("heals", "se soigne"))
            default: break
            }
        }
        var line = parts.joined(separator: ", ")
        if skill.kind == .passive {
            let when: String = switch skill.trigger {
            case .struck: tr("When struck", "Quand on le frappe")
            case .battleStart: tr("From the start", "Dès le début")
            default: tr("Now and then", "Parfois")
            }
            let odds = skill.odds < 1 ? tr(" (\(Numbers.percent(skill.odds * 100)) chance)", " (\(Numbers.percent(skill.odds * 100)) de chances)") : ""
            line = when + odds + ", " + line
        } else if skill.cooldown > 0 {
            line = line.prefix(1).uppercased() + String(line.dropFirst()) + tr("; back after \(skill.cooldown) turns", "\u{00A0}; revient après \(skill.cooldown) tours")
        } else {
            line = line.prefix(1).uppercased() + String(line.dropFirst())
        }
        return line + "."
    }
}
