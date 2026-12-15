import CoreGraphics
import CoreImage
import Foundation
import ImageIO

/// Where the game's pictures come from. The game asks for its own names ("monster/wolf", "item/sword2") and knows nothing
/// of who drew them: another source is another type here, or other files under the same names.
protocol ArtSource: Sendable {
    /// The picture's data, at once, or nil when this source has to fetch it or does not have it.
    func data(_ name: String) -> Data?
    /// The same, taking the time to fetch it.
    func fetch(_ name: String) async -> Data?
}

extension ArtSource {
    func fetch(_ name: String) async -> Data? { data(name) }
}

/// PNG files in a folder, named as the game names them.
struct FolderArt: ArtSource {
    let folder: URL

    func data(_ name: String) -> Data? { file(name + ".png") }
    func file(_ name: String) -> Data? { try? Data(contentsOf: folder.appendingPathComponent(name)) }
}

/// The public tile library on the web, for a picture the app was not shipped with; what it fetches is kept on disk.
struct TileLibrary: ArtSource {
    struct Manifest: Decodable, Sendable {
        let source: String
        let tiles: [String: String]
    }

    let manifest: Manifest
    let cache: FolderArt

    init?(manifest url: URL?, cache: URL) {
        guard let url, let data = try? Data(contentsOf: url), let manifest = try? JSONDecoder().decode(Manifest.self, from: data) else { return nil }
        self.manifest = manifest
        self.cache = FolderArt(folder: cache)
    }

    func data(_ name: String) -> Data? { cache.data(name) }

    func fetch(_ name: String) async -> Data? {
        guard let path = manifest.tiles[name], let url = URL(string: manifest.source + path + ".png"),
              let (data, answer) = try? await URLSession.shared.data(from: url), (answer as? HTTPURLResponse)?.statusCode == 200,
              Art.decode(data) != nil else { return nil }
        let file = cache.folder.appendingPathComponent(name + ".png")
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
        return data
    }
}

/// The lights and darks of a drawing: where they start, where they end, and which way they lean.
struct Tone {
    let low: Double
    let span: Double
    let lean: Double
    /// How much the darkest is lifted, for bodies that are nearly all black.
    let lift: Double

    static func light(_ red: UInt8, _ green: UInt8, _ blue: UInt8, _ alpha: Double) -> Double { (0.35 * Double(red) + 0.5 * Double(green) + 0.15 * Double(blue)) / alpha }

    @MainActor
    init(of image: CGImage) {
        var lights: [Double] = []
        if let canvas = Art.canvas(image.width, image.height) {
            canvas.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            if let pixels = canvas.data?.bindMemory(to: UInt8.self, capacity: canvas.bytesPerRow * image.height) {
                for i in stride(from: 0, to: canvas.bytesPerRow * image.height, by: 4) where pixels[i + 3] > 40 { lights.append(Tone.light(pixels[i], pixels[i + 1], pixels[i + 2], Double(pixels[i + 3]) / 255)) }
            }
        }
        lights.sort()
        guard let first = lights.first else { (low, span, lean, lift) = (0, 255, 1, 0); return }
        let start = lights.count > 20 ? lights[lights.count * 4 / 100] : first
        low = start
        span = max(30, lights[lights.count * 97 / 100] - start)
        // The middle of the body is brought to the middle of the gold.
        lean = min(1.6, max(0.3, log(0.56) / log(min(0.9, max(0.03, (lights[lights.count / 2] - start) / span)))))
        lift = max(0, 0.36 - pow(max(0, (lights[lights.count / 2] - start) / span), lean))
    }

    func place(_ light: Double) -> Double { lift + (1 - lift) * pow(min(1, max(0, (light - low) / span)), lean) }
}

/// A change of colors.
enum Dye: Equatable { case hue(Int), gold, shadow, dusk }

/// The game's pictures: decoded once, kept in memory.
@MainActor
enum Art {
    /// The player's own pictures, under the same names as those shipped, come before them.
    private static let own = FolderArt(folder: AppStatePaths.directory().appendingPathComponent("Art", isDirectory: true))

