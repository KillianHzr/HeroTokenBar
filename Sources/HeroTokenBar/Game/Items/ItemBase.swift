import Foundation

enum Slot: String, Codable, CaseIterable, Sendable {
    case weapon, helm, armor, gloves, boots, charm

    var name: Phrase {
        switch self {
        case .weapon: Phrase("Weapon", "Arme")
        case .helm: Phrase("Head", "Tête")
        case .armor: Phrase("Body", "Corps")
        case .gloves: Phrase("Hands", "Mains")
        case .boots: Phrase("Feet", "Pieds")
        case .charm: Phrase("Charm", "Talisman")
        }
    }

    /// What the piece itself gives, in the hero's level-one units, whatever its properties.
    var mains: [(Stat, Double)] {
        switch self {
        case .weapon: [(.power, 8)]
        case .helm: [(.health, 22), (.ward, 10)]
        case .armor: [(.health, 40), (.armor, 14)]
        case .gloves: [(.power, 2), (.armor, 6)]
        case .boots: [(.health, 18), (.ward, 6), (.armor, 6)]
        case .charm: [(.power, 2), (.ward, 8)]
        }
    }
}

/// A kind of item: what it is called, who can wear it, how it looks. Three looks, plain, fine and precious, by rarity.
struct ItemBase: Sendable, Equatable {
    let id: String
    let slot: Slot
    let noun: Phrase
    var weapon: WeaponKind?
    var weight: ArmorWeight?

    /// The picture in the armory, and the layer drawn on the hero.
    func icon(_ look: Int) -> String { "item/\(id)\(look + 1)" }

    static func look(_ rarity: Rarity) -> Int { rarity <= .fine ? 0 : rarity <= .epic ? 1 : 2 }

    func fits(_ heroClass: HeroClass) -> Bool {
        if let weapon { return weapon == heroClass.data.weapon }
        if let weight { return weight == heroClass.data.armor }
        return true
    }

    static let all: [ItemBase] = weapons + heavy + medium + light + charms
    static let byID: [String: ItemBase] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    private static func arm(_ id: String, _ kind: WeaponKind, _ en: String, _ fr: String) -> ItemBase {
        ItemBase(id: id, slot: .weapon, noun: Phrase(en, fr), weapon: kind)
    }

    private static let weapons: [ItemBase] = [
        arm("sword", .blade, "Sword", "Épée"), arm("longsword", .blade, "Longsword", "Épée longue"),
        arm("falchion", .blade, "Falchion", "Fauchon"), arm("rapier", .blade, "Rapier", "Rapière"),
        arm("hatchet", .axe, "Hatchet", "Hachette"), arm("waraxe", .axe, "War Axe", "Hache de guerre"),
        arm("greataxe", .axe, "Greataxe", "Grande hache"), arm("scythe", .axe, "Scythe", "Faux"),
        arm("dagger", .dagger, "Dagger", "Dague"), arm("stiletto", .dagger, "Stiletto", "Stylet"),
        arm("quarterstaff", .polearm, "Quarterstaff", "Bâton ferré"), arm("spear", .polearm, "Spear", "Lance"),
        arm("halberd", .polearm, "Halberd", "Hallebarde"),
        arm("mace", .hammer, "Mace", "Masse"), arm("hammer", .hammer, "Hammer", "Marteau"),
        arm("morningstar", .hammer, "Morningstar", "Étoile du matin"), arm("flail", .hammer, "Flail", "Fléau"),
        arm("shortbow", .bow, "Shortbow", "Arc court"), arm("longbow", .bow, "Longbow", "Arc long"),
        arm("crossbow", .bow, "Crossbow", "Arbalète"),
        arm("staff", .staff, "Staff", "Bâton"), arm("crook", .staff, "Crook", "Crosse"),
        arm("scepter", .staff, "Scepter", "Sceptre"),
    ]

    private static func wear(_ id: String, _ slot: Slot, _ weight: ArmorWeight, _ en: String, _ fr: String) -> ItemBase {
        ItemBase(id: id, slot: slot, noun: Phrase(en, fr), weight: weight)
    }

