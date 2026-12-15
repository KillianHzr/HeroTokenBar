import Foundation
import HeroRules
import Observation

/// The player's account as the screens see it: read from disk, changed only through `Play`, written back soon after.
@MainActor @Observable
final class AccountStore {
    private(set) var save = Save()
    var account: Account { save.account }
    var isFounded: Bool { !save.account.heroes.isEmpty }

    /// The last battles fought, to watch again; the latest is last.
    private(set) var battles: [Play.Fought] = []
    /// Battles fought since the app started: the stage knows which are new.
    private(set) var foughtCount = 0
    /// Heroes summoned and not greeted yet: the ceremony shows them one by one.
    private(set) var arrivals: [Hero] = []
    /// The save could not be read: it was set aside and a new account can be founded.
    private(set) var loadFailed = false
    /// When tokens last became energy: the stage plays while they come.
    @ObservationIgnored private(set) var lastBurn: Date?

    @ObservationIgnored var onNotices: (([Entry]) -> Void)?
    @ObservationIgnored private let file: SaveFile?
    @ObservationIgnored private let clock: () -> Date
    @ObservationIgnored private var writing: Task<Void, Never>?
    /// What the tools reported last, for an account founded later.
    @ObservationIgnored private var observed: [String: [String: Int]] = [:]
    @ObservationIgnored var calendar = Foundation.Calendar.current

    var now: Date { clock() }

    /// `file` nil keeps everything in memory.
    init(file: SaveFile?, clock: @escaping () -> Date = Date.init) {
        self.file = file
        self.clock = clock
        guard let file else { return }
        do {
            if let loaded = try file.load() {
                save = loaded
                file.backUp(day: Moment.of(clock()).day)
            }
        } catch {
            AppLog.write("save set aside: \(error)")
            file.setAside()
            loadFailed = true
        }
    }

    // MARK: Founding

    func found(name: String, starter: String) {
        let today = LocalUsageReader.todayKey()
        var ledger = TokenLedger()
        ledger.open(observed, today: today)
        save.ledger = ledger
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        // A new game from nothing: the 2.x guild stays in its own file, untouched.
        let account = Play.found(name: trimmed.isEmpty ? tr("Lanternhold", "Fort-Lanterne") : String(trimmed.prefix(28)), starter: starter,
                                 seed: UInt64.random(in: 1...UInt64.max), now: now)
        save.account = account
        save.seen = account.nextEntry - 1
        loadFailed = false
        write(soon: false)
        tend()
    }

    // MARK: Tokens

    /// The meter read the tools: what is new becomes energy, and the steward spends it. Returns the new tokens by tool.
    @discardableResult
    func take(_ observed: [String: [String: Int]]) -> [String: Int] {
        self.observed = observed
        guard isFounded else { return [:] }
        let known = save.ledger.tools
        let today = LocalUsageReader.todayKey()
        let fresh = save.ledger.credit(observed, today: today)
        if fresh > 0 {
            lastBurn = now
            act { $0.burn(tokens: Double(fresh), pace: self.pace) }
            tend()
        }
        return save.ledger.tools.compactMapValues { $0 }.reduce(into: [:]) { out, tool in if tool.value > known[tool.key] ?? 0 { out[tool.key] = tool.value - (known[tool.key] ?? 0) } }
    }

    /// The tokens a usual day burns: it sets what a unit of energy costs.
    var pace: Double { max(30e6, save.ledger.pace(today: LocalUsageReader.todayKey()) ?? 300e6) }
    var tokensPerEnergy: Double { Play.tokensPerEnergy(pace: pace) }
    /// Tokens still to burn before the next unit of energy.
    var tokensToNextEnergy: Double { (1 - save.account.spare) * tokensPerEnergy }
    /// Tokens until the campaign's next battle can be paid: the game fights it by itself then.
    var tokensToNextBattle: Double {
        let account = save.account, cost = Double(Campaign.energy(account.frontier))
        return max(0, cost - account.energy - account.spare) * tokensPerEnergy
    }

    // MARK: Time

