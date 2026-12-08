import SwiftUI

/// Everything there is to find, what is already found first.
struct CollectionPage: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator

    var body: some View {
        @Bindable var navigator = navigator
        PageFrame(title: tr("Collection", "Collection"), scene: "book", hasBack: false, purpose: tr("Everything you have found, and all that is left to discover.", "Tout ce que tu as trouvé, et tout ce qu'il reste à découvrir.")) {
            Choice(options: [(Navigator.CollectionPart.heroes, tr("Heroes", "Héros")), (.bestiary, tr("Creatures", "Créatures")), (.relics, tr("Relics", "Reliques")), (.feats, tr("Deeds", "Exploits"))], selection: $navigator.collectionPart)
            switch navigator.collectionPart {
            case .heroes: GalleryPart(store: store)
            case .bestiary: BookPart(store: store)
            case .relics: RelicBookPart(store: store)
            case .feats: FeatsPart(store: store)
            }
        }
    }
}

/// How much of a set is found.
struct FoundGauge: View {
    let found: Int
    let all: Int
    let noun: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 5) { Text("\(found)").font(Letters.figure(24)); Text(tr("\(noun) out of \(all)", "\(noun) sur \(all)")).foregroundStyle(Ink.ash) }
            Gauge(value: Double(found) / Double(max(1, all)), height: 5)
        }
    }
}

/// The player's heroes in full light, then everyone else as black shapes.
struct GalleryPart: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator

    private let grid = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        let mine = store.guild.heroes.sorted { ($0.rarity, $0.stars, $0.level, $0.id) > ($1.rarity, $1.stars, $1.level, $1.id) }, known = Set(mine.map(\.cast))
        FoundGauge(found: mine.count, all: Cast.all.count, noun: tr("heroes", "héros"))
        Heading(tr("My heroes", "Mes héros"))
        LazyVGrid(columns: grid, spacing: 8) {
            ForEach(mine) { hero in Button { navigator.heroPart = .summary; navigator.open(.hero(hero.cast)) } label: { HeroCard(figure: hero.figure, hero: hero) }.buttonStyle(.block) }
        }
        Heading(tr("Still to discover", "Encore à découvrir")) { Text("\(Cast.all.count - known.count)").font(Letters.display).foregroundStyle(Ink.ash) }.padding(.top, 8)
        Text(tr("Summon heroes to find out who they are. Tap a shape to see how to get it.", "Invoque des héros pour découvrir qui ils sont. Touche une silhouette pour savoir comment l'obtenir.")).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
        ForEach(Cast.rarities.reversed(), id: \.self) { rarity in
            let hidden = Cast.of(rarity).filter { !known.contains($0.id) }
            if !hidden.isEmpty {
                HStack(spacing: 8) { Text(rarity.name.text).font(Letters.display).foregroundStyle(rarity.color); Stars(rarity: rarity, size: 8); Spacer(); Text("\(hidden.count)").font(Letters.display).foregroundStyle(Ink.ash) }
                LazyVGrid(columns: grid, spacing: 8) { ForEach(hidden) { figure in Button { navigator.open(.hero(figure.id)) } label: { HeroCard(figure: figure, isUnknown: true) }.buttonStyle(.block) } }
            }
        }
    }
}

