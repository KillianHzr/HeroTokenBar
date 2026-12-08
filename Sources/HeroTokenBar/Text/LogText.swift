import Foundation

/// The journal's entries: what happened in two or three words, then the details. No riddle: the title alone must tell.
enum LogText {
    static func title(_ entry: LogEntry) -> String {
        switch entry.kind {
        case .room(let room): return title(room)
        case .camp: return tr("Camp reached", "Camp atteint")
        case .route: return tr("New path", "Nouveau chemin")
        case .boon: return tr("Blessing received", "Bénédiction reçue")
        case .defeat: return tr("Team beaten", "Équipe battue")
        case .riftEnd: return tr("End of the Rift", "Fin de la Faille")
        case .huntEnd(_, let finished): return finished ? tr("Hunt complete", "Chasse terminée") : tr("Hunt cut short", "Chasse interrompue")
        case .bounty: return tr("Mission complete", "Mission accomplie")
        case .feat: return tr("Deed accomplished", "Exploit accompli")
        case .recruit: return tr("Hero summoned", "Héros invoqué")
        case .trained: return tr("Training complete", "Entraînement terminé")
        case .page: return tr("Bestiary goal reached", "Objectif du bestiaire atteint")
        case .age: return tr("Rebirth", "Renaissance")
        case .founded: return tr("Citadel founded", "Citadelle fondée")
        }
    }

    static func detail(_ entry: LogEntry, guild: GuildState) -> String {
        switch entry.kind {
        case .room(let room): return detail(room)
        case .camp: return tr("Everyone is healed. The team comes back here if it loses.", "Tout le monde est soigné. L'équipe reviendra ici si elle perd.")
        case .route(let id): return Route.byID[id]?.name.text ?? ""
        case .boon(let id): return Boon.byID[id].map { "\($0.name.text) (\($0.perks.map { $0.text() }.joined(separator: ", ")))" } ?? ""
        case .defeat(let camp, let lost):
            let purse = lost > 0 ? tr(", \(Numbers.short(lost)) gold lost", ", \(Numbers.short(lost)) d'or perdu") : ""
            return tr("Back to the camp, step \(Waypoint(floor: camp).step)", "Retour au camp, étape \(Waypoint(floor: camp).step)") + purse
        case .riftEnd(let step, let isBest): return tr("Step \(step)", "Palier \(step)") + (isBest ? tr(", your best this week", ", ton record de la semaine") : "")
        case .huntEnd(let id, _): return Biome(rawValue: id)?.name.text ?? ""
        case .bounty(let id, let gold):
            let text = guild.board.bounties.first { $0.id == id }?.text
            return [text, tr("\(Numbers.short(gold)) gold earned", "\(Numbers.short(gold)) d'or gagné")].compactMap { $0 }.joined(separator: ", ")
        case .feat(let id, let step): return tr("\(Feat.byID[id]?.name.en ?? ""), step \(step)", "\(Feat.byID[id]?.name.fr ?? ""), palier \(step)")
        case .recruit(let who): return Cast.byID[who].map { "\($0.name.text), \(Perk.lowered($0.title.text))" } ?? ""
        case .trained(let who, let level): return tr("\(Cast.byID[who]?.name.en ?? "") has caught up with the team: level \(level)", "\(Cast.byID[who]?.name.fr ?? "") a rattrapé l'équipe : niveau \(level)")
        case .page(let biome, let goal): return tr("\(Biome(rawValue: biome)?.name.en ?? ""): \(Bestiary.Goal(rawValue: goal)?.name.en.lowercased() ?? "")", "\(Biome(rawValue: biome)?.name.fr ?? "") : \(Bestiary.Goal(rawValue: goal)?.name.fr.lowercased() ?? "")")
        case .age(_, let embers): return tr("\(embers) embers gained", "\(embers) braises gagnées")
        case .founded: return guild.name
        }
    }