    /// Asked in order: the player's, those shipped with the app, the library on the web.
    static var sources: [any ArtSource] = {
        var out: [any ArtSource] = [own]
        for folder in ["Art", "Units"] { if let shipped = Resources.url(folder) { out.append(FolderArt(folder: shipped)) } }
        let cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("HeroTokenBar/Art", isDirectory: true)
        if let library = TileLibrary(manifest: Resources.url("tiles.json"), cache: cache) { out.append(library) }
        return out
    }()

    private static var images: [String: CGImage] = [:]
    private static var missing: Set<String> = []
    private static var units: [String: Unit] = [:]

    /// A still picture. Of someone who moves, as they stand.
    static func image(_ name: String) -> CGImage? {
        if let image = images[name] { return image }
        guard !missing.contains(name) else { return nil }
        if isUnit(name) {
            guard let still = unit(name)?.frames(.stand).first?.image else { return nil }
            images[name] = squared(still)
            return images[name]
        }
        for source in sources {
            if let data = source.data(name), let image = decode(data) {
                images[name] = image
                return image
            }
        }
        missing.insert(name)
        if AppEnv.isBundledApp { fetch(name) }
        return nil
    }

    static func isUnit(_ name: String) -> Bool { name.hasPrefix("u/") || name.hasPrefix("hero/") || name.hasPrefix("monster/") || name.hasPrefix("fx/") }

    static func unit(_ name: String) -> Unit? {
        if let unit = units[name] { return unit }
        for folder in [own.folder, Resources.url("Units")].compactMap({ $0 }) {
            let source = FolderArt(folder: folder)
            if let picture = source.data(name), let layout = source.file(name + ".json"), let unit = Unit(picture: picture, layout: layout) {
                units[name] = unit
                return unit
            }
        }
        return nil
    }

    /// A painted place.
    static func scene(_ name: String) -> CGImage? {
        let key = "scene:" + name
        if let image = images[key] { return image }
        guard let data = Resources.url("Scenes").flatMap({ FolderArt(folder: $0).file(name + ".jpg") }) else { return nil }
        images[key] = decode(data)
        return images[key]
    }

    private static func fetch(_ name: String) {
        let sources = self.sources
        Task {
            for source in sources {
                guard let data = await source.fetch(name), let image = decode(data) else { continue }
                images[name] = image
                missing.remove(name)
                return
            }
        }
    }

    nonisolated static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    // MARK: Sizes

    /// On a square, feet at the bottom.
    private static var busts: [String: CGImage] = [:]

    /// Someone as a portrait, as the games frame them: the top of a standing figure, the whole of a beast wider than tall
    /// (its head on the side it faces).
    static func bust(_ name: String) -> CGImage? {
        if let done = busts[name] { return done }
        guard let still = unit(name)?.frames(.stand).first?.image else { return nil }
        let w = still.width, h = still.height
        let rect: CGRect
        if h >= w {
            let side = min(h, Int(Double(w) * 1.1))
            rect = CGRect(x: (w - side) / 2, y: 0, width: side, height: side)
        } else {
            rect = CGRect(x: Int(Double(w - h) * 0.7), y: 0, width: h, height: h)
        }
        // A square canvas: whatever falls outside the picture stays clear.
        let side = Int(rect.width)
        guard side > 0, let canvas = canvas(side, side) else { return still }
        canvas.draw(still, in: CGRect(x: -rect.minX, y: CGFloat(side) - CGFloat(h) + rect.minY, width: CGFloat(w), height: CGFloat(h)))
        let made = canvas.makeImage() ?? still
        busts[name] = made
        return made
    }

    private static func squared(_ image: CGImage) -> CGImage {
        let side = max(image.width, image.height) + 2
        guard let canvas = canvas(side, side) else { return image }
        canvas.draw(image, in: CGRect(x: (side - image.width) / 2, y: 1, width: image.width, height: image.height))
        return canvas.makeImage() ?? image
    }

    private static var enlarged: [String: CGImage] = [:]