/// The bestiary: a painted place, a page. Those already visited first.
struct BookPart: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let tally = store.guild.tally, seen = Biome.allCases.filter { Bestiary.progress(.met, of: $0, in: tally) > 0 }
        FoundGauge(found: tally.kills.count, all: Monster.all.count, noun: tr("creatures", "créatures"))
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(tr("Each place is a page with goals. A goal reached gives a reward, and \(Numbers.signedPercent(Bestiary.lore)) damage to your team forever", "Chaque lieu est une page, avec des objectifs. Un objectif atteint donne une récompense, et \(Numbers.signedPercent(Bestiary.lore)) de dégâts à ton équipe pour toujours") + (tally.pages.isEmpty ? "." : tr(" (\(Numbers.signedPercent(Double(tally.pages.count) * Bestiary.lore)) so far).", " (\(Numbers.signedPercent(Double(tally.pages.count) * Bestiary.lore)) pour l'instant).")))
                .foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
            InfoButton(.creatures)
        }
        ForEach(seen, id: \.self) { cover($0, tally) }
        if seen.count < Biome.allCases.count {
            HStack(spacing: 10) { Image(systemName: "lock.fill").foregroundStyle(Ink.dust); Text(tr("\(Biome.allCases.count - seen.count) more places, further down.", "Encore \(Biome.allCases.count - seen.count) lieux, plus bas.")).foregroundStyle(Ink.ash) }.slab()
        }
    }

    private func cover(_ biome: Biome, _ tally: Tally) -> some View {
        let creatures = Bestiary.creatures(of: biome), next = Bestiary.Goal.allCases.first { !tally.pages.contains(Bestiary.key(biome, $0)) }
        return Button { navigator.open(.bestiary(biome)) } label: {
            ZStack(alignment: .bottomLeading) {
                Scene(biome.scene)
                LinearGradient(colors: [.black.opacity(0.85), .black.opacity(0.2)], startPoint: .leading, endPoint: .trailing)
                VStack(alignment: .leading, spacing: 4) {
                    Text(biome.name.text).font(Letters.title(19))
                    if let next {
                        let have = Bestiary.progress(next, of: biome, in: tally)
                        Text(tr("\(next.name.en): \(have) of \(creatures.count)", "\(next.name.fr) : \(have) sur \(creatures.count)")).font(Letters.figure(14))
                        HStack(spacing: 6) { Gauge(value: Double(have) / Double(creatures.count), height: 4).frame(width: 120); Text(tr("Reward: ", "À gagner : ") + BestiaryPage.reward(next)).font(Letters.figure(13)).foregroundStyle(Ink.lantern) }
                    } else { Text(tr("Page complete", "Page complète")).font(Letters.display).foregroundStyle(Ink.lantern) }
                }
                .padding(12)
                if let face = creatures.last(where: { tally.kills[$0.id] != nil }) { Pixels(face.art, size: 74).scaleEffect(x: -1).frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 10) }
            }
            .frame(height: 86).clipShape(Block(radius: 16)).contentShape(Rectangle())
        }
        .buttonStyle(.block)
    }
}

/// Every relic of the game: found, or a shape.
struct RelicBookPart: View {
    let store: GameStore
    @State private var chosen: String?

    var body: some View {
        let guild = store.guild, owned = Relic.all.filter { guild.relics[$0.id] != nil }, hidden = Relic.all.filter { guild.relics[$0.id] == nil }, grid = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
        FoundGauge(found: owned.count, all: Relic.all.count, noun: tr("relics", "reliques"))
        if !owned.isEmpty {
            Heading(tr("Found", "Trouvées"))
            LazyVGrid(columns: grid, alignment: .leading, spacing: 6) { ForEach(owned) { relic in Button { chosen = relic.id } label: { RelicTile(relic: relic, owned: guild.relics[relic.id], isCarried: chosen == relic.id, size: 52) }.buttonStyle(.block).help(relic.name.text) } }
            if let relic = chosen.flatMap({ Relic.byID[$0] }), let have = guild.relics[relic.id] {
                VStack(alignment: .leading, spacing: 5) {
                    HStack { Text(relic.name.text).font(Letters.title(18)); Spacer(); Text(tr("Rank \(have.rank)", "Rang \(have.rank)")).font(Letters.display).foregroundStyle(Ink.gold) }
                    ForEach(Array(relic.perks(rank: have.rank).enumerated()), id: \.offset) { PerkLine(perk: $1) }
                    Text("\"\(relic.lore.text)\"").font(Letters.title(14)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                    let need = Relic.copies(from: have.rank) - have.copies
                    Text(tr("Find it \(need) more time\(need > 1 ? "s" : "") for the next rank.", "Trouve-la encore \(need) fois pour le rang suivant.")).font(.system(size: 12)).foregroundStyle(Ink.ash)
                }
                .slab(padding: 14)
            }
        }
        Heading(tr("Still to discover", "Encore à découvrir")) { Text("\(hidden.count)").font(Letters.display).foregroundStyle(Ink.ash) }
        Text(tr("Every new boss offers three relics: you keep one.", "Chaque nouveau boss propose trois reliques : tu en gardes une.")).foregroundStyle(Ink.ash)
        LazyVGrid(columns: grid, alignment: .leading, spacing: 6) { ForEach(hidden) { RelicTile(relic: $0, owned: nil, size: 52) } }
    }
}

/// A place and those who live in it.
struct BestiaryPage: View {
    let store: GameStore
    let biome: Biome
    @Environment(Navigator.self) private var navigator

