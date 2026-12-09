import Foundation
import Observation

/// What happened since the player last looked.
struct Recap: Equatable {
    var rooms = 0
    var fights = 0
    var gold = 0.0
    var essence = 0.0
    var items: [Item] = []
    var levels: [String: Int] = [:]
    var bosses: [String] = []
    var defeats = 0
    var from = 0
    var to = 0
    var since: Date?

    var isWorthShowing: Bool { rooms >= 3 }

    init() {}

    init(_ entries: ArraySlice<LogEntry>, now floor: Int) {
        from = entries.first?.floor ?? floor
        to = floor
        since = entries.first?.date
        for entry in entries {
            switch entry.kind {
            case .room(let room):
                rooms += 1
                if room.kind.isBattle { fights += 1 }
                gold += room.gains.gold
                essence += room.gains.essence
                items += room.gains.items.filter { $0.rarity >= .rare }
                for (name, level) in room.levels { levels[name] = max(levels[name] ?? 0, level) }
                if room.kind == .boss, room.won, let boss = room.foes.first { bosses.append(boss) }
            case .defeat: defeats += 1
            default: break
            }
        }
        items.sort { ($0.rarity, $0.level) > ($1.rarity, $1.level) }
    }
}

/// The guild and everything the player can do with it. Views read it, the meter feeds it.
@MainActor @Observable
final class GameStore {
    private(set) var save = Save()
    /// No guild yet: the player has to found one.
    var isFounded: Bool { !save.guild.heroes.isEmpty }
    var guild: GuildState { save.guild }

    /// The last battles fought, to watch again; the latest is last.
    private(set) var battles: [BattleRecord] = []
    /// Rooms left to cross from tokens already burnt.
    private(set) var isCatchingUp = false
    private(set) var recap: Recap?
    private(set) var forecast: Forecast?
    /// The save could not be read: it was set aside and a new guild can be founded.
    private(set) var loadFailed = false
    /// It was set aside because it comes from the first versions, whose heroes are no more.
    private(set) var isFromBefore = false
    /// Whoever is being greeted.
    private(set) var greeting: Called?

    @ObservationIgnored var onNotices: (([Notice]) -> Void)?
    @ObservationIgnored private let file: SaveFile?
    @ObservationIgnored private let clock: () -> Date
    @ObservationIgnored private var backlog = 0
    @ObservationIgnored private var walk: Task<Void, Never>?
    @ObservationIgnored private var writing: Task<Void, Never>?
    @ObservationIgnored private var foretelling: Task<Void, Never>?
    /// What the tools reported last, for a guild founded later.
    @ObservationIgnored private var observed: [String: [String: Int]] = [:]
    /// When tokens last went into the lantern: the company walks a few minutes after, then waits.
    @ObservationIgnored private(set) var lastBurn: Date?

    var now: Date { clock() }

    /// `file` nil keeps everything in memory.
    init(file: SaveFile?, clock: @escaping () -> Date = Date.init) {
        self.file = file
        self.clock = clock
        guard let file else { return }
        do {
            if let loaded = try file.load() {
                save = loaded
                if save.deeds.isEmpty { save.deeds = GameStore.deeds(in: save.guild.journal) }
                file.backUp(day: Delver.day(clock()))
            }
        } catch {
            AppLog.write("save set aside: \(error)")
            file.setAside()
            loadFailed = true
            if case SaveFile.Failure.older = error { isFromBefore = true }
        }
    }

    // MARK: Founding

    func found(name: String, founders: Founders, seed: UInt64) {
        let today = LocalUsageReader.todayKey()
        var ledger = TokenLedger()
        ledger.open(observed, today: today)
        save.ledger = ledger
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        save.guild = .found(name: trimmed.isEmpty ? tr("Lanternhold", "Fort-Lanterne") : String(trimmed.prefix(28)), founders: founders, seed: seed,
                            pace: ledger.pace(today: today) ?? Pace.reference, now: now)
        save.seen = save.guild.nextEntry - 1
        loadFailed = false
        write(soon: false)
        // A first drop of oil, so that the company sets off at once instead of waiting for the next prompt.
        burn(GameStore.firstRooms * save.guild.delve.cost)
        foretell()
    }

