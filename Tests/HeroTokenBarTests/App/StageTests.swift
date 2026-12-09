import AppKit
import ImageIO
import XCTest
@testable import HeroTokenBar

/// What is shown of a battle matches what happened in it.
@MainActor
final class StageTests: XCTestCase {
    private func film(rooms: Int = 200) -> [BattleFilm] {
        var state = Sample.guild(), date = Sample.now, records: [BattleRecord] = []
        state.steward.patience = 0
        for _ in 0..<rooms {
            date += 300
            var delver = Delver(state, now: date)
            _ = delver.feed(max(1, delver.state.delve.cost - delver.state.delve.tokens), limit: 1)
            records += delver.battles
            state = delver.state
        }
        for hero in state.heroes { BattleFilm.heroes[hero.id] = hero }
        return records.suffix(25).map(BattleFilm.init)
    }

    func testAFilmEndsAsTheBattleDid() {
        for film in film() {
            XCTAssertEqual(film.won, film.record.report.won)
            XCTAssertLessThan(film.length, 19)
            let end = film.length
            let standing = film.actors.indices.filter { film.isDown($0, at: end) == nil }
            XCTAssertEqual(film.won, standing.contains { $0 < film.heroCount } && !standing.contains { $0 >= film.heroCount })
            for actor in film.actors {
                XCTAssertNotNil(actor.unit, "someone has no body")
                XCTAssertGreaterThan(actor.top, 20, "a head out of the picture")
            }
        }
    }

    /// A blow lands when the number shows, whoever strikes and however long their gesture.
    func testABlowLandsOnTime() {
        for name in Cast.all.map(\.art) + Monster.all.map(\.art) {
            let unit = Art.unit(name)!, gesture = BattleFilm.Gesture(unit, landing: 5)
            XCTAssertEqual(gesture.start + Double(unit.blow) * gesture.beat, 5, accuracy: 0.001, name)
            XCTAssertLessThan(gesture.end - gesture.start, 1.2, name)
        }
    }

    /// Nobody stands on a neighbour nor out of the picture.
    func testEveryoneHasAPlace() {
        for count in 1...5 {
            for fronts in 0...count {
                let rows = (0..<count).map { $0 < fronts ? Row.front : .back }
                for mirrored in [false, true] {
                    let places = BattleFilm.places(rows, mirrored: mirrored)
                    XCTAssertEqual(Set(places.map(\.x)).count, count)
                    for place in places { XCTAssertTrue((20...420).contains(place.x) && (130...175).contains(place.y), "\(place)") }
                    for (a, b) in zip(places.map(\.x).sorted(), places.map(\.x).sorted().dropFirst()) { XCTAssertGreaterThan(b - a, 24) }
                }
            }
        }
    }

    /// However long the company walks, the place fills the stage, always goes by the same way, and meets its mirror image.
    func testThePlaceNeverTurnsBack() {
        let width: CGFloat = 656
        var last: [Int: CGFloat] = [:]
        for step in 0..<60_000 {
            let walked = Double(step) * 2, panels = StagePainter.panels(walked: walked, width: width), first = Int(walked * StagePainter.drift / Double(width))
            XCTAssertLessThanOrEqual(panels.first!.x, 0)
            XCTAssertGreaterThanOrEqual(panels.last!.x + width, StageView.size.width)
            for (a, b) in zip(panels, panels.dropFirst()) {
                XCTAssertEqual(b.x - a.x, width, accuracy: 0.001)
                XCTAssertNotEqual(a.isMirrored, b.isMirrored)
            }
            for (i, panel) in panels.enumerated() {
                if let before = last[first + i] { XCTAssertLessThan(panel.x, before, "it turned back after \(walked) points") }
                last[first + i] = panel.x
            }
        }
        XCTAssertGreaterThan(last.count, 20, "the walk was too short to tell")
    }

    /// Only tokens make the company walk, and four minutes long. The panel used to watch the whole save, which every
    /// read of the tools changes: with the panel open, the company never stopped.
    func testOnlyTokensMakeTheCompanyWalk() {
        var now = Sample.now
        let store = GameStore(file: nil, clock: { now })
        XCTAssertFalse(StageModel.walks(lastBurn: store.lastBurn, now: now), "no guild, no walk")
        store.found(name: "Rest", founders: Founders.all[0], seed: 3)
        XCTAssertEqual(store.lastBurn, now, "the first drop sets the company off")
        let day = LocalUsageReader.todayKey()
        store.take(["codex": [day: 500]])
        now += 600
        store.take(["codex": [day: 1700]])
        let burnt = now
        XCTAssertEqual(store.lastBurn, burnt)
        for minute in 1...10 {
            now += 60
            store.take(["codex": [day: 1700]])
            XCTAssertEqual(store.lastBurn, burnt, "nothing new at minute \(minute)")
            XCTAssertEqual(StageModel.walks(lastBurn: store.lastBurn, now: now), minute < 4, "minute \(minute)")
        }
    }