    private var tally: Tally { store.guild.tally }

    var body: some View {
        let creatures = Bestiary.creatures(of: biome), isKnown = Bestiary.progress(.met, of: biome, in: tally) > 0
        PageFrame(title: isKnown ? biome.name.text : tr("Unknown depths", "Profondeurs inconnues"), scene: biome.scene, topic: .creatures) {
            HStack(alignment: .center, spacing: 10) {
                Text(tr("Missing some? Hunt here: \(Hunt.length) rooms of this place, with rare creatures three times as often.", "Il t'en manque ? Chasse ici : \(Hunt.length) salles de ce lieu, avec des créatures rares trois fois plus souvent.")).foregroundStyle(Ink.bone.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
                Spacer()
                if isKnown {
                    Button(store.guild.hunt?.biome == biome ? tr("Under way", "En cours") : tr("Hunt here", "Chasser ici")) { store.hunt(biome); navigator.go(.descent) }
                        .buttonStyle(.stone(.main)).disabled(store.guild.hunt != nil || store.guild.rift.run != nil)
                        .fixedSize()
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) { ForEach(creatures) { tile($0) } }
            VStack(alignment: .leading, spacing: 13) {
                Heading(tr("Goals of this page", "Objectifs de cette page"))
                ForEach(Bestiary.Goal.allCases, id: \.self) { goal in
                    let done = tally.pages.contains(Bestiary.key(biome, goal)), progress = Bestiary.progress(goal, of: biome, in: tally)
                    VStack(spacing: 4) {
                        HStack(spacing: 7) {
                            Image(systemName: done ? "seal.fill" : "seal").font(.system(size: 12)).foregroundStyle(done ? Ink.lantern : Ink.dust)
                            VStack(alignment: .leading, spacing: 1) { Text(goal.name.text).font(Letters.display); Text(BestiaryPage.meaning(goal)).font(.system(size: 11.5)).foregroundStyle(Ink.ash); Text(tr("Reward: ", "À gagner : ") + BestiaryPage.reward(goal)).font(Letters.figure(13)).foregroundStyle(Ink.lantern) }
                            Spacer()
                            Text("\(progress) / \(creatures.count)").font(Letters.display).foregroundStyle(Ink.ash)
                        }
                        Gauge(value: Double(progress) / Double(creatures.count), height: 4)
                    }
                }
            }
            .slab(padding: 14)
        }
    }

    static func meaning(_ goal: Bestiary.Goal) -> String {
        switch goal {
        case .met: tr("Beat each creature once", "Battre chaque créature une fois")
        case .studied: tr("Beat each one 10 times, bosses once", "Battre chacune 10 fois, les boss une fois")
        case .mastered: tr("Beat each one 250 times, bosses 8 times", "Battre chacune 250 fois, les boss 8 fois")
        case .strange: tr("Beat a variant of each one", "Battre une variante de chacune")
        case .gilded: tr("Beat each one gilded or prismatic", "Battre chacune dorée ou prismatique")
        }
    }

    static func reward(_ goal: Bestiary.Goal) -> String {
        switch goal {
        case .met: tr("one flame", "une flamme")
        case .studied: tr("40 crests", "40 écussons")
        case .mastered: tr("one silver flame", "une flamme d'argent")
        case .strange: tr("golden flame and a relic", "flamme d'or et une relique")
        case .gilded: tr("golden flame and 500 crests", "flamme d'or et 500 écussons")
        }
    }

    private func tile(_ monster: Monster) -> some View {
        let kills = tally.kills[monster.id] ?? 0, isKnown = kills > 0
        let tint = monster.isBoss ? Ink.coal : monster.rarity.color
        return Button { if isKnown { navigator.open(.creature(monster.id)) } } label: {
            VStack(spacing: 3) {
                Pixels(monster.art, size: 76).sheen(isKnown ? .plain : .shadow).scaleEffect(x: -1).opacity(isKnown ? 1 : 0.55)
                Text(isKnown ? monster.name.text : "???").font(Letters.figure(13)).foregroundStyle(isKnown ? Ink.bone : Ink.dust).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8).frame(height: 30)
                Text(isKnown ? tr("beaten ×\(Numbers.short(kills))", "battu ×\(Numbers.short(kills))") : " ").font(Letters.figure(12)).foregroundStyle(Ink.ash)
            }
            .padding(.vertical, 7).padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            .background(LinearGradient(colors: [tint.opacity(monster.rarity >= .rare || monster.isBoss ? 0.3 : 0.1), .white.opacity(0.04)], startPoint: .bottom, endPoint: .top), in: Block())
            .overlay(alignment: .topLeading) { if monster.isBoss { Image(systemName: "crown.fill").font(.system(size: 9)).foregroundStyle(Ink.coal).padding(7).help(tr("Boss", "Boss")) } else { Stars(rarity: monster.rarity, size: 5.5).padding(7) } }
            .overlay(alignment: .topTrailing) {
                VStack(spacing: 3) { ForEach(Variant.allCases.filter { tally.slain($0, monster.id) > 0 }, id: \.self) { VariantMark(variant: $0) } }.padding(6)
            }
        }
        .buttonStyle(.block)
        .disabled(!isKnown)
        .help(isKnown ? tr("\(kills) slain", "\(kills) tués") : tr("Not met yet", "Pas encore croisé"))
    }
}

/// A letter and a color for a variant found.
struct VariantMark: View {
    let variant: Variant

