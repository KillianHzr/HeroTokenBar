import AppKit
import UserNotifications

/// Tells the player what is worth an interruption, and nothing else: news of one kind at most once in a while, and a
/// click leads where it matters.
@MainActor
final class Messenger: NSObject, UNUserNotificationCenterDelegate {
    enum Destination { case tab(Tab, Page?) }

    private let settings: AppSettings
    private let store: GameStore
    private let onOpen: (Destination) -> Void
    private var last: [String: Date] = [:]
    private var destinations: [String: Destination] = [:]
    private var count = 0

    init(settings: AppSettings, store: GameStore, onOpen: @escaping (Destination) -> Void) {
        self.settings = settings
        self.store = store
        self.onOpen = onOpen
    }

    func start() {
        guard AppEnv.isBundledApp else { return }
        UNUserNotificationCenter.current().delegate = self
    }

    struct News: Equatable {
        let kind: String
        let title: String
        let body: String
        let group: Group
        /// The least time between two of its kind.
        var gap: TimeInterval = 0
        enum Group { case choice, find, fight }
    }

    static func news(_ notice: Notice, guild: GuildState) -> News? {
        switch notice {
        case .boss(let id):
            guard let boss = Monster.byID[id]?.name else { return nil }
            return News(kind: "boss", title: tr("\(boss.en) is ahead", "\(boss.fr) est en vue"), body: tr("The team meets it at the end of this step.", "L'équipe l'affronte à la fin de cette étape."), group: .fight, gap: 1800)
        case .bossBeaten(let id):
            guard let boss = Monster.byID[id]?.name else { return nil }
            return News(kind: "beaten", title: tr("\(boss.en) has fallen", "\(boss.fr) est tombé"), body: tr("A region conquered, and the next one opens.", "Une région conquise, et la suivante s'ouvre."), group: .fight, gap: 1800)
        case .defeat(let floor, let camp):
            return News(kind: "defeat", title: tr("Beaten in \(Waypoint(floor: floor).text)", "Équipe battue en \(Waypoint(floor: floor).text)"), body: tr("It starts again from the camp in \(Waypoint(floor: camp).text), and wants its revenge: +\(Int(Campaign.revengeDamage))% damage.", "Elle repart du camp en \(Waypoint(floor: camp).text) et veut sa revanche : +\(Int(Campaign.revengeDamage)) % de dégâts."), group: .fight, gap: 3600)
        case .trained(let id):
            guard let hero = Cast.byID[id]?.name else { return nil }
            return News(kind: "trained", title: tr("\(hero.en) has finished training", "\(hero.fr) a fini son entraînement"), body: tr("Level with the team: is there a place for them?", "Au niveau de l'équipe : une place pour ce héros ?"), group: .choice)
        case .find(let item): return News(kind: "find", title: item.name, body: tr("\(item.rarity.name.en) find in \(guild.biome.name.en).", "Trouvaille de rareté \(item.rarity.name.fr.lowercased()), \(guild.biome.name.fr)."), group: .find)
        case .rareMonster(let id):
            guard let monster = Monster.byID[id] else { return nil }
            return News(kind: "rare", title: monster.name.text, body: tr("A creature few have met. It is in the bestiary.", "Une créature que peu ont croisée. Elle est dans le bestiaire."), group: .find)
        case .variant(let id, let variant):
            guard let monster = Monster.byID[id] else { return nil }
            return News(kind: "variant", title: "\(monster.name.text) (\(variant.name.text.localizedLowercase))", body: variant.line.text + tr(" One in \(Numbers.full(Int(variant.oneIn))).", " Un sur \(Numbers.full(Int(variant.oneIn)))."), group: .find)
        case .page(let biome, let goal): return News(kind: "page", title: tr("Bestiary: \(goal.name.en.lowercased())", "Bestiaire : \(goal.name.fr.lowercased())"), body: biome.name.text, group: .find)
        case .relicOffer: return News(kind: "relic", title: tr("Three relics, one to keep", "Trois reliques, une à garder"), body: tr("A bonus for the whole team: choose one.", "Un bonus pour toute l'équipe : choisis-en une."), group: .choice, gap: 1800)
        case .flame(let grade):
            guard grade != .plain else { return nil }
            return News(kind: "flame", title: grade.name.text, body: tr("A hero to summon, rarer than usual.", "Un héros à invoquer, plus rare que d'habitude."), group: .choice, gap: 1800)
        case .talent(let name): return News(kind: "talent", title: tr("\(name) has a talent to choose", "\(name) a un talent à choisir"), body: tr("One of three, changed whenever you like.", "Un parmi trois, modifiable quand tu veux."), group: .choice, gap: 3600)
        case .riftEnd(let step, let isBest): return News(kind: "rift", title: tr("The Rift closes at step \(step)", "La Faille se referme au palier \(step)"), body: isBest ? tr("The week's best.", "Le meilleur de la semaine.") : tr("The adventure goes on.", "L'aventure reprend."), group: .fight)
        case .huntEnd(let biome, let finished): return News(kind: "hunt", title: tr("Back from the hunt", "Retour de chasse"), body: biome.name.text + (finished ? "" : tr(", sooner than planned", ", plus tôt que prévu")), group: .fight)
        case .fork, .feat, .bounties: return nil
        }
    }

