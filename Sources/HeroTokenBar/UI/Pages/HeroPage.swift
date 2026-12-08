import SwiftUI

/// One of the cast. Those who came are shown in full; the others are a black shape and a way to get them.
struct HeroPage: View {
    let store: GameStore
    /// Their id in the cast.
    let id: String
    @Environment(Navigator.self) private var navigator
    @Environment(\.frozen) private var frozen
    @State private var strikes = 0

    private var guild: GuildState { store.guild }

    var body: some View {
        @Bindable var navigator = navigator
        if let figure = Cast.byID[id] {
            let hero = guild.heroes.first { $0.cast == id }
            ScrollView(.vertical) {
                VStack(spacing: 16) {
                    portrait(figure, hero)
                    VStack(alignment: .leading, spacing: 16) {
                        if let hero {
                            Choice(options: [(Navigator.HeroPart.summary, tr("Summary", "Résumé")), (.gear, tr("Items", "Objets")), (.skills, tr("Skills", "Sorts")), (.talents, hero.openTiers.isEmpty ? "Talents" : "Talents (!)")], selection: $navigator.heroPart)
                            switch navigator.heroPart {
                            case .summary: SummaryPart(store: store, hero: hero, sheet: sheet(hero))
                            case .gear: GearPart(store: store, hero: hero, sheet: sheet(hero))
                            case .skills: SkillsPart(figure: figure)
                            case .talents: TalentsPart(store: store, hero: hero)
                            }
                        } else {
                            StrangerPart(store: store, figure: figure)
                        }
                    }
                    .frame(width: PanelView.size.width - 32, alignment: .leading)
                }
                .padding(.bottom, TabBar.height + 24)
            }
            .scrollIndicators(.never)
            .overlay(alignment: .top) { bar(hero) }
            .onAppear { if let hero, hero.isNew { store.see(hero: hero.id) } }
        } else {
            Color.clear.onAppear { navigator.back() }
        }
    }

    private func sheet(_ hero: Hero) -> Sheet {
        let company = Company(guild, at: store.now)
        return company.heroes.firstIndex { $0.id == hero.id }.map { company.sheets[$0] } ?? Sheet(hero)
    }

    private func bar(_ hero: Hero?) -> some View {
        HStack(spacing: 8) {
            RoundButton(symbol: "chevron.left", label: tr("Back", "Retour")) { navigator.back() }.keyboardShortcut(.cancelAction)
            Spacer()
            if let hero { Button { store.replay(hero) } label: { HStack(spacing: 5) { Image(systemName: "play.fill").font(.system(size: 9)); Text(tr("See the arrival", "Revoir l'arrivée")) } }.buttonStyle(.stone) }
            if let hero {
                if guild.company.contains(hero.id) {
                    Button(tr("Take out of the team", "Retirer de l'équipe")) { store.rest(hero.id) }.buttonStyle(.stone).disabled(guild.company.count <= 1)
                } else if guild.company.count < GuildState.companySize {
                    Button(tr("Put in the team", "Mettre dans l'équipe")) { store.march(hero.id) }.buttonStyle(.stone(.main))
                }
            }
        }
        .padding(.horizontal, 16).padding(.top, 12)
    }