    static let firstRooms = 4

    // MARK: Tokens

    /// What a journal still tells of each day. Its first day is cut short: it is left out.
    private static func deeds(in journal: [LogEntry]) -> [String: Deeds] {
        let formatter = LocalUsageReader.localDayFormatter()
        var out: [String: Deeds] = [:]
        for entry in journal {
            let day = formatter.string(from: entry.date)
            switch entry.kind {
            case .room(let room): out[day, default: Deeds()] = (out[day] ?? Deeds()) + Deeds(rooms: 1, kills: room.won && room.kind.isBattle ? room.foes.count : 0, bosses: room.won && room.kind == .boss ? 1 : 0)
            case .recruit: out[day, default: Deeds()].heroes += 1
            default: continue
            }
        }
        if let first = out.keys.min() { out[first] = nil }
        return out
    }

    /// The meter read the tools: what is new goes in the lantern. Returns it by tool.
    @discardableResult
    func take(_ observed: [String: [String: Int]]) -> [String: Int] {
        self.observed = observed
        guard isFounded else { return [:] }
        let known = save.ledger.tools
        let today = LocalUsageReader.todayKey()
        let fresh = save.ledger.credit(observed, today: today)
        if let pace = save.ledger.pace(today: today), abs(pace - save.guild.pace) > save.guild.pace * 0.02 { save.guild.pace = max(Pace.floor, pace) }
        burn(fresh)
        return save.ledger.tools.compactMapValues { $0 }.reduce(into: [:]) { out, tool in if tool.value > known[tool.key] ?? 0 { out[tool.key] = tool.value - (known[tool.key] ?? 0) } }
    }

    func burn(_ tokens: Int) {
        guard tokens > 0, isFounded else { return }
        lastBurn = now
        backlog += tokens
        guard walk == nil else { return }
        walk = Task {
            while backlog > 0 {
                let batch = backlog
                backlog = 0
                var left = batch
                while left > 0 {
                    left = step(left, rooms: 6)
                    isCatchingUp = left > 0
                    await Task.yield()
                }
            }
            isCatchingUp = false
            walk = nil
            foretell()
        }
    }

    /// Crosses at most this many rooms, and returns the tokens left.
    func step(_ tokens: Int, rooms: Int) -> Int {
        var delver = Delver(save.guild, now: now)
        let before = delver.state.nextEntry
        let left = delver.feed(tokens, limit: rooms)
        commit(delver, quiet: delver.state.nextEntry == before)
        return left
    }

    private func commit(_ delver: Delver, quiet: Bool = false) {
        let done = Deeds(from: save.guild.tally, to: delver.state.tally)
        if !done.isNothing {
            let day = LocalUsageReader.localDayFormatter().string(from: now)
            save.deeds[day] = (save.deeds[day] ?? Deeds()) + done
            if save.deeds.count > TokenBook.history { for day in save.deeds.keys.sorted().dropLast(TokenBook.history) { save.deeds[day] = nil } }
        }
        save.guild = delver.state
        if !delver.battles.isEmpty { battles = Array((battles + delver.battles).suffix(Delver.battlesKept)) }
        if !delver.notices.isEmpty { onNotices?(delver.notices) }
        write(soon: true, quiet: quiet)
    }

    /// Everything the player does goes through here.
    @discardableResult
    private func act(_ change: (inout Delver) -> Void) -> Bool {
        var delver = Delver(save.guild, now: now)
        change(&delver)
        guard delver.state != save.guild else { return false }
        commit(delver)
        foretell()
        return true
    }

    // MARK: Choices

    func chooseRoute(_ id: String) {
        act { if $0.state.delve.fork?.options.contains(id) == true { $0.state.delve.fork!.choice = $0.state.delve.fork!.choice == id ? nil : id } }
    }

    func chooseBoon(_ id: String) {
        act {
            guard $0.state.delve.boonOffer.contains(id) else { return }
            $0.bless(id)
            $0.state.log(.boon(id), at: $0.now)
        }
    }

