import AppKit
import HeroRules
import SwiftUI

/// Screens drawn before they are built, for the owner to judge: pictures only, never in the app.
/// `HeroTokenBar --mockups <folder> <save.json> [en]`
@MainActor
enum Mockups {
    static func run(_ arguments: [String]) {
        _ = Resources.fonts
        let folder = URL(fileURLWithPath: arguments.first ?? "mockups", isDirectory: true)
        Lang.current = arguments.dropFirst(2).first == "en" ? .en : .fr
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSApplication.shared.setActivationPolicy(.prohibited)
        let store = AccountStore(file: nil)
        if let file = arguments.dropFirst().first, let data = FileManager.default.contents(atPath: file), let save = try? SaveFile.decode(data) { store.load(save) }
        let stage = StageModel()
        stage.isMoving = true
        let sample = Sample(store.account)
        func shoot(_ name: String, _ view: some View) {
            Shots.shoot(name, view.environment(Navigator()).environment(store).environment(\.colorScheme, .dark), folder)
        }
        shoot("0-kit", KitSheet(store: store))
        shoot("1-home", CleanHome(store: store, stage: stage, sample: sample))
        shoot("2-heroes", CleanHeroes(store: store, sample: sample))
        shoot("3-places", CleanPlaces(store: store, sample: sample))
    }
}

/// What the mockups tell: the account's own heroes, and example figures where the rules do not say it yet.
struct Sample {
    let team: [Hero]
    let focus: [Hero]
    let others: [Hero]
    let counter: Hero?
    let highlight: Hero?
    let next: StageID
    let place: String

    var wall: String { next.label }
    var farmed: String { "\(next.chapter)-\(max(1, next.stage - 1))" }

    init(_ account: Account) {
        team = account.team(.campaign(.first))
        let owned = account.heroes.sorted { ($0.data.rarity, $0.stars, $0.level) > ($1.data.rarity, $1.stars, $1.level) }
        let inTeam = Set(team.map(\.id))
        counter = owned.first { !inTeam.contains($0.id) && $0.data.rarity >= .rare }
        focus = Array(team.prefix(2))
        let shown = Set(focus.map(\.id))
        others = owned.filter { !shown.contains($0.id) }
        highlight = team.dropFirst(2).first ?? team.first
        next = account.frontier
        place = Campaign.place(next).name.text
    }
}

// MARK: The kit: Tokedex's, a little richer. System type, rounded figures, soft cards, one blue.

enum Clean {
    static let ground = Color(hex: 0x141416)
    static let action = Color(.sRGB, red: 0.27, green: 0.52, blue: 0.98)
    static let better = Color(hex: 0x5AA9FF)
    static let worse = Color(hex: 0xFF9A3C)
    static let radius: CGFloat = 14

    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    static func figure(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded).monospacedDigit() }
    static let caps = Font.system(size: 10.5, weight: .semibold, design: .rounded)
    static let body = Font.system(size: 13, weight: .medium)
    static let small = Font.system(size: 11.5)

    static func rarity(_ rarity: Rarity) -> Color {
        switch rarity {
        case .common: Color(hex: 0x9AA0AE)
        case .uncommon: Color(hex: 0x4CC38A)
        case .rare: Color(hex: 0x4C9DFF)
        case .epic: Color(hex: 0xA06BFF)
        case .legendary: Color(hex: 0xF5B83D)
        case .mythic: Color(hex: 0xFF6FA8)
        }
    }
}

extension View {
    /// A soft card: a faint fill and a hairline, as in Tokedex.
    func cleanCard(padding: CGFloat = 12) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Clean.radius, style: .continuous).fill(Color.white.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: Clean.radius, style: .continuous).strokeBorder(Color.white.opacity(0.08)))
    }

    /// A card washed with a color, strongest at the top left.
    func tinted(_ color: Color, padding: CGFloat = 12) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                let shape = RoundedRectangle(cornerRadius: Clean.radius + 2, style: .continuous)
                shape.fill(LinearGradient(colors: [color.opacity(0.26), color.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(shape.strokeBorder(color.opacity(0.35)))
            }
    }
}

