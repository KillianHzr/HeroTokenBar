import SwiftUI
import UniformTypeIdentifiers

struct SettingsPage: View {
    let store: GameStore
    @Bindable var settings: AppSettings
    var updater = Updater()
    var limits = LimitKeeper()
    @Environment(Navigator.self) private var navigator
    @State private var startsAtLogin = LoginItem.isEnabled
    @State private var message: String?
    @State private var name = ""

    var body: some View {
        PageFrame(title: tr("Settings", "Réglages"), scene: "hall") {
            section(tr("Autopilot", "Pilote automatique"), topic: .autopilot) {
                toggle(tr("Choose for me if I take too long", "Choisir à ma place si je tarde"), tr("Talents, relics and blessings. Flames always wait for you.", "Talents, reliques et bénédictions. Les flammes, elles, t'attendent toujours."), steward(\.decides))
                if store.guild.steward.decides {
                    labelled(tr("After how long?", "Au bout de combien de temps ?")) { Choice(options: [(0.0, tr("At once", "Aussitôt")), (4, "4 h"), (12, "12 h"), (24, tr("1 day", "1 jour")), (72, tr("3 days", "3 jours"))], selection: steward(\.patience)) }
                }
                labelled(tr("Path taken when I have not chosen", "Chemin pris quand je n'ai pas choisi")) { Choice(options: Stance.allCases.map { ($0, $0.name.text) }, selection: steward(\.stance)) }
                toggle(tr("Put on better items by themselves", "Équiper tout seuls les meilleurs objets"), tr("As soon as they are found", "Dès qu'ils sont trouvés"), steward(\.equips))
                toggle(tr("Pick the best team at each camp", "Choisir la meilleure équipe à chaque camp"), tr("Turns off when you change the team yourself", "Se coupe quand tu changes l'équipe toi-même"), steward(\.composes))
                labelled(tr("Recycle finds that help nobody", "Recycler les trouvailles qui n'aident personne")) {
                    Choice(options: [(Rarity?.none, tr("Never", "Jamais")), (.common, tr("Common", "Communes")), (.fine, tr("+ fine", "+ soignées")), (.rare, tr("+ rare", "+ rares"))], selection: steward(\.salvages))
                }
                Button(tr("Choose everything for me now", "Tout choisir à ma place maintenant")) { store.settleAll() }.buttonStyle(.stone(.plain, wide: true))
            }
            section(tr("Notifications", "Notifications")) {
                toggle(tr("When I have something to choose", "Quand j'ai quelque chose à choisir"), tr("A talent, a relic, a precious flame", "Un talent, une relique, une flamme précieuse"), $settings.tellsChoices)
                toggle(tr("Great finds", "Belles trouvailles"), tr("Legendary gear, rare creatures and their variants", "Objets légendaires, créatures rares et leurs variantes"), $settings.tellsFinds)
                toggle(tr("Victories and defeats", "Victoires et défaites"), tr("A boss ahead, beaten, or too strong", "Un boss en vue, vaincu, ou trop fort"), $settings.tellsFights)
                toggle(tr("My limits", "Mes limites"), tr("At \(Int(LimitAlarm.first))%, then at \(Int(LimitAlarm.last))%, if you show them", "À \(Int(LimitAlarm.first)) %, puis à \(Int(LimitAlarm.last)) %, si tu les affiches"), $settings.tellsLimits)
            }
            section(tr("Tokens", "Tokens")) {
                toggle(tr("Show my official limits", "Afficher mes limites officielles"), tr("Uses the logins of your tools, in your keychain for Claude Code, to ask for them and nothing else", "Se sert des connexions de tes outils, dans ton trousseau pour Claude Code, pour les demander et rien d'autre"), Binding { settings.readsLimits } set: { isOn in
                    settings.readsLimits = isOn
                    if isOn { Task { await limits.refresh(byHand: true) } } else { limits.forget() }
                })
                Button { navigator.open(.accounts) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 0) { Text(tr("Claude accounts and keys", "Comptes Claude et clés")); Text(tr("A key each, so that macOS stops asking", "Une clé chacun, pour que macOS ne demande plus rien")).font(Letters.small).foregroundStyle(Ink.ash) }
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.lantern)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            section(tr("Menu bar", "Barre de menu")) {
                labelled(tr("Shown next to the hero", "Affiché à côté du héros")) { Choice(options: [(AppSettings.MenuText.depth, tr("Place", "Position")), (.tokens, tr("Tokens", "Tokens")), (.both, tr("Both", "Les deux")), (.none, tr("Nothing", "Rien"))], selection: $settings.menuText) }
                toggle(tr("My 5-hour limit", "Ma limite 5 heures"), tr("Of the account you worked with last, if you show your limits", "Celle du compte utilisé en dernier, si tu affiches tes limites"), $settings.showsLimitInMenu)
                toggle(tr("Animated hero", "Héros animé"), tr("Runs while your tools are working", "Court pendant que tes outils travaillent"), $settings.animatesMenu)
                toggle(tr("Open at login", "Ouvrir à la connexion"), nil, Binding(get: { startsAtLogin }, set: { on in
                    do { try LoginItem.setEnabled(on) } catch { message = tr("Could not change it: \(error.localizedDescription)", "Impossible de le changer : \(error.localizedDescription)") }
                    startsAtLogin = LoginItem.isEnabled
                }))
            }
            section(tr("Citadel and save", "Citadelle et sauvegarde")) {
                HStack {
                    TextField(store.guild.name, text: $name).textFieldStyle(.plain).padding(.horizontal, 12).frame(height: 30).background(Ink.ledge, in: Capsule()).onSubmit(rename)
                    Button(tr("Rename", "Renommer"), action: rename).buttonStyle(.stone).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                Choice(options: Language.allCases.map { ($0, $0.label) }, selection: $settings.language)
                HStack {
                    Button(tr("Export the save", "Exporter la sauvegarde"), action: export).buttonStyle(.stone(.plain, wide: true))
                    Button(tr("Import a save", "Importer une sauvegarde"), action: restore).buttonStyle(.stone(.plain, wide: true))
                }
                Text(tr("A copy is kept each day, the last \(SaveFile.backupsKept).", "Une copie est gardée chaque jour, les \(SaveFile.backupsKept) dernières.")).font(Letters.small).foregroundStyle(Ink.dust)
                if let message { Text(message).font(Letters.small).foregroundStyle(Ink.lantern).fixedSize(horizontal: false, vertical: true) }
            }
            section("HeroTokenBar \(AppInfo.version)") {
                UpdateCard(updater: updater, isFull: true)
                HStack {
                    Button(tr("Look for an update", "Chercher une mise à jour")) { Task { await updater.check() } }.buttonStyle(.stone(.plain, wide: true))
                    Button(tr("What's new", "Quoi de neuf")) { navigator.open(.news) }.buttonStyle(.stone(.plain, wide: true))
                }
                toggle(tr("Look for updates by itself", "Chercher les mises à jour tout seul"), tr("Asks GitHub every six hours. You choose when to install.", "Demande à GitHub toutes les six heures. Tu choisis quand installer."), $settings.checksUpdates)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("Heroes, creatures and places: art released by Counterplay Games in the OpenDuelyst project (CC0). Items: Dungeon Crawl Stone Soup tiles (CC0). Letters: Marcellus and Barlow Condensed, SIL Open Font License.",
                        "Héros, créatures et lieux : dessins libérés par Counterplay Games dans le projet OpenDuelyst (CC0). Objets : tuiles de Dungeon Crawl Stone Soup (CC0). Lettres : Marcellus et Barlow Condensed, licence SIL Open Font."))
                    .font(Letters.small).foregroundStyle(Ink.dust).fixedSize(horizontal: false, vertical: true)
            }
            Button(tr("Quit HeroTokenBar", "Quitter HeroTokenBar")) { NSApp.terminate(nil) }.buttonStyle(.stone(.plain, wide: true))
        }
    }