    /// Waiting, the place stands still but for a camera held by hand: a few points, slowly, the stage always covered.
    /// Walking, the place still never turns back.
    func testTheCameraSwaysALittle() {
        let width: CGFloat = 656, frame = 1.0 / 24
        let stage = StageModel()
        stage.setMoving(false)
        XCTAssertEqual(stage.distance(at: Date().addingTimeInterval(600)), stage.distance(at: Date()), "the walls stand while the company waits")
        for step in 0..<20_000 {
            let clock = Double(step) * 0.37, sway = StagePainter.sway(clock), next = StagePainter.sway(clock + frame)
            XCTAssertLessThanOrEqual(abs(sway.width), 3)
            XCTAssertLessThanOrEqual(abs(sway.height), 1.5)
            XCTAssertLessThan(hypot(next.width - sway.width, next.height - sway.height), 0.05, "too fast at \(clock)")
            let panels = StagePainter.panels(walked: Double(step) * 2 - sway.width / StagePainter.drift, width: width)
            XCTAssertLessThanOrEqual(panels.first!.x, 0)
            XCTAssertGreaterThanOrEqual(panels.last!.x + width, StageView.size.width)
            let here = sway.width - clock * StageModel.walkSpeed * StagePainter.drift, there = next.width - (clock + frame) * StageModel.walkSpeed * StagePainter.drift
            XCTAssertLessThan(there, here, "the place turned back at \(clock)")
        }
    }

    /// Nobody's face is given away before they are summoned, not even by a rival guild.
    func testUnknownHeroesKeepTheirSecret() {
        let known = Cast.all[0], unknown = Cast.all[1]
        BattleFilm.heroes = [known.id: Hero(id: known.id, cast: known.id)]
        func rival(_ figure: Figure) -> Fighter { Fighter(face: .rival(figure.id), level: 1, row: .front, stats: Sample.dummy().stats, health: 1000, kit: Sample.dummy().kit, perks: []) }
        let setup = BattleSetup(heroes: [Sample.dummy()], foes: [rival(known), rival(unknown)], seed: 1)
        let film = BattleFilm(BattleRecord(id: 0, setup: setup, report: RoomReport(kind: .rivals, biome: .cellars), floor: 1))
        XCTAssertEqual(film.actors[1].sheen, .plain)
        XCTAssertEqual(film.actors[2].sheen, .dusk)
    }

    /// Solid gold is yellow, whatever the creature was made of, and does not flicker from a frame to the next.
    func testGildedOnesAreGold() {
        for monster in Monster.all {
            let unit = Art.unit(monster.art)!
            let looks = unit.frames(.stand).prefix(4).map { mean(Art.dyed($0.image, .gold, tone: unit.tone)) }
            XCTAssertGreaterThan(looks.map(\.0).reduce(0, +) / Double(looks.count), 130, "\(monster.id) is too dark for gold")
            for (red, green, blue) in looks {
                XCTAssertGreaterThan(red, green, monster.id)
                XCTAssertGreaterThan(green, blue * 1.4, monster.id)
            }
            // Some glow and fade in their own drawing: gold follows them. The others keep their shine.
            let drawn = unit.frames(.stand).prefix(4).map { mean($0.image) }.map { 0.35 * $0.0 + 0.5 * $0.1 + 0.15 * $0.2 }
            if drawn.max()! < drawn.min()! * 1.1 { XCTAssertLessThan(looks.map(\.0).max()! - looks.map(\.0).min()!, 30, "\(monster.id) flickers") }
        }
    }

    /// The average color of what is drawn.
    private func mean(_ image: CGImage) -> (Double, Double, Double) {
        let canvas = Art.canvas(image.width, image.height)!
        canvas.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let pixels = canvas.data!.bindMemory(to: UInt8.self, capacity: canvas.bytesPerRow * image.height)
        var sum = (0.0, 0.0, 0.0), count = 0.0
        for i in stride(from: 0, to: canvas.bytesPerRow * image.height, by: 4) where pixels[i + 3] > 200 { sum = (sum.0 + Double(pixels[i]), sum.1 + Double(pixels[i + 1]), sum.2 + Double(pixels[i + 2])); count += 1 }
        return (sum.0 / count, sum.1 / count, sum.2 / count)
    }

    /// The four have room on their stage, whoever they are.
    func testEveryHeroFitsTheTeamStage() {
        for figure in Cast.all {
            let body = Art.unit(figure.art)!.bounds, scale = TeamPage.scale(Hero(id: figure.id, cast: figure.id))
            XCTAssertLessThanOrEqual(body.width * scale, 132, figure.id)
            XCTAssertLessThanOrEqual(body.height * scale, 152, figure.id)
        }
    }