/// A small caps title over a block, as Tokedex writes them.
struct CleanSection: View {
    let text: String
    var trailing: String?
    var body: some View {
        HStack {
            Text(text.uppercased()).font(Clean.caps).kerning(0.6).foregroundStyle(.secondary)
            Spacer()
            if let trailing { Text(trailing).font(Clean.small).foregroundStyle(.tertiary) }
        }
    }
}

/// The tabs, on top as in Tokedex.
struct CleanTabs: View {
    let active: Int
    var badges: [Int: Int] = [:]

    struct Way { let symbol: String; let word: String }
    var ways: [Way] {
        [Way(symbol: "house.fill", word: tr("Home", "Accueil")), Way(symbol: "person.2.fill", word: tr("Heroes", "Héros")), Way(symbol: "map.fill", word: tr("Places", "Lieux")),
         Way(symbol: "sparkles", word: tr("Summon", "Invoquer")), Way(symbol: "building.columns.fill", word: tr("Citadel", "Citadelle"))]
    }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<5, id: \.self) { k in way(k) }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color.white.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(Color.white.opacity(0.08)))
    }

    private func way(_ k: Int) -> some View {
        let isOn = k == active
        return VStack(spacing: 3) {
            Image(systemName: ways[k].symbol).font(.system(size: 14, weight: .semibold))
                .overlay(alignment: .topTrailing) {
                    if let n = badges[k] {
                        Text("\(n)").font(.system(size: 9, weight: .bold, design: .rounded)).foregroundStyle(.white).frame(minWidth: 14, minHeight: 14).background(Clean.action, in: Capsule()).offset(x: 10, y: -6)
                    }
                }
            Text(ways[k].word).font(.system(size: 10.5, weight: .medium))
        }
        .foregroundStyle(isOn ? Clean.action : Color.secondary)
        .frame(maxWidth: .infinity).frame(height: 44)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(isOn ? Clean.action.opacity(0.15) : Color.clear))
    }
}

/// A hero card: the sprite on its rarity's wash, level and stars, the name under.
struct CleanHeroCard: View {
    let hero: Hero
    var width: CGFloat = 92
    var badge: String?
    var showsName = true

    var body: some View {
        let data = hero.data, color = Clean.rarity(data.rarity), shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        VStack(spacing: 5) {
            ZStack(alignment: .bottom) {
                shape.fill(LinearGradient(colors: [color.opacity(0.30), color.opacity(0.06)], startPoint: .top, endPoint: .bottom))
                RadialGradient(colors: [color.opacity(0.35), .clear], center: .center, startRadius: 2, endRadius: width * 0.5).offset(y: -width * 0.1)
                Face(kind: hero.kind, size: width * 0.9).padding(.bottom, 16)
                HStack(spacing: 0) {
                    Text("\(hero.level)").font(Clean.figure(12)).foregroundStyle(.white)
                    Spacer()
                    HStack(spacing: 0.5) { ForEach(0..<hero.stars, id: \.self) { _ in Image(systemName: "star.fill").font(.system(size: 7)) } }.foregroundStyle(Color(hex: 0xFFD66B))
                }
                .padding(.horizontal, 7).padding(.bottom, 5)
            }
            .frame(width: width, height: width * 1.12)
            .clipShape(shape)
            .overlay(shape.strokeBorder(color.opacity(0.55), lineWidth: 1))
            .overlay(alignment: .topLeading) {
                Image(systemName: data.affinity.symbol).font(.system(size: 9, weight: .bold)).foregroundStyle(data.affinity.color).frame(width: 18, height: 18)
                    .background(.black.opacity(0.35), in: Circle()).padding(5)
            }
            .overlay(alignment: .topTrailing) {
                if let badge { Text(badge).font(.system(size: 10, weight: .bold, design: .rounded)).foregroundStyle(.white).padding(.horizontal, 6).frame(height: 18).background(Clean.action, in: Capsule()).padding(5) }
            }
            if showsName { Text(data.name.text).font(.system(size: 11.5, weight: .medium)).foregroundStyle(.primary).lineLimit(1).frame(width: width) }
        }
    }
}