    private static let heavy: [ItemBase] = [
        wear("helm", .helm, .heavy, "Helm", "Heaume"), wear("hornedHelm", .helm, .heavy, "Horned Helm", "Heaume à cornes"),
        wear("chainmail", .armor, .heavy, "Chainmail", "Cotte de mailles"), wear("scalemail", .armor, .heavy, "Scalemail", "Broigne"),
        wear("plate", .armor, .heavy, "Plate", "Harnois"),
        wear("gauntlets", .gloves, .heavy, "Gauntlets", "Gantelets"), wear("greaves", .boots, .heavy, "Greaves", "Grèves"),
    ]
    private static let medium: [ItemBase] = [
        wear("hood", .helm, .medium, "Hood", "Capuche"), wear("cap", .helm, .medium, "Cap", "Coiffe"),
        wear("jerkin", .armor, .medium, "Jerkin", "Pourpoint"), wear("coat", .armor, .medium, "Coat", "Manteau"),
        wear("leatherGloves", .gloves, .medium, "Gloves", "Gants"), wear("leatherBoots", .boots, .medium, "Boots", "Bottes"),
    ]
    private static let light: [ItemBase] = [
        wear("hat", .helm, .light, "Hat", "Chapeau"), wear("circlet", .helm, .light, "Circlet", "Diadème"),
        wear("robe", .armor, .light, "Robe", "Robe"), wear("vestment", .armor, .light, "Vestment", "Tunique"),
        wear("wraps", .gloves, .light, "Wraps", "Mitaines"), wear("sandals", .boots, .light, "Slippers", "Chaussons"),
    ]
    private static let charms: [ItemBase] = [
        ItemBase(id: "ring", slot: .charm, noun: Phrase("Ring", "Anneau")),
        ItemBase(id: "amulet", slot: .charm, noun: Phrase("Amulet", "Amulette")),
        ItemBase(id: "talisman", slot: .charm, noun: Phrase("Talisman", "Talisman")),
    ]

    /// What it is made of, by how deep it was found. Past the last, the list starts again with a numeral.
    func material(level: Int) -> (Phrase, cycle: Int) {
        let list: [Phrase] = switch (slot, weight) {
        case (.charm, _): ItemBase.gems
        case (_, .medium?): ItemBase.hides
        case (_, .light?): ItemBase.cloths
        default: weapon == .bow || weapon == .staff || id == "quarterstaff" ? ItemBase.woods : ItemBase.metals
        }
        let step = max(0, level - 1) / 12
        return (list[step % list.count], step / list.count)
    }

    private static let metals: [Phrase] = [
        Phrase("Scrap", "de récupération"), Phrase("Iron", "de fer"), Phrase("Steel", "d'acier"), Phrase("Blacksteel", "d'acier noir"),
        Phrase("Silver", "d'argent"), Phrase("Obsidian", "d'obsidienne"), Phrase("Moonsteel", "d'acier lunaire"),
        Phrase("Dragonbone", "d'os de dragon"), Phrase("Adamant", "d'adamant"), Phrase("Starmetal", "de métal stellaire"),
        Phrase("Abyssal", "des abysses"), Phrase("Eternal", "d'éternité"),
    ]
    private static let woods: [Phrase] = [
        Phrase("Crooked", "de bois tordu"), Phrase("Ash", "de frêne"), Phrase("Yew", "d'if"), Phrase("Blackthorn", "de prunellier"),
        Phrase("Bone", "d'os"), Phrase("Ebony", "d'ébène"), Phrase("Moonwood", "de bois lunaire"), Phrase("Dragonbone", "d'os de dragon"),
        Phrase("Heartwood", "de cœur d'arbre"), Phrase("Starwood", "de bois stellaire"), Phrase("Abyssal", "des abysses"),
        Phrase("Eternal", "d'éternité"),
    ]
    private static let hides: [Phrase] = [
        Phrase("Patched", "de pièces cousues"), Phrase("Leather", "de cuir"), Phrase("Studded", "de cuir clouté"), Phrase("Wolfhide", "de loup"),
        Phrase("Trollhide", "de troll"), Phrase("Scaled", "d'écailles"), Phrase("Nightskin", "de peau de nuit"), Phrase("Wyvern", "de vouivre"),
        Phrase("Demonhide", "de démon"), Phrase("Starhide", "de peau stellaire"), Phrase("Abyssal", "des abysses"), Phrase("Eternal", "d'éternité"),
    ]
    private static let cloths: [Phrase] = [
        Phrase("Ragged", "de chiffon"), Phrase("Linen", "de lin"), Phrase("Woolen", "de laine"), Phrase("Silk", "de soie"),
        Phrase("Velvet", "de velours"), Phrase("Spidersilk", "de soie d'araignée"), Phrase("Moonsilk", "de soie lunaire"),
        Phrase("Shadowweave", "d'ombre tissée"), Phrase("Phoenix", "de phénix"), Phrase("Starcloth", "d'étoffe stellaire"),
        Phrase("Abyssal", "des abysses"), Phrase("Eternal", "d'éternité"),
    ]
    private static let gems: [Phrase] = [
        Phrase("Copper", "de cuivre"), Phrase("Amber", "d'ambre"), Phrase("Jade", "de jade"), Phrase("Garnet", "de grenat"),
        Phrase("Pearl", "de perle"), Phrase("Amethyst", "d'améthyste"), Phrase("Sapphire", "de saphir"), Phrase("Ruby", "de rubis"),
        Phrase("Diamond", "de diamant"), Phrase("Starstone", "de pierre stellaire"), Phrase("Abyssal", "des abysses"),
        Phrase("Eternal", "d'éternité"),
    ]
}