    private func portrait(_ figure: Figure, _ hero: Hero?) -> some View {
        ZStack(alignment: .bottomLeading) {
            if hero == nil { figure.rarity.backdrop } else { Scene(figure.origin.scene) }
            LinearGradient(stops: [.init(color: Ink.cave.opacity(0.4), location: 0), .init(color: .clear, location: 0.3), .init(color: Ink.cave.opacity(0.5), location: 0.66), .init(color: Ink.cave, location: 1)], startPoint: .top, endPoint: .bottom)
            Circle().fill(RadialGradient(colors: [figure.rarity.color.opacity(0.75), figure.rarity.color.opacity(0.14), .clear], center: .center, startRadius: 0, endRadius: 170)).frame(width: 340, height: 340).offset(x: 130, y: -50)
            Button { strikes += 1 } label: {
                ZStack(alignment: .bottom) {
                    GroundShadow(width: 190)
                    Performer(name: figure.art, scale: 3.5, sheen: hero.map(Sheen.of) ?? .shadow, cue: strikes, frozen: frozen, isStill: hero == nil)
                }
                .frame(width: 300, height: 300, alignment: .bottom)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).allowsHitTesting(hero != nil)
            .frame(maxWidth: .infinity, alignment: .trailing).offset(x: 26, y: -96)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) { Stars(rarity: figure.rarity, size: 13); Text(figure.rarity.name.text).font(Letters.display).foregroundStyle(figure.rarity.color) }
                if hero?.isPrismatic == true { HStack(spacing: 3) { PrismBadge(); InfoButton(.prismatic) } }
                Text(hero == nil ? "???" : figure.name.text).font(Letters.title(38)).lineLimit(1).minimumScaleFactor(0.6)
                if hero != nil { Text("\"\(figure.line.text)\"").font(Letters.title(14)).foregroundStyle(Ink.bone.opacity(0.85)).lineLimit(2).frame(maxWidth: 330, alignment: .leading).fixedSize(horizontal: false, vertical: true) }
                if let hero {
                    HStack(spacing: 8) {
                        Text(tr("Level \(hero.level)", "Niveau \(hero.level)")).font(Letters.display).foregroundStyle(Ink.gold)
                        Gauge(value: hero.levelProgress, color: Ink.gold, height: 5)
                        Text(tr("\(Numbers.percent(hero.levelProgress * 100)) to the next", "\(Numbers.percent(hero.levelProgress * 100)) du suivant")).font(Letters.figure(13)).foregroundStyle(Ink.ash).fixedSize()
                    }
                    .padding(.top, 3)
                }
            }
            .shadow(color: .black.opacity(0.6), radius: 5, y: 1)
            .padding(.horizontal, 16)
        }
        .frame(width: PanelView.size.width, height: hero == nil ? 350 : 390)
        .clipped()
    }
}

/// Not met yet: nothing of who it is, all the ways to find out.
struct StrangerPart: View {
    let store: GameStore
    let figure: Figure
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let cost = Calling.pactCost(figure.rarity), crests = store.guild.crests, isWished = store.guild.calls.wish == figure.id, rank = figure.rarity.name
        VStack(alignment: .leading, spacing: 4) {
            Text(tr("You do not have this hero yet", "Tu n'as pas encore ce héros")).font(Letters.heading)
            HStack(spacing: 6) { Glyph(figure.heroClass.rawValue, size: 16, color: Ink.lantern); Text("\(figure.heroClass.name.text). \(figure.heroClass.role.job.text)").foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true) }
        }
        Heading(tr("How to get them", "Comment l'obtenir"))
        way("flame.fill", tr("Summon", "Invoquer"), tr("Any flame can bring them, with some luck.", "N'importe quelle flamme peut l'amener, avec de la chance.")) { Button(tr("Summon", "Invoquer")) { navigator.go(.call) }.buttonStyle(.stone) }
        if figure.rarity >= .legendary {
            way("star.circle.fill", tr("Make a wish", "Faire un vœu"), isWished ? tr("This is your wish: the next \(rank.en.lowercased()) hero is them one time in two, and surely the time after.", "C'est ton vœu : le prochain héros \(rank.fr.lowercased()) sera lui une fois sur deux, et à coup sûr la fois d'après.")
                : tr("One \(rank.en.lowercased()) hero in two will then be them, and surely the second one.", "Un héros \(rank.fr.lowercased()) sur deux sera alors lui, et à coup sûr le deuxième.")) {
                Button(isWished ? tr("Drop it", "Retirer") : tr("Wish", "Faire le vœu")) { store.wish(isWished ? nil : figure.id) }.buttonStyle(.stone(isWished ? .plain : .main))
            }
        }
        way("cart.fill", tr("Buy with crests", "L'acheter en écussons"), tr("No luck involved: it costs \(Numbers.full(cost)), you have \(Numbers.full(crests)).", "Sans hasard : il coûte \(Numbers.full(cost)), tu en as \(Numbers.full(crests)).")) {
            Button { store.makePact(figure.id) } label: { HStack(spacing: 4) { Pixels("icon/crest", size: 15); Text(Numbers.full(cost)) } }.buttonStyle(.stone(.main)).disabled(crests < cost)
        }
        HStack(spacing: 2) { Text(tr("Where do crests come from?", "D'où viennent les écussons ?")).font(Letters.small).foregroundStyle(Ink.dust); InfoButton(.crest) }
    }

    private func way(_ symbol: String, _ title: String, _ line: String, @ViewBuilder action: () -> some View) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 15)).foregroundStyle(Ink.lantern).frame(width: 24)
            VStack(alignment: .leading, spacing: 2) { Text(title).font(Letters.display); Text(line).font(.system(size: 12)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true) }
            Spacer(minLength: 6)
            action().fixedSize()
        }
        .slab()
    }
}