// MARK: 1. Home

struct CleanHome: View {
    let store: AccountStore
    let stage: StageModel
    let sample: Sample

    var body: some View {
        VStack(spacing: 8) {
            CleanTabs(active: 0, badges: [3: 6])
            // Tokens first, kept low.
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 0) {
                    CleanSection(text: tr("Tokens today", "Tokens du jour"))
                    Text("37,9M").font(Clean.figure(30))
                }
                Spacer()
                mini("187M", tr("week", "semaine"))
                mini("523M", tr("month", "mois")).padding(.leading, 14)
            }
            .cleanCard(padding: 12)
            // The expedition: the team where it is, the chapter's path.
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Circle().fill(Clean.worse).frame(width: 7, height: 7)
                    Text(tr("HELD AT \(sample.wall)", "BLOQUÉE EN \(sample.wall)")).font(Clean.caps).kerning(0.6).foregroundStyle(Clean.worse)
                    Spacer()
                    Text(tr("Chapter \(sample.next.chapter) · hard", "Chapitre \(sample.next.chapter) · difficile")).font(Clean.small).foregroundStyle(.secondary)
                }
                StageView(store: store, model: stage, frozen: Date()).frame(width: 392, height: 150).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                HStack(spacing: 4) {
                    ForEach(1...Campaign.stages, id: \.self) { s in
                        Capsule().fill(s < sample.next.stage ? Clean.action : s == sample.next.stage ? Clean.worse : Color.white.opacity(0.12)).frame(height: 5)
                    }
                }
                HStack {
                    Text(sample.place).font(Clean.title(15))
                    Spacer()
                    Text(tr("replays \(sample.farmed) meanwhile", "rejoue \(sample.farmed) en attendant")).font(Clean.small).foregroundStyle(.secondary)
                }
            }
            .tinted(Color(hex: 0x7B5CFF), padding: 12)
            // While you worked.
            VStack(alignment: .leading, spacing: 8) {
                CleanSection(text: tr("While you worked", "Pendant que tu codais"), trailing: "2 h 14")
                if let star = sample.highlight {
                    HStack(spacing: 8) {
                        Face(kind: star.kind, size: 26).frame(width: 26, height: 26)
                        Text(tr("\(star.data.name.text) reached level 50", "\(star.data.name.text) passe niveau 50")).font(Clean.body)
                        Spacer()
                    }
                }
                HStack(spacing: 6) {
                    tile(tr("Battles", "Combats"), "14", "figure.fencing", nil)
                    tile(tr("Stages", "Étapes"), "+2", "flag.fill", Clean.better)
                    tile(tr("Gold", "Or"), "+38K", "circle.circle.fill", Clean.better)
                    tile(tr("Levels", "Niveaux"), "+3", "arrow.up", Clean.better)
                }
            }
            .cleanCard(padding: 12)
            // For you.
            VStack(alignment: .leading, spacing: 8) {
                CleanSection(text: tr("For you", "Pour toi"))
                if let counter = sample.counter {
                    HStack(spacing: 10) {
                        Face(kind: counter.kind, size: 36).frame(width: 36, height: 36).background(Clean.rarity(counter.data.rarity).opacity(0.2), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(tr("\(counter.data.name.text) can pass \(sample.wall)", "\(counter.data.name.text) peut passer \(sample.wall)")).font(.system(size: 13, weight: .semibold))
                            Text(tr("The guardian heals · tried: 3 wins of 3", "Le gardien se soigne · essai : 3 sur 3")).font(Clean.small).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 4)
                        Text(tr("Take", "Prendre")).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(.white).padding(.horizontal, 12).frame(height: 26).background(Clean.action, in: Capsule())
                    }
                }
                Divider().opacity(0.5)
                HStack(spacing: 10) {
                    Image(systemName: "sparkles").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color(hex: 0xA06BFF)).frame(width: 36, height: 36).background(Color(hex: 0xA06BFF).opacity(0.15), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(tr("6 shards to open", "6 éclats à ouvrir")).font(.system(size: 13, weight: .semibold))
                        Text(tr("3 ancient · 2 quartz · 1 sacred", "3 anciens · 2 quartz · 1 sacré")).font(Clean.small).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary)
                }
            }
            .cleanCard(padding: 12)
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(width: 440, height: 720)
        .background(Clean.ground)
    }

    private func mini(_ value: String, _ label: String) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(value).font(Clean.figure(17))
            Text(label).font(Clean.small).foregroundStyle(.secondary)
        }
    }

    private func tile(_ label: String, _ value: String, _ symbol: String, _ color: Color?) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 10, weight: .semibold)).foregroundStyle(color ?? Color.secondary)
                Text(label.uppercased()).font(Clean.caps).foregroundStyle(.secondary)
            }
            Text(value).font(Clean.figure(18)).foregroundStyle(color ?? Color.primary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.05)))
    }
}