    /// An arrival copied as a film moves, and is there to paste as a file and as a picture.
    func testAnArrivalIsCopied() throws {
        let called = Called(id: 1, figure: "pell", grade: .plain, isNew: true, stars: 0, isPrismatic: false, date: Sample.now), length = Capture.length(called)
        XCTAssertGreaterThan(length, Capture.rest + 3)
        let frames = [0.5, length - 2, length - 1.4].compactMap { Capture.picture(called, at: $0, scale: 0.5) }
        XCTAssertEqual(frames.count, 3)
        XCTAssertNotEqual(frames[1].dataProvider?.data as Data?, frames[2].dataProvider?.data as Data?, "the hero stands still at the end")
        let data = try XCTUnwrap(Capture.encode(frames)), source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        XCTAssertEqual(CGImageSourceGetCount(source), 3)
        let board = NSPasteboard(name: NSPasteboard.Name("herotokenbar.tests"))
        XCTAssertTrue(Capture.copy(data, as: .gif, name: "test", to: board))
        XCTAssertEqual(board.data(forType: NSPasteboard.PasteboardType("com.compuserve.gif")), data)
        let file = try XCTUnwrap(board.string(forType: .fileURL).flatMap(URL.init))
        XCTAssertEqual(try Data(contentsOf: file), data)
        board.releaseGlobally()
    }

    /// The rarest ones have a moment of their own, which the film holds; the others arrive as before.
    func testTheRarestArriveInSplendor() throws {
        func called(_ rarity: Rarity, prismatic: Bool = false) -> Called { Called(id: 1, figure: Cast.of(rarity)[0].id, grade: .plain, isNew: true, stars: 0, isPrismatic: prismatic, date: Sample.now) }
        XCTAssertNil(Splendor(called(.rare)))
        XCTAssertNil(Splendor(called(.epic)))
        XCTAssertEqual(Splendor(called(.legendary))?.kind, .pillar)
        XCTAssertEqual(Splendor(called(.mythic))?.kind, .pillar)
        for rarity in Cast.rarities { XCTAssertEqual(Splendor(called(rarity, prismatic: true))?.kind, .glass) }
        for one in [called(.mythic), called(.rare, prismatic: true)] {
            let splendor = try XCTUnwrap(Splendor(one)), scene = Ceremony(called: one, left: 0, next: {}, skip: {})
            XCTAssertEqual(scene.reveal, scene.summit + splendor.length, accuracy: 1e-9)
            XCTAssertLessThan(splendor.burst + 1, splendor.length, "the shape is seen for a while")
            XCTAssertGreaterThan(Capture.length(one), scene.reveal + Capture.settled)
            // The burst is bright: the frame before it is not.
            let frames = [splendor.burst - 0.1, splendor.burst + 0.5].compactMap { Capture.picture(one, at: scene.summit + $0, scale: 0.25) }.map { mean($0) }
            XCTAssertGreaterThan(frames[1].0 + frames[1].1 + frames[1].2, (frames[0].0 + frames[0].1 + frames[0].2) * 1.5)
        }
    }

    /// An arrival seen again is the very scene the store asks for, drawn from its first light to its last, whoever it is.
    func testAnArrivalSeenAgainIsDrawn() throws {
        let store = GameStore(file: nil, clock: { Sample.now })
        store.found(name: "Again", founders: Founders.all[0], seed: 3)
        for (rarity, prismatic) in [(Rarity.rare, false), (.epic, true), (.mythic, false)] {
            var hero = Hero(id: "again", cast: Cast.of(rarity)[0].id)
            hero.isPrismatic = prismatic
            store.replay(hero)
            let called = try XCTUnwrap(store.greeting), length = Capture.length(called)
            for share in stride(from: 0.02, through: 1, by: 0.07) { XCTAssertNotNil(Capture.picture(called, at: length * share, scale: 0.25), "\(rarity) \(share)") }
        }
    }

    /// A prismatic hero goes through every hue as fast as a prismatic creature, and does not look plain where nothing moves.
    func testAPrismaticHeroShines() {
        let moments = stride(from: 0.0, to: 1.8, by: 0.1).map { $0 + 0.001 }
        XCTAssertEqual(moments.map { Sheen.prismatic.dye($0) }, moments.map { Sheen.variant(.prismatic, seed: "").dye($0) })
        XCTAssertEqual(Set(moments.map { "\(Sheen.prismatic.dye($0)!)" }).count, 18)
        guard case .hue(let degrees) = Sheen.prismatic.dye(Sheen.still) else { return XCTFail() }
        XCTAssertTrue((90...270).contains(degrees))
    }

    func testAVariantLooksDifferent() {
        let image = Art.unit("monster/cheeseRat")!.frames(.stand)[0].image
        func bytes(_ image: CGImage) -> Data? { image.dataProvider?.data as Data? }
        let looks = [Sheen.variant(.strange, seed: "cheeseRat"), .variant(.gilded, seed: ""), .shadow, .dusk].map { bytes(Art.dyed(image, $0.dye(0)!)) }
        XCTAssertEqual(Set(looks).count, 4)
        XCTAssertNil(Sheen.plain.dye(0))
        XCTAssertNotEqual(Sheen.variant(.prismatic, seed: "").dye(0), Sheen.variant(.prismatic, seed: "").dye(0.5))
    }
}