    var body: some View {
        Image(systemName: [.strange: "paintbrush.fill", .gilded: "crown.fill", .prismatic: "sparkles"][variant]!).font(.system(size: 8)).foregroundStyle(Ink.pit).frame(width: 15, height: 15)
            .background([.strange: Ink.tide, .gilded: Ink.gold, .prismatic: Color.white][variant]!, in: Circle()).help(variant.name.text)
    }
}

/// One creature: what the guild has learned of it, more with each battle.
struct CreaturePage: View {
    let store: GameStore
    let id: String
    @Environment(Navigator.self) private var navigator
    @Environment(\.frozen) private var frozen
    @State private var shown: Variant?
    @State private var strikes = 0

    var body: some View {
        if let monster = Monster.byID[id] { page(monster) }
    }

    private func page(_ monster: Monster) -> some View {
        let tally = store.guild.tally, kills = tally.kills[id] ?? 0, knowledge = Bestiary.knowledge(kills: kills, isBoss: monster.isBoss)
        let next = Bestiary.next(knowledge, isBoss: monster.isBoss), home = Monster.home[id] ?? .cellars
        return ScrollView(.vertical) {
            VStack(spacing: 14) {
                ZStack(alignment: .bottomLeading) {
                    Scene(home.scene)
                    LinearGradient(stops: [.init(color: Ink.cave.opacity(0.4), location: 0), .init(color: .clear, location: 0.3), .init(color: home.deep.opacity(0.7), location: 0.68), .init(color: Ink.cave, location: 1)], startPoint: .top, endPoint: .bottom)
                    Button { strikes += 1 } label: {
                        Performer(name: monster.art, scale: min(5, max(2.5, (170 / (Art.unit(monster.art)?.bounds.height ?? 50) * 2).rounded(.down) / 2)), sheen: Sheen.of(shown, id), flipped: true, cue: strikes, frozen: frozen).frame(width: 280, height: 270, alignment: .bottom).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).frame(maxWidth: .infinity, alignment: .center).offset(y: -84)
                    VStack(alignment: .leading, spacing: 4) {
                        if monster.isBoss { HStack(spacing: 5) { Image(systemName: "crown.fill"); Text("Boss") }.font(Letters.display).foregroundStyle(Ink.coal) } else { Stars(rarity: monster.rarity, size: 11) }
                        Text(monster.name.text).font(Letters.title(32)).lineLimit(1).minimumScaleFactor(0.6)
                        Text(monster.lore.text).font(Letters.title(15)).foregroundStyle(Ink.bone.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
                    }
                    .shadow(color: .black.opacity(0.7), radius: 5, y: 1).padding(.horizontal, 16)
                }
                .frame(height: 370).clipped()
                VStack(alignment: .leading, spacing: 12) {
                    variants(monster, tally)
                    VStack(alignment: .leading, spacing: 6) {
                        Heading(tr("Knowledge: level \(knowledge)", "Connaissance : niveau \(knowledge)")) { Text(tr("\(Numbers.full(kills)) slain", "\(Numbers.full(kills)) tués")).font(Letters.display).foregroundStyle(Ink.gold) }
                        Gauge(value: Double(kills) / Double(next), height: 5)
                        HStack {
                            Text(knowledge > 0 ? tr("Your team deals it \(Numbers.signedPercent(Double(knowledge) * Bestiary.step)) damage", "Ton équipe lui fait \(Numbers.signedPercent(Double(knowledge) * Bestiary.step)) de dégâts") : tr("Beat it more to know it better", "Bats-la encore pour mieux la connaître")).foregroundStyle(knowledge > 0 ? Ink.tide : Ink.ash)
                            Spacer()
                            Text(tr("Next level at \(Numbers.full(next))", "Niveau suivant à \(Numbers.full(next))")).foregroundStyle(Ink.ash)
                        }
                        .font(Letters.small)
                    }
                    .slab(padding: 14)
                    VStack(alignment: .leading, spacing: 8) {
                        Heading(tr("Weak points", "Points faibles")) { Text(monster.family.name.text).font(Letters.figure(14)).foregroundStyle(Ink.ash) }
                        if knowledge >= 1 {
                            ForEach(monster.family.affinities.sorted { ($0.value, $1.key.rawValue) > ($1.value, $0.key.rawValue) }, id: \.key) { element, value in
                                HStack(spacing: 7) {
                                    Glyph(element.rawValue, size: 16, color: element.color)
                                    Text(element.name.text)
                                    Spacer()
                                    Mark(isGood: value > 0)
                                    Text(Numbers.signedPercent(value) + tr(" damage taken", " de dégâts subis")).foregroundStyle(value > 0 ? Ink.tide : Ink.coal)
                                }
                            }
                        } else { unknown(tr("Revealed at knowledge level 1.", "Révélés au niveau 1 de connaissance.")) }
                    }
                    .slab(padding: 14)
                    VStack(alignment: .leading, spacing: 8) {
                        Heading(tr("Its attacks", "Ses attaques"))
                        if knowledge >= 2 {
                            ForEach(monster.kit.dropFirst()) { skill in
                                VStack(alignment: .leading, spacing: 1) { Text(skill.name.text).font(Letters.display).foregroundStyle(skill.element.color); Text(skill.summary).font(Letters.small).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true) }
                            }
                        } else { unknown(tr("Revealed at knowledge level 2.", "Révélées au niveau 2 de connaissance.")) }
                    }
                    .slab(padding: 14)
                    if let first = tally.firstMet[id] { Text(tr("First met on ", "Croisé pour la première fois le ") + first.formatted(.dateTime.day().month().year().locale(Lang.current.locale))).font(Letters.small).foregroundStyle(Ink.dust) }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, TabBar.height + 20)
        }
        .scrollIndicators(.never)
        .overlay(alignment: .topLeading) { RoundButton(symbol: "chevron.left", label: tr("Back", "Retour")) { navigator.back() }.keyboardShortcut(.cancelAction).padding(.horizontal, 16).padding(.top, 12) }
    }

    /// The same creature in each of its colors, hidden until one was slain.
    private func variants(_ monster: Monster, _ tally: Tally) -> some View {
        VStack(alignment: .leading, spacing: 8) {
        Heading(tr("Its versions", "Ses versions"))
        Text(tr("The same creature in rare colors. Each one beaten gives crests.", "La même créature dans des couleurs rares. Chacune battue donne des écussons.")).foregroundStyle(Ink.ash)
        HStack(spacing: 8) {
            card(monster, nil, count: tally.kills[id] ?? 0, name: tr("Usual", "Habituel"), odds: "")
            ForEach(Variant.allCases, id: \.self) { variant in
                card(monster, variant, count: tally.slain(variant, id), name: variant.name.text, odds: tr("1 in \(Numbers.full(Int(variant.oneIn)))", "1 sur \(Numbers.full(Int(variant.oneIn)))"))
            }
        }
        }
    }

    private func card(_ monster: Monster, _ variant: Variant?, count: Int, name: String, odds: String) -> some View {
        Button { shown = variant } label: {
            VStack(spacing: 2) {
                Pixels(monster.art, size: 58).sheen(count > 0 ? Sheen.of(variant, id) : .shadow).scaleEffect(x: -1).opacity(count > 0 ? 1 : 0.5)
                Text(name).font(Letters.figure(14))
                Text(count > 0 ? "× \(Numbers.short(count))" : odds).font(Letters.figure(12)).foregroundStyle(count > 0 ? Ink.lantern : Ink.dust)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 8).background(shown == variant ? Ink.ledge : Ink.slab, in: Block()).overlay(Block().strokeBorder(shown == variant ? Ink.bone : .clear, lineWidth: 1.5))
        }
        .buttonStyle(.block).disabled(count == 0).help(variant?.line.text ?? "")
    }

    private func unknown(_ text: String) -> some View { Text(text).foregroundStyle(Ink.dust) }
}

struct FeatsPart: View {
    let store: GameStore