    private func steward<Value>(_ path: WritableKeyPath<Steward, Value>) -> Binding<Value> {
        Binding(get: { store.guild.steward[keyPath: path] }, set: { value in store.setSteward { $0[keyPath: path] = value } })
    }

    private func section<Content: View>(_ title: String, topic: Topic? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) { HStack(spacing: 2) { Text(title).font(Letters.heading); if let topic { InfoButton(topic) } }; content() }.slab(padding: 14)
    }

    private func labelled(_ title: String, @ViewBuilder content: () -> some View) -> some View { VStack(alignment: .leading, spacing: 6) { Text(title); content() } }

    /// What is recycled on the spot, in words.
    static func recycling(_ limit: Rarity?) -> String {
        switch limit {
        case nil: tr("Off: you recycle by hand", "Coupé : tu recycles à la main")
        case .common: tr("Common finds that help nobody", "Les trouvailles communes qui n'aident personne")
        case .fine: tr("Finds that help nobody, up to fine", "Les trouvailles qui n'aident personne, jusqu'à soignées")
        default: tr("Finds that help nobody, up to rare", "Les trouvailles qui n'aident personne, jusqu'à rares")
        }
    }

    private func toggle(_ title: String, _ line: String?, _ value: Binding<Bool>) -> some View {
        Button { value.wrappedValue.toggle() } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 0) { Text(title); if let line { Text(line).font(Letters.small).foregroundStyle(Ink.ash) } }
                Spacer()
                ZStack(alignment: value.wrappedValue ? .trailing : .leading) {
                    Capsule().fill(value.wrappedValue ? Ink.lantern : Ink.ledge)
                    Circle().fill(value.wrappedValue ? Ink.pit : Ink.ash).frame(width: 16, height: 16).padding(3)
                }
                .frame(width: 40, height: 22)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(value.wrappedValue ? tr("On", "Activé") : tr("Off", "Désactivé"))
        .accessibilityAddTraits(.isToggle)
    }

    private func rename() {
        store.rename(name)
        name = ""
    }

    private func export() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "HeroTokenBar \(Delver.day(Date())).json"
        panel.allowedContentTypes = [.json]
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try store.exportData().write(to: url, options: .atomic)
            message = tr("Saved to \(url.lastPathComponent).", "Enregistré dans \(url.lastPathComponent).")
        } catch { message = tr("Could not write it: \(error.localizedDescription)", "Écriture impossible : \(error.localizedDescription)") }
    }

    private func restore() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try store.restore(Data(contentsOf: url))
            message = tr("Welcome back, \(store.guild.name). The game it replaces was copied first.", "Bon retour, \(store.guild.name). La partie remplacée a d'abord été copiée.")
        } catch SaveFile.Failure.older {
            message = tr("This game comes from before version 2: its heroes are no more. Nothing changed.", "Cette partie date d'avant la version 2 : ses héros n'existent plus. Rien n'a changé.")
        } catch { message = tr("This file is not a HeroTokenBar save. Nothing changed.", "Ce fichier n'est pas une sauvegarde HeroTokenBar. Rien n'a changé.") }
    }
}

enum AppInfo {
    static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
}
