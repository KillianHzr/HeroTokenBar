import Foundation
import HeroRules

/// Everything kept between two launches.
struct Save: Codable, Sendable, Equatable {
    var account = Account()
    var ledger = TokenLedger()
    /// The last journal line the player has seen.
    var seen = -1
    /// What the heroes did, day by day, with what was burnt.
    var deeds: [String: Deeds] = [:]
    var savedAt = Date(timeIntervalSinceReferenceDate: 0)
    /// The account as the player last saw it: the return report compares with it.
    var look: Look?
}

/// The save on disk: written whole, read with tolerance, copied once a day. The 2.x guild (`guild.json`) is never touched.
struct SaveFile: Sendable {
    let folder: URL

    init(folder: URL = AppStatePaths.directory()) { self.folder = folder }

    var url: URL { folder.appendingPathComponent("account.json") }
    /// The game before 3.0, kept as it was.
    var former: URL { folder.appendingPathComponent("guild.json") }
    var backups: URL { folder.appendingPathComponent("Backups", isDirectory: true) }
    static let backupsKept = 10

    enum Failure: Error { case unreadable }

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
        guard saved["account"] is [String: Any] else { throw Failure.unreadable }
        let merged = merge(saved, over: blank)
        return try decoder.decode(Save.self, from: JSONSerialization.data(withJSONObject: merged))
    }

    private static func merge(_ saved: [String: Any], over blank: [String: Any]) -> [String: Any] {
        var out = blank
        for (key, value) in saved {
            if let inner = value as? [String: Any], let under = blank[key] as? [String: Any] { out[key] = merge(inner, over: under) } else { out[key] = value }
        }
        return out
    }

    // MARK: Copies

    /// Keeps one copy a day, the oldest making room.
    func backUp(day: String) {
        let files = FileManager.default
        guard files.fileExists(atPath: url.path) else { return }
        try? files.createDirectory(at: backups, withIntermediateDirectories: true)
        let copy = backups.appendingPathComponent("account-\(day).json")
        guard !files.fileExists(atPath: copy.path) else { return }
        try? files.copyItem(at: url, to: copy)
        for old in copies().dropFirst(SaveFile.backupsKept) { try? files.removeItem(at: old) }
    }

    /// The copies, latest first.
    func copies() -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: backups, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("account-") && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    /// An unreadable save is set aside, never overwritten.
    func setAside() {
        let target = folder.appendingPathComponent("account-unreadable-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.moveItem(at: url, to: target)
    }
}