    func chooseRelic(_ id: String, from offer: String) { act { $0.takeRelic(id, from: offer) } }

    func chooseTalent(_ pick: Int, tier: Int, hero id: String) {
        act {
            guard let k = $0.state.index(id), $0.state.heroes[k].level >= HeroClass.talentLevels[tier] else { return }
            $0.state.heroes[k].talents[tier] = pick
            if $0.state.heroes[k].openTiers.isEmpty { $0.state.waiting["talent:\(id)"] = nil }
        }
    }

    func addMastery(_ mastery: Mastery, hero id: String) {
        act { if let k = $0.state.index(id), $0.state.heroes[k].masteryLeft > 0 { $0.state.heroes[k].masteries[mastery.rawValue, default: 0] += 1 } }
    }

    func resetMasteries(hero id: String) {
        act { if let k = $0.state.index(id) { $0.state.heroes[k].masteries = [:] } }
    }

    // MARK: Heroes

    /// A flame for the lantern: someone answers, and is greeted at once.
    func call(_ grade: Flame) {
        act { $0.call(grade) }
        greetNext()
    }

    func callAll() {
        act { $0.callAll() }
        greetNext()
    }

    func makePact(_ figure: String) {
        act { $0.makePact(figure) }
        greetNext()
    }

    func wish(_ figure: String?) {
        act {
            guard $0.state.calls.wish != figure else { return }
            $0.state.calls.wish = figure
            $0.state.calls.isWishSure = false
        }
    }

    func awaken(_ id: String) { act { $0.awaken(id) } }

    /// Shows whoever has waited the longest.
    func greetNext() { greeting = guild.calls.unseen.first }

    /// Shows how someone arrived, once more.
    func replay(_ hero: Hero) {
        greeting = Called(id: GameStore.replayed, figure: hero.cast, grade: .plain, isNew: true, stars: 0, isPrismatic: hero.isPrismatic, date: hero.joined)
    }

    var isReplaying: Bool { greeting?.id == GameStore.replayed }
    private static let replayed = -1

    /// The one on screen has been greeted: on to the next, if any.
    func greet() {
        if isReplaying { return greeting = nil }
        act { if !$0.state.calls.unseen.isEmpty { $0.state.calls.unseen.removeFirst() } }
        greetNext()
    }

    func greetAll() {
        if isReplaying { return greeting = nil }
        act { $0.state.calls.unseen = [] }
        greeting = nil
    }

    func composeForMe() {
        act {
            $0.compose(dressing: true, isThorough: true)
            $0.state.steward.composes = true
        }
    }

    /// Puts a hero in the company, in place of another when it is full, or sends them to rest.
    func march(_ id: String, insteadOf other: String? = nil) {
        act {
            guard $0.state.hero(id) != nil, !$0.state.company.contains(id) else { return }
            $0.state.steward.composes = false
            if let other, let place = $0.state.company.firstIndex(of: other) {
                $0.state.company[place] = id
                $0.handOver(from: [other])
            } else if $0.state.company.count < GuildState.companySize {
                $0.state.company.append(id)
                if $0.state.steward.equips { $0.equipAll([id]) }
            }
        }
    }

    func rest(_ id: String) {
        act {
            guard $0.state.company.count > 1 else { return }
            $0.state.steward.composes = false
            $0.state.company.removeAll { $0 == id }
            $0.handOver(from: [id])
        }
    }

    func train(_ id: String) { act { $0.train(id) } }

    func stopTraining(_ id: String) { act { $0.state.training.removeAll { $0 == id } } }

    func see(hero id: String) { act { if let k = $0.state.index(id) { $0.state.heroes[k].isNew = false } } }

    // MARK: Gear

    func equip(_ item: String, on hero: String) {
        act {
            guard let k = $0.state.index(hero), let i = $0.state.stash.firstIndex(where: { $0.id == item }),
                  $0.state.stash[i].kind.fits($0.state.heroes[k].heroClass) else { return }
            var new = $0.state.stash.remove(at: i)
            new.isNew = false
            if let old = $0.state.heroes[k][new.slot] { $0.state.stash.append(old) }
            $0.state.heroes[k][new.slot] = new
        }
    }

