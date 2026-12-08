import SwiftUI

struct ItemRow: View {
    let item: Item
    var note: String?
    var gain: Double?

    var body: some View {
        HStack(spacing: 10) {
            ItemTile(item: item)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(Letters.display).foregroundStyle(item.rarity.color).lineLimit(1).minimumScaleFactor(0.7)
                Text(([tr("Level \(item.level)", "Niveau \(item.level)")] + item.affixes.prefix(2).map { $0.text(level: item.level) }).joined(separator: ", "))
                    .font(Letters.small).foregroundStyle(Ink.ash).lineLimit(1)
            }
            Spacer(minLength: 2)
            if let note { Text(note).font(Letters.display).foregroundStyle(Ink.ash).fixedSize() }
            if let gain { GainLabel(gain: gain) }
        }
        .padding(5)
        .background(Ink.slab, in: Block())
    }
}

/// What nobody wears, and what to do with it.
struct ItemsPage: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator
    @State private var slot: Slot?
    @State private var isSorting = false
    @State private var picked: Set<String> = []

    private var guild: GuildState { store.guild }
    private var items: [Item] {
        guild.stash.filter { slot == nil || $0.slot == slot }.sorted { ($0.rarity, $0.level, $0.id) > ($1.rarity, $1.level, $1.id) }
    }

    var body: some View {
        let useful = useful
        PageFrame(title: tr("Items", "Objets"), purpose: tr("Good finds that no hero is wearing. Your heroes already wear the best: open a hero to see their items.", "Les belles trouvailles qu'aucun héros ne porte. Tes héros ont déjà le meilleur sur eux : ouvre un héros pour voir ses objets."), topic: .items,
                  trailing: AnyView(Purse(kind: .essence, amount: guild.essence))) {
            if guild.stash.isEmpty {
                EmptyState(symbol: "shippingbox", title: tr("Nothing in reserve", "Rien en réserve"), line: tr("Chests, elites and bosses will fill this page. What is of no use is recycled into essence on the spot.", "Les coffres, les élites et les boss rempliront cette page. Ce qui ne sert à personne est recyclé en essence sur place."))
            } else {
                HStack {
                    Text(tr("\(guild.stash.count) items, room for \(guild.stashSize)", "\(guild.stash.count) objets, place pour \(guild.stashSize)")).font(Letters.figure(14)).foregroundStyle(guild.stash.count >= guild.stashSize ? Ink.coal : Ink.ash)
                    Spacer()
                    if !useful.isEmpty { HStack(spacing: 4) { Image(systemName: "arrow.up.circle.fill").font(.system(size: 11)); Text(tr("better than what someone wears", "mieux que ce que quelqu'un porte")).font(Letters.figure(13)) }.foregroundStyle(Ink.tide) }
                }
                HStack(spacing: 3) {
                    filter(nil, tr("All", "Tout"))
                    ForEach(Slot.allCases, id: \.self) { filter($0, $0.name.text) }
                }
                if items.isEmpty { Text(tr("Nothing of this kind.", "Rien de ce genre.")).foregroundStyle(Ink.ash) }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), alignment: .leading, spacing: 6) {
                    ForEach(items) { item in
                        Button {
                            if isSorting { if !item.isLocked { picked.formSymmetricDifference([item.id]) } } else { navigator.open(.item(item.id)) }
                        } label: {
                            ItemTile(item: item, size: 52, isSelected: picked.contains(item.id)).opacity(isSorting && item.isLocked ? 0.35 : 1)
                                .overlay(alignment: .bottomTrailing) { if useful.contains(item.id) { Image(systemName: "arrow.up.circle.fill").font(.system(size: 13)).foregroundStyle(Ink.tide).background(Circle().fill(Ink.pit)).padding(2) } }
                        }
                        .buttonStyle(.block).help(item.name)
                    }
                }
                sorting
            }
            Button { navigator.open(.settings) } label: {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.3.trianglepath").font(.system(size: 14)).foregroundStyle(Ink.lantern).frame(width: 24)
                    VStack(alignment: .leading, spacing: 1) { Text(tr("Automatic recycling", "Recyclage automatique")).font(Letters.display); Text(SettingsPage.recycling(guild.steward.salvages)).font(.system(size: 12)).foregroundStyle(Ink.ash) }
                    Spacer()
                    Text(tr("Change", "Modifier")).font(Letters.figure(14)).foregroundStyle(Ink.ash)
                }
                .slab()
            }
            .buttonStyle(.block)
        }
        .onDisappear { store.seeItems() }
    }

    private func filter(_ value: Slot?, _ name: String) -> some View {
        Button { slot = value } label: {
            Text(name).font(Letters.figure(13)).lineLimit(1).minimumScaleFactor(0.75).foregroundStyle(slot == value ? Ink.pit : Ink.ash)
                .frame(maxWidth: .infinity).frame(height: 27).background(slot == value ? Ink.bone : Ink.slab, in: Capsule()).contentShape(Capsule())
        }
        .buttonStyle(.plain).accessibilityAddTraits(slot == value ? .isSelected : [])
    }

    @ViewBuilder private var sorting: some View {
        let gain = guild.stash.filter { picked.contains($0.id) }.reduce(0) { $0 + LootMaker.salvage($1, forge: guild.level(.forge)) }
        if isSorting {
            VStack(alignment: .leading, spacing: 10) {
                Text(tr("Tap the items to turn into essence.", "Touche les objets à transformer en essence.")).foregroundStyle(Ink.lantern)
                HStack(spacing: 8) {
                    Button(tr("Pick the useless ones", "Cocher les inutiles")) { picked = useless }.buttonStyle(.stone)
                    Spacer()
                    Button(tr("Cancel", "Annuler")) { isSorting = false; picked = [] }.buttonStyle(.stone(.quiet))
                }
                Button { store.salvage(picked); picked = []; isSorting = false } label: {
                    HStack(spacing: 5) { Text(tr("Recycle \(picked.count)", "Recycler \(picked.count)")); Pixels("icon/essence", size: 16); Text("+\(Numbers.short(gain))") }
                }
                .buttonStyle(.stone(.main, wide: true)).disabled(picked.isEmpty)
            }
            .slab(padding: 14)
        } else {
            Button { isSorting = true } label: { HStack(spacing: 6) { Text(tr("Recycle items into essence", "Recycler des objets en essence")); Pixels("icon/essence", size: 16) } }.buttonStyle(.stone(.plain, wide: true))
        }
    }

    private func helps(_ item: Item, _ heroes: [Hero]) -> Bool { heroes.contains { item.kind.fits($0.heroClass) && StewardMind.improvement(item, on: $0) > 0.001 } }
    private var useful: Set<String> { let team = guild.marching; return Set(guild.stash.filter { helps($0, team) }.map(\.id)) }
    /// What helps no one and is not a treasure.
    private var useless: Set<String> { Set(guild.stash.filter { !$0.isLocked && $0.rarity < .legendary && !helps($0, guild.heroes) }.map(\.id)) }
}