/// What they do, how strong they are, what is theirs alone, and how to make them better.
struct SummaryPart: View {
    let store: GameStore
    let hero: Hero
    let sheet: Sheet

    private var figure: Figure { hero.figure }

    /// Someone at home: whether they are worth training, and the way to do it.
    private var training: some View {
        let guild = store.guild, isTraining = guild.training.contains(hero.id), weaker = StewardMind.outgrown(by: hero, guild.marching), isLevel = hero.level >= guild.trainingGoal
        return HStack(spacing: 12) {
            Image(systemName: "figure.martial.arts").font(.system(size: 17, weight: .semibold)).foregroundStyle(Ink.tide).frame(width: 42)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 2) { Text(isTraining ? tr("In training", "À l'entraînement") : weaker.isEmpty ? tr("In reserve", "En réserve") : tr("Worth training", "Vaut le coup d'être entraîné")).font(Letters.display); InfoButton(.training) }
                Text(weaker.isEmpty ? tr("At the same level, not stronger than your four.", "À niveau égal, pas plus fort que tes quatre.") : tr("At the same level, stronger than \(TeamPage.names(weaker)).", "À niveau égal, plus fort que \(TeamPage.names(weaker)).")).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            if isTraining { Button(tr("Stop", "Arrêter")) { store.stopTraining(hero.id) }.buttonStyle(.stone).fixedSize() } else if isLevel { Text(tr("Level with the team", "Au niveau de l'équipe")).font(Letters.figure(13)).foregroundStyle(Ink.tide) } else { Button(tr("Train", "Entraîner")) { store.train(hero.id) }.buttonStyle(.stone(weaker.isEmpty ? .plain : .main)).fixedSize() }
        }
        .slab()
    }

    var body: some View {
        let factor = Hero.giftFactor(stars: hero.stars), kit = figure.heroClass.kit
        HStack(spacing: 12) {
            Glyph(figure.heroClass.rawValue, size: 24, color: Ink.lantern).frame(width: 42, height: 42).background(Ink.ledge, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text("\(figure.heroClass.name.text) (\(Perk.lowered(figure.heroClass.role.name.text)))").font(Letters.display)
                Text(figure.heroClass.role.job.text + " " + (figure.heroClass.row == .front ? tr("Fights in front.", "Se bat devant.") : tr("Stays behind.", "Reste derrière."))).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
            }
        }
        .slab()
        if !store.guild.company.contains(hero.id) { training }
        HStack(spacing: 8) {
            stat("heart.fill", .health)
            stat("burst.fill", .power)
            stat("shield.fill", .armor)
            stat("sparkles", .ward)
        }
        VStack(alignment: .leading, spacing: 12) {
            Heading(tr("Personal strengths", "Ses points forts"))
            if let signature = figure.signature {
                strength(tr("Unique power", "Pouvoir unique"), signature.name.text, signature.perks.map { $0.scaled(factor) }, kit, color: figure.rarity.color)
            }
            ForEach(figure.traitData) { strength(tr("Gift", "Don"), $0.name.text, $0.perks.map { $0.scaled(factor) }, kit) }
            strength(tr("Origin", "Origine"), figure.origin.name.text, [figure.origin.gift.scaled(factor)], kit)
            let mates = store.guild.heroes.filter { $0.figure.origin == figure.origin && $0.id != hero.id }
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(mates.isEmpty ? tr("With another hero of this origin in the team, everyone gets a bonus.", "Avec un autre héros de cette origine dans l'équipe, tout le monde gagne un bonus.") : tr("Goes well with: \(mates.map(\.name).joined(separator: ", ")) (same origin).", "Va bien avec : \(mates.map(\.name).joined(separator: ", ")) (même origine)."))
                    .font(.system(size: 12)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                InfoButton(.teamBonus)
            }
        }
        .slab(padding: 14)
        awakening
    }

    private func stat(_ symbol: String, _ stat: Stat) -> some View {
        VStack(spacing: 2) {
            Image(systemName: symbol).font(.system(size: 13)).foregroundStyle(Ink.lantern).frame(height: 16)
            Text(Numbers.short(sheet.stats[stat])).font(Letters.figure(20))
            Text(stat.name.text).font(Letters.figure(12)).foregroundStyle(Ink.ash).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8).frame(height: 26, alignment: .top)
        }
        .frame(maxWidth: .infinity).padding(.top, 9).padding(.bottom, 3).background(Ink.slab, in: Block()).help(stat.explanation.text)
    }

    private func strength(_ kind: String, _ name: String, _ perks: [Perk], _ kit: [Skill], color: Color = Ink.bone) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 6) { Text(name).font(Letters.display).foregroundStyle(color); Text(kind).font(Letters.figure(13)).foregroundStyle(Ink.dust) }
            ForEach(Array(perks.enumerated()), id: \.offset) { PerkLine(perk: $1, kit: kit) }
        }
    }

    private var awakening: some View {
        let cost = Calling.awakeningCost(hero), crests = store.guild.crests, isFull = hero.stars >= Hero.starCap
        return VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 2) {
                Text(tr("Awakening", "Éveil")).font(Letters.heading)
                InfoButton(.awakening)
                Spacer()
                HStack(spacing: 3) { ForEach(0..<Hero.starCap, id: \.self) { i in Image(systemName: i < hero.stars ? "flame.fill" : "flame").font(.system(size: 14)).foregroundStyle(i < hero.stars ? Ink.lantern : Ink.dust) } }
                Text("\(hero.stars) / \(Hero.starCap)").font(Letters.display).foregroundStyle(Ink.ash).padding(.leading, 6)
            }
            if isFull { Text(tr("\(hero.name) is fully awakened.", "\(hero.name) est entièrement éveillé.")).foregroundStyle(Ink.lantern) } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text(tr("The next one gives:", "Le prochain donne :")).foregroundStyle(Ink.ash)
                    HStack(spacing: 6) { Mark(isGood: true); Text(tr("\(Numbers.signedPercent(Hero.starStep * 100, digits: 0)) to all stats", "\(Numbers.signedPercent(Hero.starStep * 100, digits: 0)) à toutes ses stats")) }
                    HStack(spacing: 6) { Mark(isGood: true); Text(tr("\(Numbers.signedPercent(Hero.giftStep * 100, digits: 0)) to personal strengths", "\(Numbers.signedPercent(Hero.giftStep * 100, digits: 0)) à ses points forts")) }
                }
                Text(tr("It happens when you summon \(hero.name) again. You can also pay:", "Il arrive quand tu invoques \(hero.name) une nouvelle fois. Tu peux aussi payer :")).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(crests >= cost ? tr("You have \(Numbers.full(crests)) crests", "Tu as \(Numbers.full(crests)) écussons") : tr("\(Numbers.full(crests)) crests out of \(Numbers.full(cost))", "\(Numbers.full(crests)) écussons sur \(Numbers.full(cost))")).font(Letters.figure(14))
                        Gauge(value: Double(crests) / Double(cost), color: Ink.tide, height: 4)
                    }
                    Button { store.awaken(hero.id) } label: { HStack(spacing: 5) { Text(tr("Awaken", "Éveiller")); Pixels("icon/crest", size: 16); Text(Numbers.full(cost)) } }.buttonStyle(.stone(.main)).disabled(crests < cost).fixedSize()
                }
            }
        }
        .slab(padding: 14)
    }
}