    func unequip(_ slot: Slot, from hero: String) {
        act {
            guard let k = $0.state.index(hero), let item = $0.state.heroes[k][slot] else { return }
            $0.state.heroes[k][slot] = nil
            $0.state.stash.append(item)
        }
    }

    /// One hero picks in the armory; the four together share all the guild owns.
    func equipBest(_ hero: String? = nil) {
        act { if let hero { $0.equipAll([hero]) } else { $0.dressCompany() } }
    }

    func temper(_ item: String) { act { $0.temper(item) } }

    func salvage(_ items: Set<String>) {
        act {
            for item in $0.state.stash where items.contains(item.id) && !item.isLocked { $0.salvage(item) }
            $0.state.stash.removeAll { items.contains($0.id) && !$0.isLocked }
            $0.checkFeats()
        }
    }

    func toggleLock(item: String) {
        act {
            guard let place = $0.place(of: item) else { return }
            $0[place].isLocked.toggle()
        }
    }

    func see(item: String) {
        act {
            guard let place = $0.place(of: item), $0[place].isNew else { return }
            $0[place].isNew = false
        }
    }

    /// The whole reserve was looked at: nothing in it is new any more.
    func seeItems() { act { for i in $0.state.stash.indices where $0.state.stash[i].isNew { $0.state.stash[i].isNew = false } } }

    /// Draws a property again: returns what could replace it, two to choose from. Paid at once.
    func reforge(_ item: String, affix: Int) -> [Affix] {
        var out: [Affix] = []
        act {
            guard let place = $0.place(of: item), $0[place].affixes.indices.contains(affix) else { return }
            let target = $0[place]
            let cost = Forge.reforgeCost(target)
            guard $0.state.essence >= cost else { return }
            $0.state.essence -= cost
            $0.state.tally["reforged"] += 1
            var dice = Dice($0.state.seed, Dice.hash(item), UInt64($0.state.tally["reforged"]), UInt64(affix))
            let wearer = HeroClass.allCases.first { target.kind.fits($0) } ?? .warden
            let owner: HeroClass = if case .worn(let k, _) = place { $0.state.heroes[k].heroClass } else { wearer }
            let others = target.affixes.enumerated().filter { $0.offset != affix }.map(\.element.kind)
            out = LootMaker.affixes(2, slot: target.slot, for: owner, besides: others, dice: &dice)
        }
        return out
    }

    func settle(_ affix: Affix, at index: Int, of item: String) {
        act {
            guard let place = $0.place(of: item), $0[place].affixes.indices.contains(index) else { return }
            $0[place].affixes[index] = affix
        }
    }

    func carry(_ relic: String) {
        act {
            if $0.state.carried.contains(relic) {
                $0.state.carried.removeAll { $0 == relic }
            } else if $0.state.relics[relic] != nil, $0.state.carried.count < $0.state.relicSlots {
                $0.state.carried.append(relic)
            }
        }
    }

    func carryBest() { act { $0.state.carried = StewardMind.loadout($0.state) } }

    // MARK: The guild

    func raise(_ building: Building) { act { $0.raise(building) } }
    func invest() { act { $0.invest() } }

    func light(_ star: Constellation) {
        act {
            let rank = $0.state.rank(star), cost = star.cost(rank: rank)
            guard $0.state.embers >= cost, star.cap.map({ rank < $0 }) ?? true else { return }
            $0.state.embers -= cost
            $0.state.sky[star.rawValue, default: 0] += 1
        }
    }

    func beginAge(keeping heirlooms: Set<String>) { act { $0.beginAge(keeping: heirlooms) } }

    var canEnterRift: Bool {
        guild.bestEver >= Rift.opensAt && guild.rift.run == nil && guild.hunt == nil && guild.rift.lastTry != Delver.day(now)
    }

    func enterRift() {
        guard canEnterRift else { return }
        act {
            $0.prepare()
            $0.state.rift.lastTry = Delver.day($0.now)
            var run = RiftRun(start: Rift.start(bestEver: $0.state.bestEver))
            for hero in $0.state.marching { run.vitality[hero.id] = hero.vitality }
            for id in $0.state.company { if let k = $0.state.index(id) { $0.state.heroes[k].vitality = 1 } }
            $0.state.rift.run = run
            $0.price()
        }
    }

