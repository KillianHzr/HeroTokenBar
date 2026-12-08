import AppKit

/// Every creature in each of its versions, as the game draws them: `HeroTokenBar --specimens <folder>`. A sheet each (usual,
/// strange, gilded, prismatic from top to bottom, one frame after the other) and a list of them.
@MainActor
enum Specimens {
    private struct Entry: Codable {
        let id, name, place, placeName, rarity, lore: String
        let isBoss: Bool
        let width, height, frames: Int
    }

    /// The prismatic ones go through all their hues in this many pictures.
    private static let hues = 18

    static func run(_ arguments: [String]) {
        let folder = URL(fileURLWithPath: arguments.first ?? "specimens", isDirectory: true)
        Lang.current = arguments.dropFirst().first == "en" ? .en : .fr
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var entries: [Entry] = []
        for biome in Biome.allCases {
            for monster in Bestiary.creatures(of: biome) {
                guard let unit = Art.unit(monster.art) else { continue }
                let frames = unit.frames(.stand), box = frames.reduce(CGRect.null) { $0.union($1.place) }, width = Int(box.width), height = Int(box.height)
                let versions: [Variant?] = [nil, .strange, .gilded, .prismatic]
                guard let canvas = Art.canvas(width * max(frames.count, hues), height * versions.count) else { continue }
                for (row, variant) in versions.enumerated() {
                    for i in 0..<(variant == .prismatic ? hues : frames.count) {
                        // A tenth of a second a hue, as in the game.
                        let frame = frames[variant == .prismatic ? Int(Double(i) * 0.1 / Unit.beat) % frames.count : i]
                        let image = Sheen.of(variant, monster.id).dye(Double(i) / 10 + 0.001).map { Art.dyed(frame.image, $0) } ?? frame.image
                        canvas.draw(image, in: CGRect(x: Double(i * width) + frame.place.minX - box.minX, y: Double((versions.count - 1 - row) * height) + box.maxY - frame.place.maxY, width: frame.place.width, height: frame.place.height))
                    }
                }
                guard let sheet = canvas.makeImage() else { continue }
                try? NSBitmapImageRep(cgImage: sheet).representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(monster.id + ".png"))
                entries.append(Entry(id: monster.id, name: monster.name.text, place: biome.rawValue, placeName: biome.name.text, rarity: monster.rarity.name.text, lore: monster.lore.text, isBoss: monster.isBoss, width: width, height: height, frames: frames.count))
            }
        }
        try? JSONEncoder().encode(entries).write(to: folder.appendingPathComponent("list.json"))
    }
}