    /// The picture at this many pixels, its own pixels kept sharp: enlarged whole, then brought down to size, so that none
    /// is wider than its neighbour.
    static func enlarged(_ image: CGImage, pixels: Int) -> CGImage {
        guard image.width != pixels, image.width > 0, pixels > 0 else { return image }
        let key = "\(ObjectIdentifier(image).hashValue):\(pixels)"
        if let done = enlarged[key] { return done }
        let times = max(1, Int((Double(pixels) / Double(image.width)).rounded(.up)))
        guard let big = canvas(image.width * times, image.height * times) else { return image }
        big.draw(image, in: CGRect(x: 0, y: 0, width: image.width * times, height: image.height * times))
        var out = big.makeImage() ?? image
        if image.width * times != pixels {
            let height = Int((Double(image.height) / Double(image.width) * Double(pixels)).rounded())
            if let small = canvas(pixels, max(1, height)) {
                small.interpolationQuality = .high
                small.draw(out, in: CGRect(x: 0, y: 0, width: pixels, height: max(1, height)))
                out = small.makeImage() ?? out
            }
        }
        if enlarged.count > 1500 { enlarged = [:] }
        enlarged[key] = out
        return out
    }

    // MARK: Colors

    private static let mixer = CIContext(options: [.cacheIntermediates: false])
    private static var dyes: [String: CGImage] = [:]

    /// Its outline filled with one color.
    private static func flat(_ source: CIImage, _ red: Double, _ green: Double, _ blue: Double) -> CIImage {
        CIImage(color: CIColor(red: red, green: green, blue: blue)).cropped(to: source.extent).applyingFilter("CISourceInCompositing", parameters: ["inputBackgroundImage": source])
    }

    /// From the deepest shade of the metal to its brightest edge.
    private static let gold: [(Double, (Double, Double, Double))] = [(0, (44, 14, 0)), (0.22, (122, 52, 0)), (0.45, (214, 128, 6)), (0.66, (255, 192, 28)), (0.84, (255, 230, 96)), (1, (255, 252, 222))]

    private static let ingot: [(UInt8, UInt8, UInt8)] = (0..<256).map { i in
        let v = Double(i) / 255, k = gold.dropFirst().firstIndex { v <= $0.0 } ?? gold.count - 1, (a, low) = gold[k - 1], (b, high) = gold[k], t = (v - a) / (b - a)
        return (UInt8(low.0 + (high.0 - low.0) * t), UInt8(low.1 + (high.1 - low.1) * t), UInt8(low.2 + (high.2 - low.2) * t))
    }

    /// Cast in solid gold: only the light and dark of the drawing are kept, spread over the whole range of the metal.
    private static func gilded(_ image: CGImage, _ tone: Tone) -> CGImage? {
        guard let canvas = canvas(image.width, image.height) else { return nil }
        canvas.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let pixels = canvas.data?.bindMemory(to: UInt8.self, capacity: canvas.bytesPerRow * image.height) else { return nil }
        for i in stride(from: 0, to: canvas.bytesPerRow * image.height, by: 4) where pixels[i + 3] > 0 {
            let alpha = Double(pixels[i + 3]) / 255, metal = ingot[Int(255 * tone.place(Tone.light(pixels[i], pixels[i + 1], pixels[i + 2], alpha)))]
            (pixels[i], pixels[i + 1], pixels[i + 2]) = (UInt8(Double(metal.0) * alpha), UInt8(Double(metal.1) * alpha), UInt8(Double(metal.2) * alpha))
        }
        return canvas.makeImage()
    }

    /// The same drawing in other colors. `tone`: that of the whole body, so that gold does not flicker from a frame to the next.
    static func dyed(_ image: CGImage, _ dye: Dye, tone: Tone? = nil) -> CGImage {
        let key = "\(ObjectIdentifier(image).hashValue):\(dye)"
        if let done = dyes[key] { return done }
        let source = CIImage(cgImage: image)
        let out: CIImage = switch dye {
        case .hue(let degrees): source.applyingFilter("CIHueAdjust", parameters: ["inputAngle": Double(degrees) * .pi / 180]).applyingFilter("CIColorControls", parameters: ["inputSaturation": 1.2])
        case .gold: gilded(image, tone ?? Tone(of: image)).map { CIImage(cgImage: $0) } ?? source
        case .shadow: flat(source, 0, 0, 0)
        case .dusk: flat(source, 0.17, 0.19, 0.33)
        }
        let made = mixer.createCGImage(out, from: source.extent) ?? image
        if dyes.count > 2500 { dyes = [:] }
        dyes[key] = made
        return made
    }

    nonisolated static func canvas(_ width: Int, _ height: Int) -> CGContext? {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.interpolationQuality = .none
        return context
    }
}