// MARK: 2. Heroes

struct CleanHeroes: View {
    let store: AccountStore
    let sample: Sample

    var body: some View {
        VStack(spacing: 10) {
            CleanTabs(active: 1, badges: [3: 6])
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 10) {
                        CleanSection(text: tr("Built first", "Construits en premier"), trailing: tr("they get everything first", "ils passent avant tout"))
                        ForEach(Array(sample.focus.enumerated()), id: \.offset) { k, hero in focusRow(hero, first: k == 0) }
                        HStack(spacing: 8) {
                            Image(systemName: "plus.circle.fill").foregroundStyle(Clean.action)
                            Text(tr("Choose a third hero", "Choisir un troisième héros")).font(.system(size: 12.5, weight: .medium)).foregroundStyle(Clean.action)
                        }
                    }
                    .cleanCard(padding: 12)
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            CleanSection(text: tr("Your \(store.account.heroes.count) heroes", "Tes \(store.account.heroes.count) héros"))
                            Spacer()
                            Text(tr("119 of 693 met", "119 sur 693 rencontrés")).font(Clean.small).foregroundStyle(.tertiary)
                        }
                        HStack(spacing: 6) {
                            chip(tr("All", "Tous"), on: true)
                            ForEach(Affinity.allCases, id: \.self) { a in
                                Image(systemName: a.symbol).font(.system(size: 11, weight: .bold)).foregroundStyle(a.color).frame(width: 30, height: 24).background(Color.white.opacity(0.06), in: Capsule())
                            }
                            Spacer()
                            chip(tr("Rarity ↓", "Rareté ↓"), on: false)
                        }
                        LazyVGrid(columns: Array(repeating: GridItem(.fixed(86), spacing: 8), count: 4), spacing: 10) {
                            ForEach(sample.others.prefix(12), id: \.id) { hero in
                                CleanHeroCard(hero: hero, width: 86, badge: hero.id == sample.counter?.id ? sample.wall : nil)
                            }
                        }
                    }
                    .cleanCard(padding: 12)
                }
            }
            .scrollIndicators(.never)
        }
        .padding(12)
        .frame(width: 440, height: 720)
        .background(Clean.ground)
    }

    private func focusRow(_ hero: Hero, first: Bool) -> some View {
        HStack(spacing: 12) {
            CleanHeroCard(hero: hero, width: 64, showsName: false)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(hero.data.name.text).font(Clean.title(15))
                    Text(first ? tr("Fast opener", "Ouvreur rapide") : tr("Debuffer", "Affaiblisseur")).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(Clean.action)
                        .padding(.horizontal, 6).frame(height: 18).background(Clean.action.opacity(0.15), in: Capsule())
                }
                bar(first ? tr("6th star", "6e étoile") : tr("Level 50", "Niveau 50"), first ? tr("~2 days", "~2 jours") : "~5 h", first ? 0.94 : 0.8)
                bar(first ? tr("Speed", "Vitesse") : tr("Accuracy", "Précision"), first ? "176 / 190" : "88 / 120", first ? 0.92 : 0.73)
            }
        }
    }

    private func bar(_ label: String, _ value: String, _ share: Double) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label).font(Clean.small).foregroundStyle(.secondary)
                Spacer()
                Text(value).font(.system(size: 11.5, weight: .semibold, design: .rounded)).monospacedDigit()
            }
            GeometryReader { g in
                ZStack(alignment: .leading) { Capsule().fill(Color.white.opacity(0.1)); Capsule().fill(Clean.action).frame(width: g.size.width * share) }
            }
            .frame(height: 5)
        }
    }

    private func chip(_ text: String, on: Bool) -> some View {
        Text(text).font(.system(size: 11, weight: .semibold)).foregroundStyle(on ? Color.white : Color.secondary).padding(.horizontal, 10).frame(height: 24)
            .background(on ? Clean.action : Color.white.opacity(0.06), in: Capsule())
    }
}

