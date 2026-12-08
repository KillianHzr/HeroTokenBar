import Foundation

/// Something about a hero that no training gives.
struct Trait: Sendable, Equatable, Identifiable {
    let id: String
    let name: Phrase
    let perks: [Perk]
    /// Rarer traits are stronger.
    var isPrecious = false

    static let byID: [String: Trait] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    private static func trait(_ id: String, _ en: String, _ fr: String, _ perks: Perk..., precious: Bool = false) -> Trait {
        Trait(id: id, name: Phrase(en, fr), perks: perks, isPrecious: precious)
    }

    static let all: [Trait] = ordinary + precious

    private static let ordinary: [Trait] = [
        trait("stubborn", "Stubborn", "Tête de mule", .stat(.toughness, 3)),
        trait("sturdy", "Sturdy", "Carrure solide", .stat(.health, 7)),
        trait("strong", "Strong arm", "Bras solide", .stat(.power, 5)),
        trait("quick", "Quick", "Vif comme l'éclair", .stat(.haste, 5)),
        trait("sharp", "Sharp-eyed", "Œil de lynx", .stat(.crit, 4)),
        trait("cruel", "Merciless", "Sans pitié", .stat(.critDamage, 15)),
        trait("nimble", "Nimble", "Pied léger", .stat(.evasion, 4)),
        trait("greedy", "Greedy", "Doigts crochus", .stat(.gold, 15)),
        trait("lucky", "Born lucky", "Bonne étoile", .stat(.luck, 8)),
        trait("curious", "Curious", "Curiosité maladive", .stat(.insight, 8)),
        trait("paranoid", "Paranoid", "Paranoïa utile", .trapSense(35), .stat(.evasion, 2)),
        trait("leatherneck", "Thick-skinned", "Cuir épais", .stat(.armor, 14)),
        trait("skeptic", "Skeptic", "Scepticisme", .stat(.ward, 14)),
        trait("thirsty", "Thirsty", "Grande soif", .flaskPower(15)),
        trait("medic", "Field medic", "Notions de secourisme", .recovery(3)),
        trait("bitter", "Bitter", "Rancune tenace", .desperate(.damage, 16)),
        trait("giantSlayer", "Giant slayer", "Tueur de géants", .versus(.elites, 10)),
        trait("finisher", "Finisher", "Goût du travail fini", .versus(.wounded, 14)),
        trait("openers", "Good opener", "Bon départ", .versus(.healthy, 14)),
        trait("ratcatcher", "Ratcatcher", "Passé de dératiseur", .versus(.family(.vermin), 25), .versus(.family(.beast), 15)),
        trait("gravedigger", "Gravedigger", "Passé de fossoyeur", .versus(.family(.undead), 22), .versus(.family(.spirit), 22)),
        trait("exmonk", "Lapsed believer", "Foi vacillante", .versus(.family(.demon), 25)),
        trait("tinkerer", "Tinkerer", "Bricolage", .versus(.family(.construct), 28)),
        trait("gardener", "Gardener", "Main verte", .versus(.family(.plant), 28)),
        trait("spiteful", "Spiteful", "Caractère épineux", .stat(.thorns, 12)),
        trait("breather", "Deep breather", "Grand souffle", .stat(.regen, 1.2)),
    ]

    private static let precious: [Trait] = [
        trait("prodigy", "Prodigy", "Prodige", .stat(.insight, 15), .stat(.power, 6), precious: true),
        trait("unkillable", "Unkillable", "Dur à tuer", .secondWind(25), precious: true),
        trait("leader", "Born leader", "Âme de chef", .aura(.damage, 4), precious: true),
        trait("protector", "Protector", "Âme protectrice", .aura(.toughness, 3), precious: true),
        trait("vampiric", "Cold blood", "Sang froid", .stat(.leech, 5), precious: true),
        trait("mastermind", "Mastermind", "Esprit tactique", .skillHaste(.ultimate, 14), precious: true),
        trait("fated", "Fated", "Promesse du destin", .stat(.luck, 16), .stat(.crit, 4), precious: true),
        trait("colossus", "Colossus", "Colosse", .stat(.health, 14), .stat(.armor, 12), precious: true),
        trait("dragonslayer", "Dragonslayer", "Tueur de dragons", .versus(.family(.dragon), 45), .versus(.bosses, 10), precious: true),
        trait("lanternKeeper", "Lantern keeper", "Gardien de lanterne", .aura(.regen, 0.8), .recovery(4), precious: true),
    ]
}

/// What other guilds call themselves.
enum RivalNames {
    private static let guildHeads: [Phrase] = [
        Phrase("The Gilded", "Les Dorés"), Phrase("The Broken", "Les Brisés"), Phrase("The Crimson", "Les Écarlates"), Phrase("The Silent", "Les Silencieux"),
        Phrase("The Hungry", "Les Affamés"), Phrase("The Honest", "Les Honnêtes"), Phrase("The Seventh", "Les Septièmes"), Phrase("The Pale", "Les Pâles"),
    ]
    private static let guildTails: [Phrase] = [
        Phrase("Spades", "de la Pelle"), Phrase("Lanterns", "de la Lanterne"), Phrase("Foxes", "du Renard"), Phrase("Keys", "de la Clé"),
        Phrase("Anchors", "de l'Ancre"), Phrase("Wolves", "du Loup"), Phrase("Bells", "de la Cloche"), Phrase("Ravens", "du Corbeau"),
    ]

    /// A rival guild's name.
    static func guild(_ index: Int) -> String {
        let head = guildHeads[abs(index) % guildHeads.count], tail = guildTails[abs(index) / guildHeads.count % guildTails.count]
        return tr("\(head.en) \(tail.en)", "\(head.fr) \(tail.fr)")
    }

    static let count = guildHeads.count * guildTails.count
}
