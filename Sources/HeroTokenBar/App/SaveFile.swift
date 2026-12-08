import Foundation

/// Everything kept between two launches.
struct Save: Codable, Sendable, Equatable {
    var guild = GuildState()
    var ledger = TokenLedger()
    /// The last journal line the player has seen.
    var seen = -1
    /// Regions whose conquest was shown to the player.
    var honored = 0
    /// What the team did, day by day, with what was burnt.
    var deeds: [String: Deeds] = [:]
    var savedAt = Date(timeIntervalSinceReferenceDate: 0)
}

/// The save on disk: written whole, read with tolerance, copied once a day.
struct SaveFile: Sendable {
    let folder: URL

    init(folder: URL = AppStatePaths.directory()) { self.folder = folder }

    var url: URL { folder.appendingPathComponent("guild.json") }
    var backups: URL { folder.appendingPathComponent("Backups", isDirectory: true) }
    static let backupsKept = 10

    enum Failure: Error { case unreadable, older }

    /// Nil when there is none yet.
    func load() throws -> Save? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try SaveFile.decode(Data(contentsOf: url))
    }

    func write(_ save: Save) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try SaveFile.encode(save).write(to: url, options: .atomic)
    }

    static func encode(_ save: Save) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.nonConformingFloatEncodingStrategy = .convertToString(positiveInfinity: "inf", negativeInfinity: "-inf", nan: "nan")
        return try encoder.encode(save)
    }

    /// Reads a save from any version: whatever a newer build added takes its starting value.
    static func decode(_ data: Data) throws -> Save {
        let decoder = JSONDecoder()
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(positiveInfinity: "inf", negativeInfinity: "-inf", nan: "nan")
        guard let saved = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let blank = try JSONSerialization.jsonObject(with: encode(Save())) as? [String: Any] else { throw Failure.unreadable }
        guard let guild = saved["guild"] as? [String: Any] else { throw Failure.unreadable }
        let version = guild["version"] as? Int ?? 0
        guard version >= GuildState.oldest else { throw Failure.older }
        var merged = merge(saved, over: blank)
        if var guild = merged["guild"] as? [String: Any] {
            guild["heroes"] = fill(guild["heroes"], like: blankHero)
            guild["stash"] = fill(guild["stash"], like: blankItem)
            // Until 2.1, what was gained since the last camp was kept apart.
            if version < 3, let delve = guild["delve"] as? [String: Any], let haul = delve["haul"] as? [String: Any] {
                for purse in ["gold", "essence"] { guild[purse] = (guild[purse] as? Double ?? 0) + (haul[purse] as? Double ?? 0) }
                guild["version"] = GuildState.format
            }
            merged["guild"] = guild
        }
        return try decoder.decode(Save.self, from: JSONSerialization.data(withJSONObject: merged))
    }

    private static func merge(_ saved: [String: Any], over blank: [String: Any]) -> [String: Any] {
        var out = blank
        for (key, value) in saved {
            if let inner = value as? [String: Any], let under = blank[key] as? [String: Any] { out[key] = merge(inner, over: under) } else { out[key] = value }
        }
        return out
    }

    private static func fill(_ list: Any?, like blank: [String: Any]) -> [[String: Any]] {
        (list as? [[String: Any]] ?? []).map { merge($0, over: blank) }
    }

    private static var blankHero: [String: Any] { blank(Hero(id: "", cast: "")) }
    private static var blankItem: [String: Any] { blank(Item(id: "", base: "sword", level: 1, rarity: .common)) }

    private static func blank(_ value: some Encodable) -> [String: Any] {
        let encoder = JSONEncoder()
        return (try? JSONSerialization.jsonObject(with: encoder.encode(value)) as? [String: Any]) ?? [:]
    }

    // MARK: Copies

    /// Keeps one copy a day, the oldest making room.
    func backUp(day: String) {
        let files = FileManager.default
        guard files.fileExists(atPath: url.path) else { return }
        try? files.createDirectory(at: backups, withIntermediateDirectories: true)
        let copy = backups.appendingPathComponent("guild-\(day).json")
        guard !files.fileExists(atPath: copy.path) else { return }
        try? files.copyItem(at: url, to: copy)
        for old in copies().dropFirst(SaveFile.backupsKept) { try? files.removeItem(at: old) }
    }

    /// The copies, latest first.
    func copies() -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: backups, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("guild-") && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    /// An unreadable save is set aside, never overwritten.
    func setAside() {
        let target = folder.appendingPathComponent("guild-unreadable-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.moveItem(at: url, to: target)
    }
}
