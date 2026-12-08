import XCTest
@testable import HeroTokenBar

/// The content holds together: every name, number and picture the game may ask for exists.
@MainActor
final class ContentTests: XCTestCase {
    private func assertPicture(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let folders = ["Art", "Units"].compactMap { Resources.url($0) }
        XCTAssertTrue(folders.contains { FileManager.default.fileExists(atPath: $0.appendingPathComponent(name + ".png").path) }, "missing picture \(name)", file: file, line: line)
    }

    func testEveryPictureExists() {
        for base in ItemBase.all { for look in 0..<3 { assertPicture(base.icon(look)) } }
        for unique in Unique.all { assertPicture(unique.icon) }
        for relic in Relic.all { assertPicture(relic.icon) }
        for route in Route.all { assertPicture(route.icon) }
        for boon in Boon.all { assertPicture(boon.icon) }
        for building in Building.allCases { assertPicture(building.icon) }
        for feat in Feat.all { assertPicture(feat.icon) }
        for scene in Encounter.all { assertPicture("encounter/\(scene.id)") }
        for element in Element.allCases {
            assertPicture(element.glyph)
            assertPicture("trap/\(element.rawValue)")
        }
        for heroClass in HeroClass.allCases {
            assertPicture("glyph/\(heroClass.rawValue)")
            for skill in heroClass.kit { assertPicture(skill.icon) }
        }
        for slot in Slot.allCases { assertPicture("glyph/\(slot.rawValue)") }
        for name in ["gold", "essence", "ember", "crest", "flask", "lantern", "skull", "bestiary", "rift"] { assertPicture("icon/\(name)") }
        for name in ["chest", "chestOpen", "spring", "camp"] { assertPicture("room/\(name)") }
        let scenes = ["call", "dawn", "book", "hall"] + Biome.allCases.map(\.scene) + Origin.allCases.map(\.scene)
        for scene in scenes { XCTAssertNotNil(Art.scene(scene), "missing place \(scene)") }
    }

    /// Everyone who can be met stands, runs, strikes, reels and falls.
    func testEveryoneMoves() {
        for name in Cast.all.map(\.art) + Monster.all.map(\.art) {
            guard let unit = Art.unit(name) else { XCTFail("no one at \(name)"); continue }
            for pose in [Unit.Pose.stand, .run, .attack, .hit, .death] { XCTAssertFalse(unit.poses[pose]?.isEmpty ?? true, "\(name) has no \(pose)") }
            XCTAssertLessThan(unit.blow, unit.frames(.attack).count, name)
        }
        for name in Element.allCases.map({ "hit/\($0.rawValue)" }) + ["heal", "orb/rare", "orb/epic", "orb/legendary", "orb/mythic"] { XCTAssertFalse(Art.unit("fx/" + name)?.frames(.play).isEmpty ?? true, name) }
    }

    func testTheCastIsWhole() {
        XCTAssertEqual(Cast.all.count, 72)
        XCTAssertEqual(Set(Cast.all.map(\.id)).count, 72)
        XCTAssertEqual(Set(Cast.all.map(\.name.en)).count, 72, "two heroes share a name")
        for heroClass in HeroClass.allCases { XCTAssertEqual(Cast.rarities.map { rarity in Cast.of(heroClass).filter { $0.rarity == rarity }.count }, [2, 2, 1, 1], "\(heroClass)") }
        for figure in Cast.all {
            XCTAssertEqual(figure.traitData.count, figure.traits.count, figure.id)
            XCTAssertEqual(figure.signature != nil, figure.rarity >= .legendary, figure.id)
        }
        for origin in Origin.allCases { XCTAssertGreaterThanOrEqual(Cast.all.filter { $0.origin == origin }.count, 4, "\(origin) cannot resonate") }
    }

    func testTheClassesAreWhole() {
        for heroClass in HeroClass.allCases {
            let data = heroClass.data
            XCTAssertEqual(data.kit.count, 4, "\(heroClass)")
            XCTAssertEqual(data.kit[0].cooldown, 0)
            XCTAssertGreaterThan(data.kit[3].cooldown, 20)
            XCTAssertEqual(data.talents.map(\.count), [3, 3, 3, 3])
            for slot in Slot.allCases { XCTAssertTrue(ItemBase.all.contains { $0.slot == slot && $0.fits(heroClass) }, "\(heroClass) has nothing for \(slot)") }
        }
        XCTAssertEqual(Set(HeroClass.allCases.flatMap { $0.kit.map(\.id) }).count, 48)
    }

    func testEachLayerIsFullOfItsOwn() {
        for biome in Biome.allCases {
            XCTAssertEqual([Rarity.common, .fine, .rare, .epic].map { rarity in biome.data.monsters.filter { $0.rarity == rarity }.count }, [5, 3, 1, 1], "\(biome)")
            XCTAssertEqual(biome.data.bosses.count, 2)
            XCTAssertTrue(biome.data.monsters.contains { $0.archetype.row == .front })
            for boss in biome.data.bosses { XCTAssertEqual(boss.kit.count, 4) }
        }
        XCTAssertEqual(Monster.all.count, 156)
    }

