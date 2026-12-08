import SwiftUI
import XCTest
@testable import HeroTokenBar

@MainActor
final class TownTests: XCTestCase {
    func testABuildingGrowsWithItsLevels() {
        XCTAssertEqual([0, 1, 4, 5, 9, 10, 60].map(Town.look), [0, 1, 1, 2, 2, 3, 3])
        XCTAssertEqual([0, 1, 5, 9].map(Town.nextLook), [1, 5, 10, 10])
        XCTAssertNil(Town.nextLook(after: 10))
    }

    /// Every building has its drawing at every look, inside the picture, and its light once it stands.
    func testEveryLayerIsThere() throws {
        XCTAssertEqual(Set(Town.order), Set(Building.allCases))
        let panel = CGRect(origin: .zero, size: PanelView.size)
        for building in Building.allCases {
            for look in 0...3 {
                let place = try XCTUnwrap(Town.place(building, look: look), "\(building) \(look)"), body = try XCTUnwrap(Town.image("\(building.rawValue)\(look).png"), "\(building) \(look)")
                XCTAssertEqual(CGFloat(body.width), place.body[2])
                XCTAssertEqual(CGFloat(body.height), place.body[3])
                XCTAssertTrue(panel.insetBy(dx: -1, dy: -1).contains(Town.rect(place.body)), "\(building) \(look)")
                if look > 0 { XCTAssertNotNil(Town.glow(building, look: look), "\(building) \(look)") }
            }
            // It stands where it stood, and gets larger.
            let sizes = (1...3).map { Town.shape(building, look: $0) }
            XCTAssertGreaterThan(sizes[2].width * sizes[2].height, sizes[0].width * sizes[0].height, "\(building)")
            XCTAssertLessThan(abs(sizes[2].midX - sizes[0].midX), 24, "\(building)")
        }
    }

    /// What can be improved stands out: its corner of the picture is much brighter than the same one at rest.
    func testWhatCanBeImprovedShines() throws {
        let looks = Dictionary(uniqueKeysWithValues: Building.allCases.map { ($0, 1) })
        func light(_ bright: Set<Building>, _ shape: CGRect) throws -> Double {
            let picture = try XCTUnwrap(Town.picture(looks, bright: bright)), part = try XCTUnwrap(picture.cropping(to: CGRect(x: shape.minX * 2, y: shape.minY * 2, width: shape.width * 2, height: shape.height * 2)))
            let canvas = Art.canvas(part.width, part.height)!
            canvas.draw(part, in: CGRect(x: 0, y: 0, width: part.width, height: part.height))
            let pixels = canvas.data!.bindMemory(to: UInt8.self, capacity: canvas.bytesPerRow * part.height)
            var sum = 0.0
            for i in stride(from: 0, to: canvas.bytesPerRow * part.height, by: 4) { sum += Double(pixels[i]) + Double(pixels[i + 1]) + Double(pixels[i + 2]) }
            return sum / Double(part.width * part.height)
        }
        for building in Building.allCases {
            let shape = Town.shape(building, look: 1)
            XCTAssertGreaterThan(try light([building], shape), try light([], shape) * 1.25, "\(building)")
        }
    }

    /// What only lives for a moment is drawn all the way: a building raised, at every look, and a region conquered.
    func testPassingMomentsAreDrawn() {
        let now = Sample.now
        for look in 0...3 {
            let looks = Dictionary(uniqueKeysWithValues: Building.allCases.map { ($0, look) })
            for building in Building.allCases {
                let view = CitadelView(looks: looks, bright: [building], raised: (building, now.addingTimeInterval(-0.2 - 0.35 * Double(look))), frozen: now), renderer = ImageRenderer(content: view)
                renderer.scale = 0.25
                XCTAssertNotNil(renderer.cgImage, "\(building) \(look)")
            }
        }
        let store = GameStore(file: nil, clock: { now })
        store.found(name: "Moments", founders: Founders.all[0], seed: 3)
        for count in [1, 5, 13, 14, 40] {
            let renderer = ImageRenderer(content: ConquestView(store: store, count: count, frozen: now) { _ in }.environment(Navigator()))
            renderer.scale = 0.25
            XCTAssertNotNil(renderer.cgImage, "\(count)")
        }
    }

    /// Names stand on the picture without covering one another, price included, in the longest language.
    func testPlatesHaveRoom() {
        let boxes = Building.allCases.map { (building: $0, box: CGRect(x: GuildPage.plates[$0]!.x - 60, y: GuildPage.plates[$0]!.y - 23, width: 120, height: 46)) }
        for (i, one) in boxes.enumerated() {
            XCTAssertTrue(CGRect(x: 0, y: 90, width: 440, height: 490).contains(one.box), "\(one.building)")
            for other in boxes.dropFirst(i + 1) { XCTAssertFalse(one.box.intersects(other.box), "\(one.building) and \(other.building)") }
        }
    }
}
