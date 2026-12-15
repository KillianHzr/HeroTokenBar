import AppKit
import HeroRules
import UserNotifications

/// Tells the player what is worth an interruption, and nothing else: news of one kind at most once in a while, and a
/// click leads where it matters.
@MainActor
final class Messenger: NSObject, UNUserNotificationCenterDelegate {
    enum Destination { case tab(Tab, Page?) }

    private let settings: AppSettings
    private let store: AccountStore
    private let onOpen: (Destination) -> Void
    private var last: [String: Date] = [:]
    private var destinations: [String: Destination] = [:]
    private var count = 0

    init(settings: AppSettings, store: AccountStore, onOpen: @escaping (Destination) -> Void) {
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

    static func news(_ entry: Entry) -> News? {
        func name(_ kind: String) -> String { Roster.byID[kind]?.shortName ?? kind }
        switch entry.kind {
        case .summoned(let kind, _):
            guard let data = Roster.byID[kind] else { return nil }
            return News(kind: "summon", title: tr("\(data.rarity.name.en) hero: \(data.name.en)", "Héros \(data.rarity.name.fr.lowercased()) : \(data.name.fr)"), body: data.title.text, group: .find)
        case .ranked(let kind, let stars): return News(kind: "rank", title: tr("\(name(kind)) reaches \(stars) stars", "\(name(kind)) passe à \(stars) étoiles"), body: tr("A new level cap, and much higher stats.", "Un nouveau niveau maximum, et des stats bien plus hautes."), group: .find)
        case .ascended(let kind, let step): return News(kind: "ascend", title: tr("\(name(kind)) ascends", "\(name(kind)) fait une ascension"), body: tr("Step \(step) of 6.", "Palier \(step) sur 6."), group: .find)
        case .gear(let rarity, let stars): return News(kind: "gear", title: tr("\(rarity.name.en) gear, \(stars) stars", "Équipement \(rarity.name.fr.lowercased()), \(stars) étoiles"), body: tr("It is in the vault.", "Il est dans le coffre."), group: .find, gap: 1800)
        case .stage(let label): return News(kind: "stage", title: tr("Chapter cleared: \(label)", "Chapitre terminé : \(label)"), body: tr("The next one opens.", "Le suivant s'ouvre."), group: .fight, gap: 1800)
        case .league(let league):
            guard let l = Arena.League(rawValue: league) else { return nil }
            return News(kind: "league", title: tr("Arena: \(l.name.en) league", "Arène : ligue \(l.name.fr)"), body: tr("Better prizes at the end of the week.", "De meilleurs prix en fin de semaine."), group: .fight)
        case .mission(let id):
            guard let mission = Missions.all.first(where: { $0.id == id }) else { return nil }
            return News(kind: "mission", title: tr("Mission done", "Mission accomplie"), body: mission.text.text, group: .find, gap: 900)
        case .fused(let kind): return News(kind: "fusion", title: tr("Fusion: \(name(kind))", "Fusion : \(name(kind))"), body: tr("A legendary hero joins you.", "Un héros légendaire te rejoint."), group: .find)
        case .battle, .leveled, .chest, .quest, .adopted: return nil
        }
    }

    private func destination(_ entry: Entry) -> Destination {
        switch entry.kind {
        case .summoned, .ranked, .ascended, .fused: .tab(.heroes, nil)
        case .gear: .tab(.citadel, .gear)
        case .league: .tab(.places, .arena)
        case .mission: .tab(.home, .missions)
        default: .tab(.home, nil)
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
        send(Messenger.news(worst, tool: names[worst.group.tool] ?? worst.group.tool, now: Date()), .tab(.home, .tokens))
    }

    func tell(_ notices: [Entry]) {
        for notice in notices {
            guard let news = Messenger.news(notice) else { continue }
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
        await MainActor.run { if let destination = destinations[id] { onOpen(destination) } else { onOpen(.tab(.home, nil)) } }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [.banner] }
}