// MARK: 3. Places

struct CleanPlaces: View {
    let store: AccountStore
    let sample: Sample

    enum State { case climbing, replaying, held, waiting }

    var body: some View {
        VStack(spacing: 10) {
            CleanTabs(active: 2, badges: [3: 6])
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    CleanSection(text: tr("This week's goal", "Objectif de la semaine"))
                    Text(tr("Gear", "Équipement")).font(Clean.title(17))
                }
                Spacer()
                HStack(spacing: 4) {
                    goal(tr("Growth", "Progrès"), on: false)
                    goal(tr("Gear", "Équipement"), on: true)
                    goal(tr("Potions", "Potions"), on: false)
                }
            }
            .cleanCard(padding: 12)
            VStack(spacing: 8) {
                place("place/\(Place.of(chapter: sample.next.number).rawValue)", tr("Campaign", "Campagne"), sample.wall, .held, tr("held for 3 h · the guardian heals", "bloquée depuis 3 h · le gardien se soigne"))
                place("place/drowned", tr("Wyrm's Lair", "L'Antre du Wyrm"), tr("Stage 11", "Étape 11"), .climbing, tr("stage 10 won 2 h ago", "étape 10 gagnée il y a 2 h"))
                place("place/forge", tr("Keeps", "Sanctuaires"), tr("Stage 13", "Étape 13"), .replaying, tr("potions for void heroes", "des potions pour le néant"))
                place("place/abyss", tr("The Colossus", "Le Colosse"), tr("Chest 4/6", "Coffre 4/6"), .waiting, tr("next key in 3 h", "prochaine clé dans 3 h"))
                place("place/catacombs", tr("The Spire", "La Flèche"), tr("Floor 39", "Étage 39"), .climbing, tr("floor 40's boss in ~1 day", "boss de l'étage 40 dans ~1 j"))
                place("place/silk", tr("Trials", "Épreuves"), "9/13", .replaying, tr("the Wanderers lack 2 heroes", "les Errants manquent de 2 héros"))
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(width: 440, height: 720)
        .background(Clean.ground)
    }

    private func goal(_ text: String, on: Bool) -> some View {
        Text(text).font(.system(size: 11, weight: .semibold)).foregroundStyle(on ? Color.white : Color.secondary).fixedSize()
            .padding(.horizontal, 9).frame(height: 24).background(on ? Clean.action : Color.white.opacity(0.06), in: Capsule())
    }