    static func title(_ room: RoomReport) -> String {
        switch room.kind {
        case .fight: room.won ? tr("Fight won", "Combat gagné") : tr("Fight lost", "Combat perdu")
        case .elite: room.won ? tr("Elite beaten", "Élite vaincue") : tr("Beaten by an elite", "Battus par une élite")
        case .guardian: room.won ? tr("Guardian beaten", "Gardien vaincu") : tr("Beaten by a guardian", "Battus par un gardien")
        case .boss: room.won ? tr("Boss beaten", "Boss vaincu") : tr("Beaten by the boss", "Battus par le boss")
        case .rivals: room.won ? tr("Rival team beaten", "Équipe rivale vaincue") : tr("Beaten by a rival team", "Battus par une équipe rivale")
        case .treasure: tr("Treasure found", "Trésor trouvé")
        case .trap: tr("Trap", "Piège")
        case .spring: tr("Healing spring", "Source de soin")
        case .shrine: tr("Shrine", "Autel")
        case .encounter: tr("Encounter", "Rencontre")
        }
    }

    static func detail(_ room: RoomReport) -> String {
        let hero = room.hero ?? tr("Someone", "Quelqu'un")
        switch room.kind {
        case .treasure: return tr("\(hero) opens a chest", "\(hero) ouvre un coffre")
        case .trap: return tr("The whole team loses \(Numbers.percent(room.gains.hurt)) of its health", "Toute l'équipe perd \(Numbers.percent(room.gains.hurt)) de sa vie")
        case .spring: return tr("The whole team regains \(Numbers.percent(room.gains.heal)) of its health", "Toute l'équipe récupère \(Numbers.percent(room.gains.heal)) de sa vie")
        case .shrine: return room.gains.boon.flatMap { Boon.byID[$0] }.map { tr("Blessing: ", "Bénédiction : ") + "\($0.name.text) (\($0.perks.map { $0.text() }.joined(separator: ", ")))" } ?? ""
        case .encounter:
            guard let scene = room.encounter.flatMap({ Encounter.byID[$0] }) else { return "" }
            return scene.scene.text + " " + (room.wentWell ? scene.good : scene.bad).text.replacingOccurrences(of: "{hero}", with: hero)
        case .rivals: return RivalNames.guild(room.rivals ?? 0)
        case .boss, .guardian, .elite, .fight:
            let foes = Dictionary(grouping: room.foes) { $0 }.map { (Monster.byID[$0.key]?.name.text ?? $0.key, $0.value.count) }.sorted { ($1.1, $0.0) < ($0.1, $1.0) }
            let crowd = foes.map { $0.1 > 1 ? "\($0.0) ×\($0.1)" : $0.0 }.joined(separator: ", ")
            return crowd + (room.traits.isEmpty ? "" : " (\(room.traits.map(\.name.text).joined(separator: ", ")))")
        }
    }

    /// The hero an entry is about.
    static func who(_ entry: LogEntry) -> Figure? {
        switch entry.kind {
        case .recruit(let id), .trained(let id, _): Cast.byID[id]
        default: nil
        }
    }

    /// Nothing to be proud of.
    static func isBad(_ entry: LogEntry) -> Bool {
        switch entry.kind {
        case .defeat: true
        case .room(let room): !room.won || room.kind == .trap
        default: false
        }
    }

    static func icon(_ entry: LogEntry) -> String {
        switch entry.kind {
        case .room(let room):
            switch room.kind {
            case .treasure: return "room/chest"
            case .trap: return "trap/\(room.hazard?.rawValue ?? "physical")"
            case .spring: return "room/spring"
            case .shrine: return room.gains.boon.flatMap { Boon.byID[$0]?.icon } ?? "altar/light"
            case .encounter: return "encounter/\(room.encounter ?? "statue")"
            case .rivals: return "feat/rivals"
            default: return room.foes.first.map { "monster/\($0)" } ?? "icon/skull"
            }
        case .camp: return "room/camp"
        case .route(let id): return "route/\(id)"
        case .boon(let id): return Boon.byID[id]?.icon ?? "altar/light"
        case .defeat: return "icon/skull"
        case .riftEnd: return "icon/rift"
        case .huntEnd: return "icon/bestiary"
        case .bounty: return "feat/bounties"
        case .feat(let id, _): return "feat/\(id)"
        case .recruit(let id), .trained(let id, _): return Cast.byID[id]?.art ?? "icon/lantern"
        case .page: return "icon/bestiary"
        case .age, .founded: return "icon/lantern"
        }
    }
}