    /// What time and the steward do: keys come back, quests renew, energy is spent.
    func tend() {
        guard isFounded else { return }
        let moment = Moment.of(now, calendar: calendar)
        act(recording: true) { $0.tend(moment, recording: true, budget: 60) }
    }

    // MARK: The player's own deeds

    @discardableResult
    func summon(_ kind: ShardKind, times: Int = 1) -> [Hero] {
        var out: [Hero] = []
        act { out = $0.summon(kind, times: times) }
        arrivals += out
        return out
    }

    /// The ceremony is done with the first in line.
    func greet() { if !arrivals.isEmpty { arrivals.removeFirst() } }
    func greetAll() { arrivals = [] }

    @discardableResult func rankUp(_ id: String, fodder: [String], spirits: Int = 0) -> Bool { var ok = false; act { ok = $0.rankUp(id, fodder: fodder, spirits: spirits) }; return ok }
    @discardableResult func ascend(_ id: String) -> Bool { var ok = false; act { ok = $0.ascend(id) }; return ok }
    @discardableResult func read(_ id: String, skill: Int) -> Bool { var ok = false; act { ok = $0.read(id, skill: skill) }; return ok }
    @discardableResult func learn(_ id: String, mastery: String) -> Bool { var ok = false; act { ok = $0.learn(id, mastery: mastery) }; return ok }
    func equip(_ piece: String, on hero: String) { act { $0.equip(piece, on: hero) } }
    func unequip(_ piece: String) { act { $0.unequip(piece) } }
    func outfit(_ hero: String) { act { $0.outfit(hero) } }
    /// Nil when it could not be tried, false when it failed.
    @discardableResult func upgrade(_ piece: String) -> Bool? { var out: Bool?; act { out = $0.upgrade(piece) }; return out }
    func sell(_ piece: String) { act { $0.sell(piece) } }
    @discardableResult func buy(_ offer: String) -> Bool { var ok = false; act { ok = $0.buy(offer) }; return ok }
    @discardableResult func build(_ affinity: Affinity, _ stat: Stat) -> Bool { var ok = false; act { ok = $0.build(affinity, stat) }; return ok }
    @discardableResult func fuse() -> Hero? { var out: Hero?; act { out = $0.fuse() }; if let out { arrivals.append(out) }; return out }
    func claim() { act { $0.claimAll() } }
    /// A boss joins, paid in its fragments.
    @discardableResult func assemble(_ kind: String) -> Hero? { var out: Hero?; act { out = $0.assemble(kind) }; if let out { arrivals.append(out) }; return out }

    func lock(_ hero: String, _ locked: Bool) { change { a in if let k = a.heroes.firstIndex(where: { $0.id == hero }) { a.heroes[k].isLocked = locked } } }
    func lockPiece(_ piece: String, _ locked: Bool) { change { a in if let k = a.pieces.firstIndex(where: { $0.id == piece }) { a.pieces[k].isLocked = locked } } }
    func setTeam(_ key: String, _ ids: [String]) { change { $0.teams[key] = ids } }
    func setProgramme(_ programme: Programme) { change { $0.programme = programme } }

    /// A battle the player asks for at once: the arena's rival of their choice, a stage to try again.
    @discardableResult
    func fight(_ venue: Venue) -> Result<Play.Fought, Play.Refusal> {
        var out: Result<Play.Fought, Play.Refusal> = .failure(.locked)
        act(recording: true) { out = $0.fight(venue) }
        return out
    }

    func refreshRivals() {
        act { play in play.account.arena.rivals = Arena.rivals(rating: play.account.arena.rating, strength: 1, seed: UInt64(play.account.nextEntry) &+ UInt64(play.now.timeIntervalSince1970)) }
    }

    func rename(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        change { $0.name = String(trimmed.prefix(28)) }
    }

    func exportData() throws -> Data { try SaveFile.encode(save) }

    /// Another save in place of this one, which is copied first.
    func restore(_ data: Data) throws {
        let restored = try SaveFile.decode(data)
        if let file { try? file.write(save); file.backUp(day: "before-restore-\(Int(now.timeIntervalSince1970))") }
        save = restored
        battles = []
        write(soon: false)
    }