    private func closeness(_ feat: Feat, _ tally: Tally) -> Double { feat.threshold(tally.feats[feat.id] ?? 0).map { min(1, tally[feat.id] / $0) } ?? -1 }

    var body: some View {
        let tally = store.guild.tally
        Text(tr("Long-term goals, filled by playing. Each step gives gold and crests, and there is always another one.", "Des objectifs au long cours, remplis en jouant. Chaque palier donne de l'or et des écussons, et il y en a toujours un autre.")).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
        // The closest to the next step first.
        ForEach(Feat.all.sorted { closeness($0, tally) > closeness($1, tally) }) { feat in
            let step = tally.feats[feat.id] ?? 0, next = feat.threshold(step), value = tally[feat.id]
            HStack(spacing: 12) {
                Pixels(feat.icon, size: 40).opacity(step > 0 ? 1 : 0.35)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(feat.name.text).font(Letters.display)
                        if step > 0 { Text(tr("Step \(step)", "Palier \(step)")).font(Letters.figure(13)).foregroundStyle(Ink.gold) }
                        Spacer()
                        Text(next.map { "\(Numbers.short(value)) / \(Numbers.short($0))" } ?? tr("Complete", "Complet")).font(Letters.figure(14)).foregroundStyle(Ink.ash)
                    }
                    HStack { Text(feat.line.text.replacingOccurrences(of: "{n}", with: Numbers.short(next ?? value))).font(.system(size: 12)).foregroundStyle(Ink.ash); Spacer(); if next != nil { Amount(icon: "icon/crest", text: "+\(Delver.featCrests(step + 1))", color: Ink.tide) } }
                    Gauge(value: next.map { value / $0 } ?? 1, color: next == nil ? Ink.gold : Ink.lantern, height: 4)
                }
            }
            .padding(.vertical, 3)
        }
    }
}