struct ItemPage: View {
    let store: GameStore
    let id: String
    @Environment(Navigator.self) private var navigator
    /// The property being drawn again, and what could replace it.
    @State private var reforging: (index: Int, options: [Affix])?
    @State private var isBreaking = false

    var body: some View {
        if let found { page(found.0, found.1).onAppear { if found.0.isNew { store.see(item: id) } } } else {
            PageFrame(title: tr("Item gone", "Objet disparu")) { Text(tr("It was recycled since.", "Il a été recyclé depuis.")).foregroundStyle(Ink.ash) }
        }
    }

    /// The item, and who wears it.
    private var found: (Item, Hero?)? {
        if let item = store.guild.stash.first(where: { $0.id == id }) { return (item, nil) }
        for hero in store.guild.heroes { for item in hero.gear.values where item.id == id { return (item, hero) } }
        return nil
    }

    private func page(_ item: Item, _ owner: Hero?) -> some View {
        PageFrame(title: item.slot.name.text, trailing: AnyView(HStack(spacing: 12) {
            Purse(kind: .essence, amount: store.guild.essence)
            RoundButton(symbol: item.isLocked ? "lock.fill" : "lock.open", label: item.isLocked ? tr("Protected: never recycled nor replaced automatically", "Protégé : jamais recyclé ni remplacé automatiquement") : tr("Protect this item", "Protéger cet objet")) { store.toggleLock(item: id) }
        })) {
            HStack(alignment: .center, spacing: 16) {
                ZStack {
                    item.rarity.backdrop
                    RadialGradient(colors: [.white.opacity(0.4), .clear], center: .center, startRadius: 0, endRadius: 72)
                    Pixels(item.icon, size: 96)
                }
                .frame(width: 136, height: 136).clipShape(Block(radius: 20))
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name).font(Letters.title(21)).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 7) {
                        Stars(rarity: item.rarity, size: 9)
                        Text(item.rarity.name.text + (item.temper > 0 ? " +\(item.temper)" : "")).font(Letters.display).foregroundStyle(item.rarity.color)
                    }
                    Text(tr("Level \(item.level). ", "Niveau \(item.level). ") + wearers(item)).font(.system(size: 12)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                    if let owner { Text(tr("Worn by \(owner.name)", "Porté par \(owner.name)")).font(Letters.display).foregroundStyle(Ink.lantern) }
                }
            }
            HStack(spacing: 22) {
                ForEach(item.mains(heroLevel: owner?.level ?? .max), id: \.0) { stat, value in
                    VStack(alignment: .leading, spacing: -2) { Text(Numbers.short(value)).font(Letters.figure(26)); Text(stat.name.text.prefix(1).uppercased() + stat.name.text.dropFirst()).font(Letters.small).foregroundStyle(Ink.ash) }
                }
            }
            if let owner, owner.level < item.level - Item.reach {
                Text(tr("Too strong for \(owner.name) yet: it gives its all at level \(item.level - Item.reach).", "Trop puissant pour \(owner.name) pour l'instant : il donnera tout au niveau \(item.level - Item.reach).")).foregroundStyle(Ink.coal)
            }
            if let unique = item.uniqueData {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(unique.perks.enumerated()), id: \.offset) { PerkLine(perk: $1) }
                    Text("\"\(unique.lore.text)\"").font(Letters.title(14)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                }
                .slab(edge: item.rarity.color.opacity(0.5), padding: 14)
            }
            if let set = item.setData {
                VStack(alignment: .leading, spacing: 4) {
                    Text(set.name.text).font(Letters.display).foregroundStyle(Rarity.epic.color)
                    Text(tr("Two pieces: ", "Deux pièces : ") + set.two.map { $0.text() }.joined(separator: ", ")).font(Letters.small).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                    Text(tr("Four pieces: ", "Quatre pièces : ") + set.four.map { $0.text() }.joined(separator: ", ")).font(Letters.small).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                }
                .slab(padding: 14)
            }
            if !item.affixes.isEmpty { properties(item) }
            forge(item)
            if owner == nil { fits(item) }
        }
    }

    private func wearers(_ item: Item) -> String {
        let classes = HeroClass.allCases.filter { item.kind.fits($0) }
        guard classes.count < HeroClass.allCases.count else { return tr("Any hero can wear it.", "Tous les héros peuvent le porter.") }
        return tr("For: ", "Pour : ") + classes.map { Perk.lowered($0.name.text) }.joined(separator: ", ") + "."
    }

    private func properties(_ item: Item) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Heading(tr("Bonuses", "Bonus"))
            (Text(tr("Each bonus was drawn at random: the bar tells how good it is. ", "Chaque bonus a été tiré au hasard : la barre dit s'il est bon. ")) + Text(Image(systemName: "arrow.triangle.2.circlepath")) + Text(tr(" tries again for \(Numbers.short(Forge.reforgeCost(item))) essence.", " retente, contre \(Numbers.short(Forge.reforgeCost(item))) d'essence.")))
                .font(.system(size: 12)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
            ForEach(item.affixes.indices, id: \.self) { i in
                let affix = item.affixes[i]
                HStack(spacing: 8) {
                    Text(affix.text(level: item.level)).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer()
                    Gauge(value: affix.roll, color: affix.roll > 0.9 ? Ink.gold : Ink.tide, height: 5).frame(width: 60).help(tr("Rolled at \(Numbers.percent(affix.roll * 100)) of its best", "Tirée à \(Numbers.percent(affix.roll * 100)) de son maximum"))
                    RoundButton(symbol: "arrow.triangle.2.circlepath", label: tr("Draw this property again", "Retirer cette propriété au sort"), size: 26) { let options = store.reforge(id, affix: i); if !options.isEmpty { reforging = (i, options) } }
                        .disabled(store.guild.essence < Forge.reforgeCost(item) || reforging != nil).opacity(store.guild.essence < Forge.reforgeCost(item) ? 0.4 : 1)
                }
                if let reforging, reforging.index == i {
                    VStack(spacing: 5) {
                        ForEach(reforging.options.indices, id: \.self) { k in
                            Button { store.settle(reforging.options[k], at: i, of: id); self.reforging = nil } label: { Text(reforging.options[k].text(level: item.level) + "  (\(Numbers.percent(reforging.options[k].roll * 100)))") }.buttonStyle(.stone(.main, wide: true))
                        }
                        Button(tr("Keep the old one", "Garder l'ancienne")) { self.reforging = nil }.buttonStyle(.stone(.plain, wide: true))
                    }
                }
            }
        }
        .slab(padding: 14)
    }

    private func forge(_ item: Item) -> some View {
        let cost = Forge.temperCost(item), cap = Hall.temperCap(store.guild.level(.forge)), isFull = item.temper >= cap
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(tr("Strengthen to +\(item.temper + 1)", "Renforcer à +\(item.temper + 1)")).font(Letters.display)
                    Text(isFull ? tr("Maximum reached. Improve the Forge, in your citadel, to go further.", "Maximum atteint. Améliore la Forge, dans ta citadelle, pour aller plus loin.") : tr("\(Numbers.signedPercent(Item.temperStep * 100)) to its main stats", "\(Numbers.signedPercent(Item.temperStep * 100)) à ses stats principales")).font(.system(size: 12)).foregroundStyle(isFull ? Ink.coal : Ink.ash).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button { store.temper(id) } label: { HStack(spacing: 5) { Text(tr("Strengthen", "Renforcer")); Pixels("icon/essence", size: 16); Text(Numbers.short(cost)) } }.buttonStyle(.stone(.main)).disabled(isFull || store.guild.essence < cost).fixedSize()
            }
            if store.guild.stash.contains(where: { $0.id == id }) {
                HStack {
                    VStack(alignment: .leading, spacing: 1) { Text(tr("Recycle", "Recycler")).font(Letters.display); Text(tr("Destroys the item, gives essence", "Détruit l'objet, donne de l'essence")).font(.system(size: 12)).foregroundStyle(Ink.ash) }
                    Spacer()
                    Amount(icon: "icon/essence", text: "+" + Numbers.short(LootMaker.salvage(item, forge: store.guild.level(.forge))), color: Ink.essence)
                    if isBreaking || item.rarity < .epic {
                        Button(isBreaking ? tr("Yes, destroy it", "Oui, le détruire") : tr("Recycle", "Recycler")) { store.salvage([id]); navigator.back() }.buttonStyle(.stone(.danger)).disabled(item.isLocked)
                    } else {
                        Button(tr("Recycle", "Recycler")) { isBreaking = true }.buttonStyle(.stone(.danger)).disabled(item.isLocked)
                    }
                }
            }
        }
        .slab(padding: 14)
    }

    @ViewBuilder private func fits(_ item: Item) -> some View {
        let heroes = store.guild.heroes.filter { item.kind.fits($0.heroClass) }.map { ($0, StewardMind.improvement(item, on: $0)) }
            .sorted { (store.guild.company.contains($0.0.id) ? 1 : 0, $0.1) > (store.guild.company.contains($1.0.id) ? 1 : 0, $1.1) }
        if !heroes.isEmpty {
            Heading(tr("Who could wear it", "Qui pourrait le porter"))
            ForEach(heroes.prefix(6), id: \.0.id) { hero, gain in
                HStack(spacing: 10) {
                    Portrait(figure: hero.figure, size: 42)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(hero.name).font(Letters.display)
                        Text(hero[item.slot].map(\.name) ?? tr("Nothing worn", "Rien de porté")).font(Letters.small).foregroundStyle(Ink.ash).lineLimit(1)
                    }
                    Spacer()
                    GainLabel(gain: gain)
                    Button(tr("Give", "Donner")) { store.equip(id, on: hero.id) }.buttonStyle(.stone(gain > 0.001 ? .main : .plain))
                }
            }
        }
    }
}

