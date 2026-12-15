import AppKit

/// The eight buildings of the painted citadel, as its layers name them.
enum Building: String, CaseIterable {
    case tavern, library, watchtower, vault, chapel, reliquary, forge, infirmary
}

/// The guild's citadel, put together from its layers (`art/town`): the walls, then each building at its look, then their light.
/// Everything is measured in points of a 440 by 720 picture.
@MainActor
enum Town {
    struct Place: Decodable {
        let body: [CGFloat]
        /// What can be touched: the building without its shadow.
        let shape: [CGFloat]
        let glow: [CGFloat]?
    }

    private struct Plan: Decodable {
        let size: [CGFloat]
        let buildings: [String: [Place]]
    }

    /// The levels at which a building changes its looks: raised, then grown, then grown again.
    nonisolated static let looks = [1, 5, 10]
    nonisolated static func look(_ level: Int) -> Int { looks.filter { level >= $0 }.count }
    /// The next level that shows.
    nonisolated static func nextLook(after level: Int) -> Int? { looks.first { $0 > level } }

    /// From the back to the front.
    static let order: [Building] = [.tavern, .library, .watchtower, .vault, .chapel, .reliquary, .forge, .infirmary]

    private static let folder = Resources.url("Town").map { FolderArt(folder: $0) }
    private static let plan: Plan? = folder?.file("town.json").flatMap { try? JSONDecoder().decode(Plan.self, from: $0) }
    private static var images: [String: CGImage] = [:]
    private static var pictures: [String: CGImage] = [:]

    static func place(_ building: Building, look: Int) -> Place? { plan?.buildings[building.rawValue].flatMap { $0.indices.contains(look) ? $0[look] : nil } }

    static func rect(_ box: [CGFloat]) -> CGRect { CGRect(x: box[0] / 2, y: box[1] / 2, width: box[2] / 2, height: box[3] / 2) }

    static func shape(_ building: Building, look: Int) -> CGRect { place(building, look: look).map { rect($0.shape) } ?? .zero }

    static func image(_ file: String) -> CGImage? {
        if let image = images[file] { return image }
        images[file] = folder?.file(file).flatMap(Art.decode)
        return images[file]
    }

    /// The light a building throws around it, and where.
    static func glow(_ building: Building, look: Int) -> (image: CGImage, rect: CGRect)? {
        guard let box = place(building, look: look)?.glow, let image = image("\(building.rawValue)\(look)-glow.jpg") else { return nil }
        return (image, rect(box))
    }

    /// The whole citadel. `bright`: the buildings in full light; the others keep a night light only.
    static func picture(_ looks: [Building: Int], bright: Set<Building>) -> CGImage? {
        let key = order.map { "\(looks[$0] ?? 0)\(bright.contains($0) ? "b" : "d")" }.joined()
        if let done = pictures[key] { return done }
        guard let plan, let base = image("base.jpg"), let canvas = Art.canvas(Int(plan.size[0]), Int(plan.size[1])) else { return nil }
        let size = CGSize(width: plan.size[0], height: plan.size[1])
        func spot(_ box: [CGFloat]) -> CGRect { CGRect(x: box[0], y: size.height - box[1] - box[3], width: box[2], height: box[3]) }
        canvas.draw(base, in: CGRect(origin: .zero, size: size))
        for building in order {
            let look = looks[building] ?? 0
            guard let place = place(building, look: look), let body = image("\(building.rawValue)\(look).png") else { continue }
            canvas.saveGState()
            canvas.beginTransparencyLayer(auxiliaryInfo: nil)
            canvas.draw(body, in: spot(place.body))
            if !bright.contains(building) {
                // Darker, the same colors: a lamp turned down, not a veil.
                canvas.setBlendMode(.multiply)
                // The great flame never goes that low.
                canvas.setFillColor(building == .tavern ? CGColor(srgbRed: 0.72, green: 0.56, blue: 0.62, alpha: 1) : CGColor(srgbRed: 0.62, green: 0.49, blue: 0.62, alpha: 1))
                canvas.fill(spot(place.body))
                canvas.setBlendMode(.destinationIn)
                canvas.draw(body, in: spot(place.body))
            }
            canvas.endTransparencyLayer()
            canvas.restoreGState()
        }
        canvas.setBlendMode(.screen)
        for building in order {
            let look = looks[building] ?? 0
            guard let box = place(building, look: look)?.glow, let glow = image("\(building.rawValue)\(look)-glow.jpg") else { continue }
            canvas.setAlpha(bright.contains(building) ? 1 : 0.25)
            canvas.draw(glow, in: spot(box))
        }
        if pictures.count > 12 { pictures = [:] }
        pictures[key] = canvas.makeImage()
        return pictures[key]
    }
}