struct GearPart: View {
    let store: GameStore
    let hero: Hero
    let sheet: Sheet
    @Environment(Navigator.self) private var navigator
    @State private var slot: Slot?

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Slot.allCases, id: \.self) { slot in
                Button { withAnimation(.easeOut(duration: 0.15)) { self.slot = self.slot == slot ? nil : slot } } label: {
                    VStack(spacing: 4) {
                        if let item = hero[slot] { ItemTile(item: item, size: 56, isSelected: self.slot == slot) } else { EmptyTile(glyph: slot.rawValue, size: 56) }
                        Text(slot.name.text).font(Letters.figure(13)).foregroundStyle(self.slot == slot ? Ink.bone : Ink.ash).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.block)
                .help(hero[slot]?.name ?? slot.name.text)
            }
        }
        if let slot { choices(slot) } else {
            Text(store.guild.steward.equips ? tr("\(hero.name) puts on better finds without being told. Tap an item to see it or change it.", "\(hero.name) met tout seul ce qu'on trouve de mieux. Touche un objet pour le voir ou le changer.") : tr("Automatic gear is off: tap an item to change it.", "L'équipement automatique est coupé : touche un objet pour le changer."))
                .font(.system(size: 12.5)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
            Button(tr("Give them the best I have", "Lui donner le meilleur que j'ai")) { store.equipBest(hero.id) }.buttonStyle(.stone(.plain, wide: true))
        }
        ForEach(hero.sets, id: \.set.id) { set, pieces in
            VStack(alignment: .leading, spacing: 3) {
                Text(tr("Set: \(set.name.en), \(pieces) of 4 pieces", "Ensemble : \(set.name.fr), \(pieces) pièces sur 4")).font(Letters.display).foregroundStyle(Rarity.epic.color)
                Text(tr("Bonuses at 2 pieces, then at 4", "Des bonus à 2 pièces, puis à 4")).font(Letters.small).foregroundStyle(Ink.ash)
                ForEach(Array(set.two.enumerated()), id: \.offset) { PerkLine(perk: $1, kit: hero.heroClass.kit).opacity(pieces >= 2 ? 1 : 0.4) }
                ForEach(Array(set.four.enumerated()), id: \.offset) { PerkLine(perk: $1, kit: hero.heroClass.kit).opacity(pieces >= 4 ? 1 : 0.4) }
            }
            .slab()
        }
        numbers
    }

    private func choices(_ slot: Slot) -> some View {
        let options = store.guild.stash.filter { $0.slot == slot && $0.kind.fits(hero.heroClass) }
            .map { ($0, StewardMind.improvement($0, on: hero)) }.sorted { ($0.1, $0.0.id) > ($1.1, $1.0.id) }
        return VStack(alignment: .leading, spacing: 6) {
            if let worn = hero[slot] { Button { navigator.open(.item(worn.id)) } label: { ItemRow(item: worn, note: tr("Worn", "Porté")) }.buttonStyle(.block) }
            ForEach(options.prefix(8), id: \.0.id) { item, gain in
                HStack(spacing: 6) {
                    Button { navigator.open(.item(item.id)) } label: { ItemRow(item: item, gain: gain) }.buttonStyle(.block)
                    Button(tr("Wear", "Porter")) { store.equip(item.id, on: hero.id) }.buttonStyle(.stone(gain > 0.001 ? .main : .plain))
                }
            }
            if options.isEmpty { Text(tr("Nothing else fits here.", "Rien d'autre ne va ici.")).foregroundStyle(Ink.dust) }
        }
    }

    private var numbers: some View {
        let s = sheet.stats, scale = BattleRules.guardScale * Curve.power(hero.level)
        func guardShare(_ v: Double) -> String { Numbers.percent(v / (v + scale) * 100) }
        var rows: [(Stat, String)] = [
            (.health, Numbers.short(s[.health])), (.power, Numbers.short(s[.power])),
            (.armor, Numbers.short(s[.armor])), (.ward, Numbers.short(s[.ward])),
            (.haste, Numbers.signedPercent(s[.haste])), (.crit, Numbers.percent(s[.crit], digits: 1)), (.critDamage, Numbers.signedPercent(50 + s[.critDamage])),
        ]
        for stat in Stat.allCases.dropFirst(7) where abs(s[stat]) >= 0.05 && !stat.isShared { rows.append((stat, Numbers.signedPercent(s[stat]))) }
        return VStack(alignment: .leading, spacing: 9) {
            Heading(tr("All their stats", "Toutes ses stats"))
            ForEach(rows, id: \.0) { stat, value in
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(stat.name.text.prefix(1).uppercased() + stat.name.text.dropFirst()).font(Letters.figure(15))
                        Text(stat == .armor ? tr("Physical damage taken is cut by \(guardShare(s[.armor])).", "Réduit de \(guardShare(s[.armor])) les dégâts physiques subis.") : stat == .ward ? tr("All other damage taken is cut by \(guardShare(s[.ward])).", "Réduit de \(guardShare(s[.ward])) tous les autres dégâts subis.") : stat.explanation.text).font(Letters.small).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 10)
                    Text(value).font(Letters.display).fixedSize()
                }
            }
        }
        .slab(padding: 14)
    }
}