// MARK: Relics

struct RelicTile: View {
    let relic: Relic
    let owned: OwnedRelic?
    var isCarried = false
    var size: CGFloat = 46

    var body: some View {
        ZStack {
            if owned == nil { Ink.slab } else { relic.rarity.backdrop }
            Pixels(relic.icon, size: size * 0.7).sheen(owned == nil ? .shadow : .plain).opacity(owned == nil ? 0.5 : 1).padding(.bottom, 4)
            Stars(rarity: relic.rarity, size: 4.5).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 3).opacity(owned == nil ? 0.35 : 1)
        }
        .overlay(alignment: .topTrailing) { if let owned, owned.rank > 1 { Text(Item.roman(owned.rank)).font(Letters.tiny).shadow(color: .black, radius: 1).padding(3) } }
        .frame(width: size, height: size)
        .clipShape(Block(radius: 10))
        .overlay(Block(radius: 10).strokeBorder(isCarried ? Ink.lantern : owned == nil ? .clear : relic.rarity.color.opacity(0.45), lineWidth: isCarried ? 2 : 1))
        .contentShape(Rectangle())
    }
}

struct RelicOfferCard: View {
    let store: GameStore
    let offer: RelicOffer

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Heading(tr("Choose one to keep", "Choisis celle que tu gardes"))
            ForEach(offer.options, id: \.self) { id in
                if let relic = Relic.byID[id] {
                    let rank = store.guild.relics[id]?.rank ?? 0, isAdvised = StewardMind.relic(offer.options, for: store.guild) == id
                    Button { store.chooseRelic(id, from: offer.id) } label: {
                        HStack(alignment: .top, spacing: 12) {
                            RelicTile(relic: relic, owned: OwnedRelic(rank: max(1, rank)), size: 62)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 8) { Text(relic.name.text).font(Letters.title(17)).lineLimit(1).minimumScaleFactor(0.8); if isAdvised { AdviceTag() } }
                                if rank > 0 { Text(tr("You have it: it would get stronger", "Tu l'as déjà : elle deviendrait plus forte")).font(Letters.figure(14)).foregroundStyle(Ink.lantern) }
                                ForEach(Array(relic.perks(rank: max(1, rank)).enumerated()), id: \.offset) { PerkLine(perk: $1) }
                            }
                        }
                        .slab(Ink.ledge)
                    }
                    .buttonStyle(.block).help(relic.lore.text)
                }
            }
        }
    }
}

