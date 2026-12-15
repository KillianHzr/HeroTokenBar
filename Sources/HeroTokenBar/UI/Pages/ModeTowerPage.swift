import HeroRules
import SwiftUI

/// The spire: the floor it is at with the boss of this ten in the painting, its wall if it holds, the team, the twenty
/// floors around, what the next boss floor gives for sure, the last climbs.
struct TowerPage: View {
    let store: AccountStore

    private var account: Account { store.account }
    private var next: Int { min(Tower.floors, account.tower + 1) }
    /// The boss floor of the ten being climbed.
    private var bossFloor: Int { min(Tower.floors, (next + 9) / 10 * 10) }
    private var isOpen: Bool { account.campaign.count >= ModeGate.tower }

    var body: some View {
        PageFrame(title: PlaceWords.spire,
                  purpose: tr("A hundred and twenty floors, one per key. A floor lost keeps its key. A boss every ten floors; they change every month. Keys come back \(ModeKeys.pace(.tower)), up to \(KeyKind.tower.cap).",
                              "Cent vingt étages, un par clé. Un étage perdu garde sa clé. Un boss tous les dix étages\u{00A0}; ils changent chaque mois. Les clés reviennent \(ModeKeys.pace(.tower)), jusqu'à \(KeyKind.tower.cap)."),
                  topic: .tower, trailing: AnyView(KeyCount(store: store, kind: .tower))) {
            head
            if isOpen {
                ModeWall(store: store, key: "tower")
                ModeTeam(store: store, venue: .tower(next))
                floors
                prize
                ModeBattles(store: store, keys: ["tower"])
            } else {
                ModeLocked(store: store, needed: ModeGate.tower)
            }
        }
    }

    private var head: some View {
        let boss = Tower.boss(floor: bossFloor, month: account.towerMonth), line = PlaceLine.tower(store, store.play())
        return VenueHead(place: VenuePlace.tower, boss: boss.id, state: line.state, line: line.headLine, value: "\(next)", unit: tr("floor", "étage"),
                         progress: (Double(account.tower) / Double(Tower.floors), tr("\(account.tower) of \(Tower.floors) floors won · \(boss.name.en) waits on floor \(bossFloor)", "\(account.tower) étages gagnés sur \(Tower.floors) · \(boss.name.fr) attend à l'étage \(bossFloor)"))) {
            if isOpen { ModeSteward(store: store, venue: .tower(next)) }
        }
    }

    /// The twenty floors around: won, next, shut; a crown on the bosses, a crystal every fifth.
    private var floors: some View {
        let start = max(1, min(Tower.floors - 19, (next - 1) / 10 * 10 + 1)), shown = Array(start...min(Tower.floors, start + 19))
        let held = account.walls["tower"]?.isHeld == true
        return ModeStages(title: tr("Floors \(start) to \(shown.last ?? start)", "Étages \(start) à \(shown.last ?? start)"), count: tr("\(account.tower) won", "\(account.tower) gagnés"),
                          columns: 5, numbers: shown,
                          legend: tr("Each opens when the one below is won. A crown: a boss; a diamond: 30 crystals.", "Chacun s'ouvre quand celui du dessous est gagné. Une couronne\u{00A0}: un boss\u{00A0}; un losange\u{00A0}: 30 cristaux.")) { floor in
            ModeStageTile(number: floor, state: floor <= account.tower ? .won : floor == account.tower + 1 ? (held ? .held : .next) : .ahead,
                          prize: floor % 10 == 0 ? "crown.fill" : floor % 5 == 0 ? "suit.diamond.fill" : nil)
                .help(floor % 10 == 0 ? tr("Boss floor", "Étage du boss") : floor % 5 == 0 ? tr("30 crystals", "30 cristaux") : tr("Gold, maybe gear", "De l'or, peut-être de l'équipement"))
        }
    }

    /// What the next boss floor gives for sure.
    private var prize: some View {
        VStack(alignment: .leading, spacing: 9) {
            KitSection(text: tr("Floor \(bossFloor) gives", "L'étage \(bossFloor) donne"), trailing: tr("besides gold", "en plus de l'or"))
            ModeRewards(loot: sure(bossFloor), names: true)
        }
        .kitCard()
    }
}

extension TowerPage {
    /// Boss floors and every fifth give no dice-drawn part: their prize is known in advance.
    fileprivate func sure(_ floor: Int) -> Loot {
        var dice = Dice(UInt64(floor))
        var loot = Tower.reward(floor, dice: &dice, nextID: { "" })
        loot.items[Item.gold.id] = nil
        loot.pieces = []
        if floor % 10 == 0 { loot.add(.fragment(Tower.boss(floor: floor, month: account.towerMonth).id), floor > account.tower ? 20 : 5) }
        return loot
    }
}