    private func destination(_ notice: Notice) -> Destination {
        switch notice {
        case .find(let item): .tab(.team, .item(item.id))
        case .rareMonster(let id), .variant(let id, _): .tab(.collection, .creature(id))
        case .page(let biome, _): .tab(.collection, .bestiary(biome))
        case .relicOffer: .tab(.team, .relics)
        case .flame: .tab(.call, nil)
        case .trained(let id): .tab(.team, .hero(id))
        case .talent(let name): .tab(.team, store.guild.heroes.first { $0.name == name }.map { .hero($0.cast) })
        default: .tab(.descent, nil)
        }
    }

    static func news(_ alert: LimitAlarm.Alert, tool: String, now: Date) -> News {
        let who = [tool, alert.group.account].compactMap { $0 }.joined(separator: ", "), used = Numbers.percent(alert.window.used), left = alert.window.reset.map { Numbers.duration($0.timeIntervalSince(now)) }
        return News(kind: "limit", title: alert.isLast ? tr("\(who): almost nothing left", "\(who) : presque plus rien") : tr("\(who): \(used) used", "\(who) : \(used) utilisés"),
                    body: tr("\(alert.window.name) at \(used)", "\(alert.window.name) à \(used)") + (left.map { tr(". It starts again in \($0).", ". Ça repart dans \($0).") } ?? "."), group: .choice)
    }

    /// The limits, once for each step. Several at once: the fullest speaks for them.
    func tell(_ limits: [LimitGroup], names: [String: String]) {
        var alarm = settings.limitAlarm
        let alerts = alarm.look(at: limits)
        settings.limitAlarm = alarm
        guard settings.tellsLimits, let worst = alerts.first else { return }
        send(Messenger.news(worst, tool: names[worst.group.tool] ?? worst.group.tool, now: Date()), .tab(.descent, .tokens))
    }

    func tell(_ notices: [Notice]) {
        for notice in notices {
            guard let news = Messenger.news(notice, guild: store.guild) else { continue }
            let wanted = switch news.group {
            case .choice: settings.tellsChoices
            case .find: settings.tellsFinds
            case .fight: settings.tellsFights
            }
            let now = Date()
            guard wanted, news.gap == 0 || now.timeIntervalSince(last[news.kind] ?? .distantPast) > news.gap else { continue }
            last[news.kind] = now
            send(news, destination(notice))
        }
    }

    private func send(_ news: News, _ destination: Destination) {
        guard AppEnv.isBundledApp else { return }
        count += 1
        let id = "\(news.kind)-\(count)"
        destinations[id] = destination
        Task {
            let center = UNUserNotificationCenter.current()
            // Asked the first time there is something to say, not at the first launch.
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            let content = UNMutableNotificationContent()
            content.title = news.title
            content.body = news.body
            content.threadIdentifier = news.kind
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let id = response.notification.request.identifier
        await MainActor.run { if let destination = destinations[id] { onOpen(destination) } else { onOpen(.tab(.descent, nil)) } }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [.banner] }
}
