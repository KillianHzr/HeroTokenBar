import CoreGraphics
import Foundation

/// Someone who moves, or an effect: every frame of every pose, cut from one picture.
struct Unit {
    enum Pose: String, CaseIterable { case stand, idle, run, attack, hit, death, play }

    struct Frame {
        let image: CGImage
        /// Where it goes on the canvas, in pixels from the top left.
        let place: CGRect
    }

    let size: CGSize
    /// The attack's frame where the blow lands.
    let blow: Int
    let poses: [Pose: [Frame]]
    /// The lights and darks of the body at rest.
    let tone: Tone?

    /// Pixels between the feet and the bottom of the canvas.
    static let ground: CGFloat = 16
    /// Seconds a frame lasts when nothing hurries it.
    static let beat = 0.08

    func frames(_ pose: Pose) -> [Frame] { poses[pose] ?? poses[.stand] ?? poses[.play] ?? [] }

    /// The frame shown after this long; a pose that does not loop stays on its last one.
    func frame(_ pose: Pose, after seconds: Double, beat: Double = Unit.beat, loops: Bool = true) -> Frame? {
        let all = frames(pose)
        guard !all.isEmpty else { return nil }
        let index = max(0, Int(seconds / beat))
        return all[loops ? index % all.count : min(all.count - 1, index)]
    }

    /// What is drawn of them standing still.
    var bounds: CGRect { frames(.stand).first?.place ?? CGRect(origin: .zero, size: size) }

    private struct Layout: Decodable {
        let width: Int, height: Int, blow: Int
        let poses: [String: [[Int]]]
    }

    @MainActor
    init?(picture: Data, layout: Data) {
        guard let sheet = Art.decode(picture), let layout = try? JSONDecoder().decode(Layout.self, from: layout) else { return nil }
        size = CGSize(width: layout.width, height: layout.height)
        blow = layout.blow
        var poses: [Pose: [Frame]] = [:]
        for (name, places) in layout.poses {
            guard let pose = Pose(rawValue: name) else { continue }
            poses[pose] = places.compactMap { p in
                guard p.count == 6, let piece = sheet.cropping(to: CGRect(x: p[0], y: p[1], width: p[2], height: p[3])) else { return nil }
                return Frame(image: piece, place: CGRect(x: p[4], y: p[5], width: p[2], height: p[3]))
            }
        }
        self.poses = poses
        tone = poses[.stand]?.first.map { Tone(of: $0.image) }
    }
}