    // MARK: Pictures and tests

    /// Puts a whole save in place, as if read from disk.
    func load(_ save: Save, battles: [Play.Fought] = []) {
        self.save = save
        self.battles = battles
        foughtCount += battles.count
    }

    /// Heroes to greet, for pictures.
    func debugArrivals(_ heroes: [Hero]) { arrivals = heroes }

    // MARK: Reading

    func play() -> Play { Play(save.account, now: now) }
    func sheet(_ hero: Hero, venue: Venue = .campaign(.first)) -> Sheet { play().sheet(hero, venue: venue) }
    func hero(_ id: String) -> Hero? { save.account.hero(id) }
    func piece(_ id: String) -> Piece? { save.account.piece(id) }
    func team(_ venue: Venue) -> [Hero] { save.account.team(venue) }

    /// The journal lines the player has not seen yet.
    var unseen: [Entry] { save.account.journal.filter { $0.id > save.seen } }
    func markSeen() {
        save.seen = save.account.nextEntry - 1
        save.look = Look(save.account, at: now)
    }

    // MARK: The idle game: what happened, what holds, the player's few decisions

    /// What happened since the panel was last closed, already applied.
    var report: Report { Report(since: save.look ?? Look(save.account, at: save.account.founded), account: save.account) }
    /// The walls that hold, the campaign's first, then the spire's, the dungeons', the trials'; the oldest first within each.
    var held: [Wall] {
        func rank(_ key: String) -> Int { key == "campaign" ? 0 : key == "tower" ? 1 : key.hasPrefix("dungeon.") ? 2 : 3 }
        return save.account.walls.values.filter(\.isHeld).sorted { (rank($0.key), $0.since, $0.key) < (rank($1.key), $1.since, $1.key) }
    }
    func state(_ key: String, venue: Venue) -> VenueState { play().state(key, venue: venue) }

    /// The player takes the team proposed in front of a wall.
    func adopt(_ key: String) { act { $0.adopt(key) } }
    /// Whom the steward builds first: up to three heroes.
    func setFocus(_ ids: [String]) { change { $0.focus = Array(ids.prefix(3)) } }
    /// Heroes kept in a team whatever their power.
    func pin(_ key: String, _ ids: [String]) { change { $0.pins[key] = ids.isEmpty ? nil : ids; $0.pinnedFor[key] = nil } }

    // MARK: Changing

    /// Every change goes through a `Play`: it counts, logs and stays deterministic.
    private func act(recording: Bool = false, _ body: (inout Play) -> Void) {
        var play = Play(save.account, now: now)
        body(&play)
        commit(play)
    }

    private func change(_ body: (inout Account) -> Void) {
        var account = save.account
        body(&account)
        guard account != save.account else { return }
        save.account = account
        write(soon: true)
    }

    private func commit(_ play: Play) {
        guard play.account != save.account || !play.battles.isEmpty else { return }
        let done = Deeds(from: save.account.tally, to: play.account.tally)
        if !done.isNothing {
            let day = Moment.of(now, calendar: calendar).day
            save.deeds[day] = (save.deeds[day] ?? Deeds()) + done
            if save.deeds.count > TokenBook.history { for day in save.deeds.keys.sorted().dropLast(TokenBook.history) { save.deeds[day] = nil } }
        }
        save.account = play.account
        if !play.battles.isEmpty {
            battles = Array((battles + play.battles).suffix(12))
            foughtCount += play.battles.count
        }
        if !play.notices.isEmpty { onNotices?(play.notices) }
        write(soon: true)
    }

    // MARK: Saving

    private func write(soon: Bool) {
        guard let file else { return }
        writing?.cancel()
        let save = { [weak self] in
            guard let self else { return }
            self.save.savedAt = self.now
            do { try file.write(self.save) } catch { AppLog.write("save failed: \(error)") }
        }
        guard soon else { return save() }
        writing = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            save()
        }
    }

    /// Written at once: the app is leaving.
    func flush() {
        writing?.cancel()
        guard let file else { return }
        save.savedAt = now
        try? file.write(save)
    }
}