    // MARK: Words

    /// Everything the player can read, in one language.
    private func words() -> [String] {
        var out: [String] = []
        func add(_ perks: [Perk]) { out += perks.map { $0.text() } }
        for heroClass in HeroClass.allCases {
            out += [heroClass.name.text, heroClass.data.motto.text] + heroClass.kit.flatMap { [$0.name.text, $0.summary] }
            for talent in heroClass.data.talents.joined() { out += [talent.name.text] + talent.perks.map { $0.text(kit: heroClass.kit) } }
        }
        for monster in Monster.all { out += [monster.name.text, monster.lore.text] + monster.kit.map(\.summary) }
        for biome in Biome.allCases { out += [biome.name.text, biome.data.line.text] }
        for unique in Unique.all { out += [unique.name.text, unique.lore.text]; add(unique.perks) }
        for set in GearSet.all { out += [set.name.text]; add(set.two + set.four) }
        for relic in Relic.all { out += [relic.name.text, relic.lore.text]; add(relic.perks(rank: 3)) }
        for route in Route.all { out += [route.name.text, route.line.text]; add(route.perks) }
        for boon in Boon.all { out += [boon.name.text]; add(boon.perks) }
        for omen in Omen.gifts + Omen.worries { out += [omen.name.text]; add(omen.perks) }
        for trait in Trait.all { out += [trait.name.text]; add(trait.perks) }
        for scene in Encounter.all { out += [scene.scene.text, scene.good.text, scene.bad.text] }
        for feat in Feat.all { out += [feat.name.text, feat.line.text] }
        for building in Building.allCases { out += [building.name.text] + building.effects(level: 0) + building.effects(level: 7) }
        for star in Constellation.allCases { out += [star.name.text, star.effect(rank: 0), star.effect(rank: 3)] }
        for stat in Stat.allCases { out += [stat.name.text, stat.explanation.text] }
        for condition in Condition.allCases { out += [condition.name.text, condition.effect(20)] }
        for trait in EliteTrait.allCases { out += [trait.name.text] }
        for figure in Cast.all { out += [figure.name.text, figure.title.text, figure.line.text]; add(figure.signature?.perks ?? []); if let signature = figure.signature { out.append(signature.name.text) } }
        for origin in Origin.allCases { out.append(origin.name.text); add([origin.gift] + origin.resonance(3)) }
        for variant in Variant.allCases { out += [variant.name.text, variant.line.text] }
        for grade in Flame.allCases { out.append(grade.name.text) }
        var dice = Dice(3)
        for rarity in Rarity.allCases { for heroClass in HeroClass.allCases { for slot in Slot.allCases { out.append(LootMaker.item(level: 60, rarity: rarity, for: heroClass, slot: slot, id: "x", dice: &dice).name) } } }
        return out
    }

    func testTheWordsAreClean() {
        let before = Lang.current
        defer { Lang.current = before }
        var counts: [Int] = []
        for language in Language.allCases {
            Lang.current = language
            let all = words()
            counts.append(all.count)
            for text in all {
                XCTAssertFalse(text.trimmingCharacters(in: .whitespaces).isEmpty)
                XCTAssertFalse(text.contains("\u{2014}") || text.contains("\u{2013}"), "dash in: \(text)")
                XCTAssertFalse(text.contains("«") || text.contains("»"), "chevrons in: \(text)")
                XCTAssertFalse(text.contains("  "), "double space in: \(text)")
                // Nothing is announced as giving nothing.
                XCTAssertNil(text.range(of: #"(?<![0-9.,])0[\s\x{202F}\x{00A0}]*(%|floors|étages)"#, options: .regularExpression), "a promise of zero: \(text)")
                XCTAssertNil(text.range(of: #"\bnan\b|Optional\(|\{n\}.*\{n\}"#, options: .regularExpression), text)
            }
        }
        XCTAssertEqual(Set(counts).count, 1)
    }

    /// The player has a citadel. A guild is kept for the day several play together: only the code says it, never in French.
    func testNobodyReadsGuild() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for case let file as URL in FileManager.default.enumerator(at: root.appendingPathComponent("Sources"), includingPropertiesForKeys: nil)! where file.pathExtension == "swift" && file.lastPathComponent != "Changelog.swift" {
            XCTAssertFalse(try String(contentsOf: file, encoding: .utf8).lowercased().contains("guilde"), file.lastPathComponent)
        }
    }

    /// Nothing of another game, anywhere the player or a reader of the sources can look.
    func testNothingBorrowedRemains() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let banned = ["poke" + "mon", "poké" + "mon", "poke" + "dex", "poke" + "token", "pika" + "chu", "shi" + "ny charm"]
        let files = FileManager.default.enumerator(at: root.appendingPathComponent("Sources"), includingPropertiesForKeys: nil)!
        for case let file as URL in files where file.pathExtension == "swift" {
            let text = try String(contentsOf: file, encoding: .utf8).lowercased()
            for word in banned { XCTAssertFalse(text.contains(word), "\(word) in \(file.lastPathComponent)") }
        }
    }
}
