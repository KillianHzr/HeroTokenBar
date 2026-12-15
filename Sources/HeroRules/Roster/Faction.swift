import Foundation

/// A people of the roster. Each has its trial, its trinkets, its words for skill names.
public struct Faction: Sendable, Hashable, Identifiable {
    public static func == (lhs: Faction, rhs: Faction) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }

    public let id: String
    public let name: Phrase
    /// One line on who they are.
    public let motto: Phrase
    /// How often each affinity is found among them: tide, ember, grove, void.
    public let leanings: [Double]
    public let theme: Kit.Theme

    public static let all: [Faction] = [
        Faction(id: "sunguard", name: Phrase("Sunguard", "Garde solaire"), motto: Phrase("Knights sworn to the dawn", "Chevaliers jurés à l'aube"), leanings: [0.2, 0.5, 0.2, 0.1],
                theme: .init([Phrase("of Dawn", "de l'aube"), Phrase("of the Sun", "du soleil"), Phrase("of Light", "de lumière"), Phrase("of the Crown", "de la couronne")])),
        Faction(id: "mistblades", name: Phrase("Mistblades", "Lames de brume"), motto: Phrase("Swift blades of the eastern isles", "Lames vives des îles de l'est"), leanings: [0.3, 0.2, 0.4, 0.1],
                theme: .init([Phrase("of Mist", "de brume"), Phrase("of the Wind", "du vent"), Phrase("of Petals", "des pétales"), Phrase("of the Moon", "de la lune")])),
        Faction(id: "dunes", name: Phrase("Dune Empire", "Empire des dunes"), motto: Phrase("Sand, glass and the old gods", "Sable, verre et vieux dieux"), leanings: [0.2, 0.5, 0.2, 0.1],
                theme: .init([Phrase("of Sand", "de sable"), Phrase("of the Dunes", "des dunes"), Phrase("of Glass", "de verre"), Phrase("of the Oasis", "de l'oasis")])),
        Faction(id: "abyss", name: Phrase("Abyssal Court", "Cour de l'abîme"), motto: Phrase("What crawls up from below", "Ce qui remonte des profondeurs"), leanings: [0.2, 0.2, 0.2, 0.4],
                theme: .init([Phrase("of Shadow", "de l'ombre"), Phrase("of the Abyss", "de l'abîme"), Phrase("of Night", "de la nuit"), Phrase("of Bones", "des os")])),
        Faction(id: "primal", name: Phrase("Primal Brood", "Couvée primordiale"), motto: Phrase("Fang, scale and fire", "Crocs, écailles et feu"), leanings: [0.15, 0.3, 0.5, 0.05],
                theme: .init([Phrase("of Magma", "du magma"), Phrase("of the Wild", "des terres sauvages"), Phrase("of Fangs", "des crocs"), Phrase("of Stone", "de pierre")])),
        Faction(id: "frostborn", name: Phrase("Frostborn", "Enfants du givre"), motto: Phrase("The long winter's children", "Les enfants du long hiver"), leanings: [0.6, 0.1, 0.25, 0.05],
                theme: .init([Phrase("of Frost", "du givre"), Phrase("of Winter", "de l'hiver"), Phrase("of the Aurora", "de l'aurore"), Phrase("of Snow", "de neige")])),
        Faction(id: "clockwork", name: Phrase("Clockwork Union", "Union mécanique"), motto: Phrase("Gears that think, walls that walk", "Des rouages qui pensent, des murs qui marchent"), leanings: [0.45, 0.3, 0.15, 0.1],
                theme: .init([Phrase("of Gears", "des rouages"), Phrase("of Steel", "d'acier"), Phrase("of Sparks", "d'étincelles"), Phrase("of the Forge", "de la forge")])),
        Faction(id: "stone", name: Phrase("Stone Circle", "Cercle de pierre"), motto: Phrase("Patient giants of rock", "Géants de roche patients"), leanings: [0.2, 0.2, 0.5, 0.1],
                theme: .init([Phrase("of Granite", "de granit"), Phrase("of the Mountain", "de la montagne"), Phrase("of Crystal", "de cristal"), Phrase("of Moss", "de mousse")])),
        Faction(id: "conclave", name: Phrase("Arcane Conclave", "Conclave arcanique"), motto: Phrase("Scholars of the hidden art", "Les savants de l'art caché"), leanings: [0.45, 0.2, 0.2, 0.15],
                theme: .init([Phrase("of Runes", "des runes"), Phrase("of Stars", "des étoiles"), Phrase("of the Arcana", "des arcanes"), Phrase("of Ink", "d'encre")])),
        Faction(id: "pack", name: Phrase("Wild Pack", "Meute sauvage"), motto: Phrase("Beasts, pets and stray things", "Bêtes, compagnons et créatures errantes"), leanings: [0.25, 0.25, 0.4, 0.1],
                theme: .init([Phrase("of the Pack", "de la meute"), Phrase("of Thorns", "des ronces"), Phrase("of the Hunt", "de la chasse"), Phrase("of Feathers", "des plumes")])),
        Faction(id: "free", name: Phrase("Free Companies", "Compagnies libres"), motto: Phrase("Swords for hire, oaths for sale", "Épées à louer, serments à vendre"), leanings: [0.33, 0.33, 0.24, 0.1],
                theme: .init([Phrase("of the Road", "de la route"), Phrase("of Coin", "de l'or"), Phrase("of the Banner", "de la bannière"), Phrase("of Iron", "de fer")])),
        Faction(id: "wanderers", name: Phrase("Wanderers", "Vagabonds"), motto: Phrase("Strange folk of every land", "Gens étranges de toutes les terres"), leanings: [0.3, 0.3, 0.3, 0.1],
                theme: .init([Phrase("of Dreams", "des rêves"), Phrase("of the Marsh", "du marais"), Phrase("of Smoke", "de fumée"), Phrase("of the Lost", "des égarés")])),
        Faction(id: "outer", name: Phrase("The Outer Ones", "Les Hors-venus"), motto: Phrase("From beyond the edge of the map", "Venus d'au-delà de la carte"), leanings: [0.2, 0.2, 0.2, 0.4],
                theme: .init([Phrase("of the Void", "du néant"), Phrase("of Ages", "des âges"), Phrase("of the Comet", "de la comète"), Phrase("of Ruin", "de la ruine")])),
    ]

    public static let byID: [String: Faction] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
}
