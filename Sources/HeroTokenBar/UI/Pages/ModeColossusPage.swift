import HeroRules
import SwiftUI

/// The colossus: the chest won at the level the steward strikes, how far the next one is, the six levels, the team, what
/// chests hold, the last strikes.
struct ColossusPage: View {
    let store: AccountStore
    @State private var picked: Colossus.Level?

    private var account: Account { store.account }
    private var highest: Colossus.Level { Colossus.Level.allCases.last { store.play().isOpen(.colossus($0)) } ?? .easy }
    private var level: Colossus.Level { picked ?? highest }

    var body: some View {
        PageFrame(title: PlaceWords.colossus,
                  purpose: tr("It never falls: what counts is the damage of fifty of its turns. More damage, a better chest. Keys come back \(ModeKeys.pace(.colossus)), up to \(KeyKind.colossus.cap); the steward strikes with every one, at the hardest level open.",
                              "Il ne tombe jamais\u{00A0}: ce qui compte, ce sont les dégâts sur cinquante de ses tours. Plus de dégâts, meilleur coffre. Les clés reviennent \(ModeKeys.pace(.colossus)), jusqu'à \(KeyKind.colossus.cap)\u{00A0}; l'intendant frappe avec chacune, au niveau ouvert le plus dur."),
                  topic: .colossus, trailing: AnyView(KeyCount(store: store, kind: .colossus))) {
            head
            levels
            ModeTeam(store: store, venue: .colossus(level))
            chests
            ModeBattles(store: store, keys: ["colossus"])
        }
    }

    // MARK: The best strike

    private var head: some View {
        let best = account.colossus[level.rawValue] ?? 0, chest = Colossus.chest(best, level: level)
        let play = store.play(), line = PlaceLine.colossus(store, play)
        let isStruck = level == highest
        let caption: String = {
            guard chest < 6 else { return tr("Every chest on \(PlaceWords.lower(level)) is won", "Tous les coffres en \(PlaceWords.lower(level)) sont gagnés") }
            let goal = level.chests[chest]
            return tr("Best \(Numbers.short(best)) · chest \(chest + 1) at \(Numbers.short(goal)) damage", "Record \(Numbers.short(best)) · coffre \(chest + 1) à \(Numbers.short(goal)) de dégâts")
        }()
        let share: Double = {
            guard chest < 6 else { return 1 }
            let goal = level.chests[chest], from = chest > 0 ? level.chests[chest - 1] : 0
            return (best - from) / max(1, goal - from)
        }()
        return VenueHead(place: VenuePlace.colossus(account), boss: Colossus.unit, state: isStruck ? line.state : .replaying,
                         mark: isStruck ? nil : StateMark(symbol: "pause.circle.fill", word: tr("not struck", "pas frappé")),
                         line: isStruck ? line.line : tr("The steward strikes on \(PlaceWords.lower(highest))", "L'intendant frappe en \(PlaceWords.lower(highest))"),
                         value: "\(chest)/6", unit: tr("chest", "coffre"), progress: (share, caption)) {
            ModeSteward(store: store, venue: .colossus(highest))
        }
    }

    // MARK: Levels

    private var levels: some View {
        let shut = Colossus.Level.allCases.first { !store.play().isOpen(.colossus($0)) }
        return VStack(alignment: .leading, spacing: 9) {
            KitSection(text: tr("Levels", "Niveaux"), trailing: tr("foes level \(Foes.standing(level.tier).level)", "ennemis niveau \(Foes.standing(level.tier).level)"))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                ForEach(Colossus.Level.allCases, id: \.self) { l in
                    let isOpen = store.play().isOpen(.colossus(l))
                    Button { picked = l } label: { tile(l, isOpen: isOpen) }.buttonStyle(.plain).disabled(!isOpen)
                }
            }
            if let shut, let before = Colossus.Level(rawValue: shut.rawValue - 1) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Image(systemName: "lock.fill").font(.system(size: 8.5)).foregroundStyle(.tertiary)
                    Text(tr("\(shut.name.en) opens with chest 3 on \(PlaceWords.lower(before)) (\(Numbers.short(before.chests[2])) damage)", "\(shut.name.fr) s'ouvre avec le coffre 3 en \(PlaceWords.lower(before)) (\(Numbers.short(before.chests[2])) de dégâts)"))
                        .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .kitCard()
    }

    private func tile(_ l: Colossus.Level, isOpen: Bool) -> some View {
        let best = account.colossus[l.rawValue] ?? 0, chest = Colossus.chest(best, level: l), isOn = l == level
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return VStack(spacing: 3) {
            Text(l.name.text).font(.system(size: 12, weight: .semibold)).lineLimit(1).fixedSize()
            HStack(spacing: 3) {
                Image(systemName: isOpen ? "shippingbox.fill" : "lock.fill").font(.system(size: 9))
                Text(isOpen ? "\(chest)/6" : tr("closed", "fermé")).font(Kit.figure(11.5))
            }
            .foregroundStyle(isOn ? Color.white.opacity(0.85) : Color.secondary)
        }
        .foregroundStyle(isOn ? Color.white : isOpen ? Color.primary : Color.secondary)
        .frame(maxWidth: .infinity).frame(height: 44)
        .background(shape.fill(isOn ? Kit.action : Kit.card))
        .overlay(shape.strokeBorder(Kit.hairline))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: Chests

    private var chests: some View {
        ModeDrops(title: tr("In its chests", "Dans ses coffres")) {
            ModeCell(label: tr("gold", "or"), tip: tr("Gold, more for each chest and each level", "De l'or, plus à chaque coffre et chaque niveau")) { ItemIcon(item: .gold, size: 22) }
            ModeCell(label: tr("trinkets", "bijoux"), tip: tr("One to four trinkets bound to a faction: the only place they drop", "Un à quatre bijoux liés à une faction\u{00A0}: le seul endroit où ils tombent")) {
                Image(systemName: Slot.amulet.symbol).font(.system(size: 18, weight: .semibold)).foregroundStyle(Kit.rarity(.legendary))
            }
            ModeCell(label: tr("potions", "potions"), tip: tr("Ascension potions, as many as the chest's number", "Des potions d'ascension, autant que le numéro du coffre")) { ItemIcon(item: .potion(.tide, size: 1), size: 22) }
            ModeCell(label: tr("books", "grimoires"), tip: tr("Skill books, likelier in better chests", "Des grimoires, plus probables dans les meilleurs coffres")) { ItemIcon(item: .book(.epic), size: 22) }
            ModeCell(label: tr("shards", "éclats"), tip: tr("Ancient shards; void ones from hard, sacred ones from brutal", "Des éclats anciens\u{00A0}; du néant dès difficile, sacrés dès brutal")) { ItemIcon(item: .shard(.ancient), size: 22) }
            ModeCell(label: tr("fragments", "fragments"), tip: tr("From chest 4: fragments of the Colossus itself", "Dès le coffre 4\u{00A0}: des fragments du Colosse lui-même"), tint: Roster.byID[Colossus.unit].map { Kit.rarity($0.rarity) }) {
                Face(kind: Colossus.unit, size: 36)
            }
        }
    }
}