/// What the whole team carries.
struct RelicsPage: View {
    let store: GameStore
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let guild = store.guild, owned = Relic.all.filter { guild.relics[$0.id] != nil }, resting = owned.filter { !guild.carried.contains($0.id) }
        PageFrame(title: tr("Relics", "Reliques"), scene: "book", purpose: tr("Each relic carried gives a bonus to the whole team. Every new boss offers three: you keep one.", "Chaque relique portée donne un bonus à toute l'équipe. Chaque nouveau boss en propose trois : tu en gardes une."), topic: .relic) {
            ForEach(guild.relicOffers) { offer in RelicOfferCard(store: store, offer: offer) }
            if owned.isEmpty {
                if guild.relicOffers.isEmpty {
                    EmptyState(symbol: "sparkles", title: tr("No relic yet", "Pas encore de relique"), line: tr("You will choose the first one after beating \(Delver.boss(guild).called.en).", "Tu choisiras la première après avoir battu \(Delver.boss(guild).called.fr)."))
                }
            } else {
                Heading(tr("Carried: \(guild.carried.count) of \(guild.relicSlots)", "Portées : \(guild.carried.count) sur \(guild.relicSlots)")) {
                    if owned.count > guild.relicSlots { Button(tr("Carry the best", "Porter les meilleures")) { store.carryBest() }.buttonStyle(.stone) }
                }
                ForEach(guild.carried.compactMap { Relic.byID[$0] }) { row($0, isCarried: true) }
                ForEach(guild.carried.count..<max(guild.carried.count, guild.relicSlots), id: \.self) { _ in
                    HStack(spacing: 12) { EmptyTile(size: 50); Text(tr("Free place: the next relic goes here.", "Place libre : la prochaine relique ira ici.")).foregroundStyle(Ink.dust) }
                }
                if !resting.isEmpty {
                    Heading(tr("In reserve", "En réserve"))
                    Text(tr("They do nothing until they are carried. The Reliquary, in your citadel, adds places.", "Elles n'ont aucun effet tant qu'elles ne sont pas portées. Le Reliquaire, dans ta citadelle, ajoute des places.")).font(.system(size: 12)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                    ForEach(resting) { row($0, isCarried: false) }
                }
            }
            Button { navigator.collectionPart = .relics; navigator.go(.collection) } label: { HStack { Text(tr("All relics of the game", "Toutes les reliques du jeu")); Spacer(); Text("\(owned.count) / \(Relic.all.count)"); Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)) }.font(Letters.display).foregroundStyle(Ink.ash).slab() }.buttonStyle(.block)
        }
    }

    private func row(_ relic: Relic, isCarried: Bool) -> some View {
        let guild = store.guild, owned = guild.relics[relic.id] ?? OwnedRelic(), isFull = guild.carried.count >= guild.relicSlots
        return HStack(alignment: .center, spacing: 12) {
            RelicTile(relic: relic, owned: owned, isCarried: isCarried, size: 54)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) { Text(relic.name.text).font(Letters.display).lineLimit(1).minimumScaleFactor(0.8); if owned.rank > 1 { Text(tr("Rank \(owned.rank)", "Rang \(owned.rank)")).font(Letters.figure(13)).foregroundStyle(Ink.gold) } }
                ForEach(Array(relic.perks(rank: owned.rank).map { $0.scaled(Hall.relicFactor(guild.level(.reliquary))) }.enumerated()), id: \.offset) { PerkLine(perk: $1) }
            }
            Spacer(minLength: 4)
            Button(isCarried ? tr("Remove", "Retirer") : tr("Carry", "Porter")) { store.carry(relic.id) }.buttonStyle(.stone(isCarried || isFull ? .plain : .main)).disabled(!isCarried && isFull).help(!isCarried && isFull ? tr("Remove one first", "Retires-en une d'abord") : "")
        }
        .slab(padding: 10)
    }
}