    func hunt(_ biome: Biome) { act { $0.startHunt(biome) } }
    func leaveHunt() { act { $0.endHunt(finished: false) } }
    func leaveRift() { act { if let run = $0.state.rift.run { $0.endRift(run) } } }

    func setSteward(_ change: (inout Steward) -> Void) { act { change(&$0.state.steward) } }
    func rename(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        act { $0.state.name = String(trimmed.prefix(28)) }
    }

    /// Lets the steward settle everything now.
    func settleAll() {
        act {
            let patience = $0.state.steward.patience, decides = $0.state.steward.decides
            $0.state.steward.patience = 0
            $0.state.steward.decides = true
            for hero in $0.state.heroes where !hero.openTiers.isEmpty { $0.state.waiting["talent:\(hero.id)"] = $0.now }
            if $0.state.flameTotal > 0 { $0.state.waiting["flame"] = $0.now }
            $0.settleChoices()
            $0.state.steward.patience = patience
            $0.state.steward.decides = decides
        }
    }

    // MARK: Looking

    /// The panel opens: what happened since last time, if it is worth a word.
    func arrive() {
        let entries = guild.journal.drop { $0.id <= save.seen }
        let fresh = Recap(entries, now: guild.delve.floor)
        recap = fresh.isWorthShowing ? fresh : nil
        save.seen = guild.nextEntry - 1
        foretell()
    }

    /// Everything up to now was seen as it happened.
    func watchOn() { save.seen = guild.nextEntry - 1 }

    func dismissRecap() { recap = nil }

    /// Regions conquered in all, when the last one has not been shown yet.
    var conquest: Int? {
        let won = Campaign.conquests(bestEver: guild.bestEver)
        return won > save.honored ? won : nil
    }

    func honor() {
        save.honored = Campaign.conquests(bestEver: guild.bestEver)
        write(soon: true)
    }

    /// Choices waiting for the player: as many as the home page lists.
    var choices: Int { Decision.open(guild).filter(\.isWaiting).count }

    /// Estimates, away from the screen, how the stretch should end.
    private func foretell() {
        foretelling?.cancel()
        let state = guild, date = now
        guard isFounded, state.rift.run == nil, state.hunt == nil else { return }
        foretelling = Task {
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            let result = await Task.detached(priority: .utility) { Forecast.run(state, at: date) }.value
            if !Task.isCancelled { forecast = result }
        }
    }

    // MARK: Saving

    /// Progress alone is written at most every half minute; anything else within two seconds.
    private func write(soon: Bool, quiet: Bool = false) {
        guard file != nil else { return }
        guard soon else {
            flush()
            return
        }
        if quiet, writing != nil { return }
        writing?.cancel()
        writing = Task {
            try? await Task.sleep(for: .seconds(quiet ? 30 : 2))
            guard !Task.isCancelled else { return }
            flush()
        }
    }

    func flush() {
        writing?.cancel()
        writing = nil
        guard let file, isFounded else { return }
        save.savedAt = now
        do { try file.write(save) } catch { AppLog.write("save failed: \(error)") }
    }

    func exportData() throws -> Data { try SaveFile.encode(save) }

    /// Replaces the guild by a saved one. What this Mac already credited stays credited.
    func restore(_ data: Data) throws {
        var loaded = try SaveFile.decode(data)
        guard !loaded.guild.heroes.isEmpty else { throw SaveFile.Failure.unreadable }
        let today = LocalUsageReader.todayKey()
        var ledger = loaded.ledger
        ledger.open(observed, today: today)
        ledger.days.merge(loaded.ledger.days) { max($0, $1) }
        loaded.ledger = ledger
        file?.backUp(day: "\(today)-before-import-\(Int(now.timeIntervalSince1970) % 100_000)")
        save = loaded
        battles = []
        recap = nil
        flush()
        foretell()
    }

    var backups: [URL] { file?.copies() ?? [] }
}