    private func place(_ scene: String, _ name: String, _ value: String, _ state: State, _ line: String) -> some View {
        let (symbol, color): (String, Color) = switch state {
        case .climbing: ("arrow.up.right", Clean.better)
        case .replaying: ("arrow.triangle.2.circlepath", Color.secondary)
        case .held: ("exclamationmark.circle.fill", Clean.worse)
        case .waiting: ("hourglass", Color.secondary)
        }
        return HStack(spacing: 12) {
            Scene(scene).frame(width: 64, height: 48).clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(.system(size: 14, weight: .semibold))
                HStack(spacing: 4) {
                    Image(systemName: symbol).font(.system(size: 10, weight: .bold)).foregroundStyle(color)
                    Text(line).font(Clean.small).foregroundStyle(state == .held ? Clean.worse : Color.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            Text(value).font(Clean.figure(16))
            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
        }
        .cleanCard(padding: 9)
    }
}

// MARK: 0. The kit, every part at every size it is used, with the hard cases: to look at closely before any screen.

struct KitSheet: View {
    let store: AccountStore

    var body: some View {
        let heroes = KitSheet.cases(store.account)
        VStack(alignment: .leading, spacing: 12) {
            KitTabs(badges: [.summon: 6, .heroes: 120])
            ForEach([56, 64, 72, 86], id: \.self) { (w: Int) in
                HStack(alignment: .top, spacing: 8) {
                    ForEach(Array(heroes.prefix(w <= 64 ? 6 : w == 72 ? 5 : 4).enumerated()), id: \.offset) { k, hero in
                        HeroCard(hero: hero, width: CGFloat(w), badge: k == 1 ? "9-3" : nil, isSelected: k == 2, isUnknown: k == 3 && w == 86)
                    }
                }
            }
            HStack(spacing: 6) {
                KitTile(label: tr("Battles", "Combats"), value: "1 214", symbol: "figure.fencing")
                KitTile(label: tr("Stages", "Étapes"), value: "+12", symbol: "flag.fill", tone: Kit.better)
                KitTile(label: tr("Gold", "Or"), value: "+1,24M", symbol: "circle.circle.fill", tone: Kit.better)
                KitTile(label: tr("Losses", "Défaites"), value: "-3", symbol: "xmark", tone: Kit.worse)
            }
            VStack(spacing: 8) {
                KitRow(title: tr("Makantor Warbeast can pass 12-7 on brutal at last", "Bête de guerre makantor peut enfin passer 12-7 en brutal"),
                       detail: tr("The guardian heals a third of its life each turn · tried: 3 wins of 3", "Le gardien se soigne d'un tiers de sa vie à chaque tour · essai : 3 sur 3")) {
                    KitIcon(symbol: "shield.lefthalf.filled", color: Kit.worse)
                } trail: { Button(tr("Take", "Prendre")) {}.buttonStyle(.kit) }
                KitRow(title: tr("6 shards to open", "6 éclats à ouvrir"), detail: tr("3 ancient · 2 quartz · 1 sacred", "3 anciens · 2 quartz · 1 sacré")) {
                    KitIcon(symbol: "sparkles", color: Kit.rarity(.epic))
                } trail: { Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary) }
            }
            .kitCard()
            HStack(spacing: 6) {
                KitChip(text: tr("All", "Tous"), isOn: true)
                KitChip(text: tr("Growth", "Progrès"))
                KitChip(text: tr("Gear", "Équipement"))
                Button(tr("Choose", "Choisir")) {}.buttonStyle(.kitQuiet)
                Button(tr("Take", "Prendre")) {}.buttonStyle(.kit)
            }
            KitBar(share: 0.62)
        }
        .padding(12)
        .frame(width: 440, height: 720, alignment: .top)
        .background(Kit.ground)
    }

    /// Hard cases: the longest name, six stars, each rarity, a level of three digits is impossible but two always.
    static func cases(_ account: Account) -> [Hero] {
        let longest = Roster.all.max { $0.name.text.count < $1.name.text.count }!
        var out = [Hero(id: "long", kind: longest.id, stars: 6, level: 60, joined: Date())]
        for rarity in Rarity.allCases.reversed() {
            if let data = Roster.of(rarity).first { out.append(Hero(id: "r\(rarity.rawValue)", kind: data.id, stars: min(6, rarity.rawValue + 1), level: 10 + rarity.rawValue * 9, joined: Date())) }
        }
        return out
    }
}
