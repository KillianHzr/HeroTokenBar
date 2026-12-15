import HeroRules
import SwiftUI

/// One venue's team, as the steward composes it: the strongest allowed, the pinned heroes first. The player may pin a hero
/// (it stays whatever its power) or unpin it; nothing else to set.
struct TeamPage: View {
    let store: AccountStore
    let key: String
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let team = TeamKey(key), account = store.account
        // The steward composes every team but training at each of its rounds: shown as it will be, pins counted at once.
        let seated = team.heroes(team.isTraining ? account.teams[key] ?? [] : team.composed(account), in: account)
        PageFrame(title: team.name, purpose: team.purpose, topic: team.topic) {
            seats(team, seated)
            if team.isTraining { training } else { roster(team, seated) }
        }
    }

    private var pins: [String] { store.account.pins[key] ?? [] }

    // MARK: The team

    /// A card's width so that the seats fill the card's inside (392) exactly, 8 between.
    private func width(_ team: TeamKey) -> CGFloat { team.seats >= 5 ? 72 : HeroesPage.card }

    private func seats(_ team: TeamKey, _ seated: [Hero]) -> some View {
        let w = width(team), account = store.account
        return VStack(alignment: .leading, spacing: 12) {
            KitSection(text: team.isTraining ? tr("In training", "À l'entraînement") : tr("The team", "L'équipe"), trailing: "\(seated.count) / \(team.seats)")
            if team.isTraining {
                ForEach(seated) { hero in trainee(hero) }
                if seated.isEmpty {
                    Text(tr("Nobody in training: every hero is at its cap.", "Personne à l'entraînement : tous les héros sont à leur maximum.")).font(Kit.small).foregroundStyle(.secondary)
                }
            } else {
                HStack(alignment: .top, spacing: 8) {
                    ForEach(0..<team.seats, id: \.self) { k in
                        if k < seated.count { seat(seated[k], team, leads: k == 0, width: w) } else { empty(team, width: w) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !team.isTraining {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(tr("Power", "Puissance").uppercased()).font(Kit.caps).kerning(0.6).foregroundStyle(.secondary)
                    Text(seated.isEmpty ? "0" : Numbers.full(Int(team.total(seated, in: account)))).font(Kit.figure(20))
                    Spacer(minLength: 6)
                    if !pins.isEmpty {
                        Button(tr("Unpin all", "Tout désépingler")) { store.pin(key, []); store.setTeam(key, team.composed(store.account)) }.buttonStyle(.kitQuiet)
                    }
                }
                if let line = team.leadLine(seated.first) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: "crown.fill").font(.system(size: 10)).foregroundStyle(line.applies ? Kit.gold : Color.secondary).frame(width: 14)
                        Text(line.text).font(Kit.small).foregroundStyle(line.applies ? Color.primary : Color.secondary).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        InfoButton(.leader).padding(.vertical, -5)
                    }
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "gearshape.2.fill").font(.system(size: 10)).foregroundStyle(.secondary).frame(width: 14)
                Text(team.isTraining ? tr("The steward trains the heroes built first, then the rarest still growing: they learn all the campaign's experience.",
                                          "L'intendant entraîne les héros construits en premier, puis les plus rares qui grandissent encore : ils apprennent toute l'expérience de la campagne.")
                                     : tr("The steward picks the strongest; pinned heroes stay.", "L'intendant prend les plus forts ; les héros épinglés restent."))
                    .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
        .kitCard()
    }

    private func seat(_ hero: Hero, _ team: TeamKey, leads: Bool, width: CGFloat) -> some View {
        let isPinned = pins.contains(hero.id)
        return VStack(spacing: 4) {
            Button { navigator.open(.hero(hero.id)) } label: { HeroCard(hero: hero, width: width, badge: leads ? tr("Leader", "Chef") : nil, isSelected: isPinned) }
                .buttonStyle(.plain).help(tr("See this hero", "Voir ce héros"))
            if !team.isTraining {
                Button { toggle(hero.id, team) } label: {
                    HStack(spacing: 3) {
                        Image(systemName: isPinned ? "pin.fill" : "pin").font(.system(size: 9, weight: .bold))
                        Text(isPinned ? tr("Pinned", "Épinglé") : tr("Pin", "Épingler")).font(.system(size: 10.5, weight: .semibold))
                    }
                    .foregroundStyle(isPinned ? Color.white : Color.secondary).lineLimit(1).fixedSize()
                    .padding(.horizontal, 8).frame(height: 22)
                    .background(Capsule().fill(isPinned ? Kit.action : Kit.raised)).contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help(isPinned ? tr("Unpin: the steward may put someone stronger here", "Désépingler : l'intendant pourra mettre plus fort") : tr("Pin: it stays in this team whatever its power", "Épingler : il reste dans cette équipe quelle que soit sa puissance"))
            }
        }
        .frame(width: width)
    }

    /// A hero in training: its card, its name, its level on the way to its cap.
    private func trainee(_ hero: Hero) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Button { navigator.open(.hero(hero.id)) } label: { HeroCard(hero: hero, width: 64, showsName: false) }
                .buttonStyle(.plain).help(tr("See this hero", "Voir ce héros"))
            VStack(alignment: .leading, spacing: 7) {
                NameAndRole(data: hero.data)
                MilestoneBar(step: Milestone.level(hero))
                Text(store.account.focus.contains(hero.id) ? tr("Built first", "Construit en premier") : tr("Among the rarest still growing", "Parmi les plus rares qui grandissent encore"))
                    .font(Kit.small).foregroundStyle(.tertiary).lineLimit(1)
            }
        }
    }

    /// A seat nobody may take yet: too few heroes are allowed here.
    private func empty(_ team: TeamKey, width: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return VStack(spacing: 5) {
            Button { navigator.go(.summon) } label: {
                Image(systemName: "plus").font(.system(size: width * 0.22, weight: .semibold)).foregroundStyle(.secondary)
                    .frame(width: width, height: (width * 0.92).rounded() + HeroCard.band)
                    .overlay(shape.strokeBorder(Color.white.opacity(0.2), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])))
                    .contentShape(shape)
            }
            .buttonStyle(.plain)
            .help(team.faction == nil ? tr("A free seat: summon more heroes", "Une place libre : invoque d'autres héros")
                  : tr("A free seat: only heroes of this faction may sit here", "Une place libre : seuls les héros de cette faction s'y assoient"))
            Text(tr("Free", "Libre")).font(.system(size: 11, weight: .medium)).foregroundStyle(.tertiary).frame(width: width, height: width >= HeroCard.named ? 28 : 0, alignment: .top)
        }
    }

    // MARK: Pins

    private func roster(_ team: TeamKey, _ seated: [Hero]) -> some View {
        let account = store.account, pins = pins, seatedIDs = Set(seated.map(\.id))
        let pool = account.heroes.filter(team.admits), others = pool.filter { !seatedIDs.contains($0.id) }
        let power = team.powers(others, in: account)
        let sorted = others.sorted { (power[$0.id] ?? 0, $0.id) > (power[$1.id] ?? 0, $1.id) }
        let isFull = pins.count >= team.seats
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                KitSection(text: team.faction.map { f in tr("Other \(Faction.byID[f]?.name.en ?? f) heroes", "Autres héros \(Faction.byID[f]?.name.fr ?? f)") } ?? tr("The others", "Les autres"),
                           trailing: tr("\(pins.count) of \(team.seats) pinned", "\(pins.count) \(pins.count > 1 ? "épinglés" : "épinglé") sur \(team.seats)"))
            }
            if pool.isEmpty {
                HStack(spacing: 8) {
                    Text(tr("Nobody may go yet: only heroes of this faction.", "Personne ne peut y aller : seulement les héros de cette faction.")).font(Kit.small).foregroundStyle(.secondary)
                    Spacer(minLength: 6)
                    Button(tr("Summon", "Invoquer")) { navigator.go(.summon) }.buttonStyle(.kit)
                }
            } else if others.isEmpty {
                Text(tr("Every hero allowed here is in the team.", "Tous les héros admis ici sont dans l'équipe.")).font(Kit.small).foregroundStyle(.secondary)
            } else {
                Text(isFull ? tr("Every seat is pinned: unpin one above to pin another.", "Toutes les places sont épinglées : désépingles-en une plus haut pour en épingler un autre.")
                            : tr("Click a hero to pin it: it takes the place of the weakest hero not pinned.", "Touche un héros pour l'épingler : il prend la place du plus faible non épinglé."))
                    .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                LazyVGrid(columns: HeroesPage.columns, alignment: .leading, spacing: 10) {
                    ForEach(sorted) { hero in
                        Button { toggle(hero.id, team) } label: { HeroCard(hero: hero, width: HeroesPage.card).opacity(isFull ? 0.5 : 1) }
                            .buttonStyle(.plain).disabled(isFull)
                            .help(isFull ? tr("Every seat is pinned", "Toutes les places sont épinglées") : tr("Pin in this team", "Épingler dans cette équipe"))
                    }
                }
                .padding(.top, 2)
            }
        }
        .kitCard()
    }

    /// Pins or unpins a hero, and seats the team as the steward will.
    private func toggle(_ id: String, _ team: TeamKey) {
        var pins = pins
        if let k = pins.firstIndex(of: id) { pins.remove(at: k) } else if pins.count < team.seats { pins.append(id) } else { return }
        store.pin(key, pins)
        store.setTeam(key, team.composed(store.account))
    }

    // MARK: Training

    private var training: some View {
        KitRow(title: tr("Train a hero", "Entraîner un héros"),
               detail: tr("Build it first: the steward trains it first.", "Construis-le en premier : l'intendant l'entraîne d'abord.")) {
            KitIcon(symbol: "arrow.up.circle.fill", size: 32)
        } trail: {
            Button(tr("Choose", "Choisir")) { navigator.go(.heroes) }.buttonStyle(.kit)
        }
        .kitCard()
    }
}