struct SkillsPart: View {
    let figure: Figure

    var body: some View {
        Text(tr("Used on their own in battle, as soon as they are ready.", "Utilisés tout seuls en combat, dès qu'ils sont prêts.")).foregroundStyle(Ink.ash)
        ForEach(Array(figure.heroClass.kit.enumerated()), id: \.offset) { i, skill in
            HStack(alignment: .top, spacing: 12) {
                Pixels(skill.icon, size: 48)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Text(skill.name.text).font(Letters.display)
                        Text(SkillSlot(rawValue: i)!.name.text).font(Letters.figure(13)).foregroundStyle(i == 3 ? Ink.lantern : Ink.dust)
                        Spacer(minLength: 0)
                        if skill.cooldown > 0 { Text(tr("Every \(Numbers.decimal(skill.cooldown, 1)) s", "Toutes les \(Numbers.decimal(skill.cooldown, 1)) s")).font(Letters.figure(13)).foregroundStyle(Ink.ash) }
                        Glyph(skill.element.rawValue, size: 14, color: skill.element.color).help(skill.element.name.text)
                    }
                    Text(skill.summary).font(Letters.small).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                }
            }
            .slab()
        }
    }
}

struct TalentsPart: View {
    let store: GameStore
    let hero: Hero

    var body: some View {
        Text(tr("At levels \(HeroClass.talentLevels.map(String.init).joined(separator: ", ")), choose one strength out of three. You can change your mind at any time, for free.", "Aux niveaux \(HeroClass.talentLevels.map(String.init).joined(separator: ", ")), choisis un atout parmi trois. Tu peux changer d'avis à tout moment, gratuitement.")).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
        ForEach(HeroClass.talentLevels.indices, id: \.self) { tier in
            let isOpen = hero.level >= HeroClass.talentLevels[tier], chosen = hero.talents[tier]
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(tr("Level \(HeroClass.talentLevels[tier])", "Niveau \(HeroClass.talentLevels[tier])")).font(Letters.display).foregroundStyle(isOpen ? (chosen == nil ? Ink.lantern : Ink.bone) : Ink.dust)
                    if isOpen, chosen == nil { Text(tr("Choose one", "Choisis-en un")).font(Letters.figure(14)).foregroundStyle(Ink.lantern) }
                    if !isOpen { Image(systemName: "lock.fill").font(.system(size: 9)).foregroundStyle(Ink.dust); Text(tr("\(HeroClass.talentLevels[tier] - hero.level) levels to go", "encore \(HeroClass.talentLevels[tier] - hero.level) niveaux")).font(Letters.figure(14)).foregroundStyle(Ink.dust) }
                }
                HStack(alignment: .top, spacing: 6) {
                    ForEach(hero.heroClass.data.talents[tier].indices, id: \.self) { pick in card(tier, pick, isOpen: isOpen, isOn: isOpen && chosen == pick) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        if hero.level >= HeroClass.talentLevels[3] { masteries }
    }

    private func card(_ tier: Int, _ pick: Int, isOpen: Bool, isOn: Bool) -> some View {
        let talent = hero.heroClass.data.talents[tier][pick]
        return Button { store.chooseTalent(pick, tier: tier, hero: hero.id) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(talent.name.text).font(Letters.display).fixedSize(horizontal: false, vertical: true)
                if isOpen, hero.talents[tier] == nil, StewardMind.talent(hero, tier: tier) == pick { AdviceTag() }
                ForEach(Array(talent.perks.enumerated()), id: \.offset) { _, perk in
                    Text(perk.text(kit: hero.heroClass.kit)).font(Letters.small).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .slab(isOn ? Ink.ledge : Ink.slab, edge: isOn ? Ink.lantern : .clear, padding: 10)
            .opacity(isOpen ? 1 : 0.4)
        }
        .buttonStyle(.block)
        .disabled(!isOpen)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var masteries: some View {
        VStack(alignment: .leading, spacing: 7) {
            Heading(tr("Mastery", "Maîtrise")) {
                Text(tr("\(hero.masteryLeft) to place", "\(hero.masteryLeft) à placer")).font(Letters.figure(14)).foregroundStyle(hero.masteryLeft > 0 ? Ink.lantern : Ink.ash)
                Button(tr("Reset", "Reprendre")) { store.resetMasteries(hero: hero.id) }.buttonStyle(.stone(.quiet)).disabled(hero.masteryUsed == 0)
            }
            ForEach(Mastery.allCases, id: \.self) { mastery in
                let points = hero.masteries[mastery.rawValue] ?? 0
                HStack {
                    Text(mastery.name.text).font(Letters.display).frame(width: 78, alignment: .leading)
                    Text(mastery.perks.map { $0.scaled(Double(max(1, points))).text() }.joined(separator: ", ")).font(Letters.small).foregroundStyle(points > 0 ? Ink.ash : Ink.dust).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer()
                    Text("\(points)").font(Letters.number)
                    Button("+") { store.addMastery(mastery, hero: hero.id) }.buttonStyle(.stone).disabled(hero.masteryLeft == 0)
                }
            }
            Text(tr("One point every ten levels, without end. Those you leave are placed for you.", "Un point tous les dix niveaux, sans fin. Ceux que tu laisses sont placés pour toi.")).font(Letters.small).foregroundStyle(Ink.dust)
        }
        .slab(padding: 14)
    }
}
