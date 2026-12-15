import HeroRules
import SwiftUI
import UniformTypeIdentifiers

struct SettingsPage: View {
    let store: AccountStore
    @Bindable var settings: AppSettings
    var updater = Updater()
    var limits = LimitKeeper()
    @Environment(Navigator.self) private var navigator
    @State private var startsAtLogin = LoginItem.isEnabled
    @State private var message: String?
    @State private var name = ""

    var body: some View {
        PageFrame(title: tr("Settings", "Réglages")) {
            InfoSection(text: tr("The steward", "L'intendant"), topic: .steward)
            Button { navigator.go(.places, .programme) } label: {
                KitRow(title: tr("The programme", "Le programme"), detail: tr("What it does with energy and keys while you work: where to fight, what to sell, what to rank up.", "Ce qu'il fait de l'énergie et des clés pendant que tu travailles : où combattre, quoi vendre, qui faire monter.")) {
                    KitIcon(symbol: "gearshape.2.fill", size: 34)
                } trail: { chevron }
                .kitCard().contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            section(tr("Notifications", "Notifications")) {
                toggle(tr("Heroes and finds", "Héros et trouvailles"), tr("Epic heroes and better, legendary gear, stars, ascensions, missions", "Héros épiques et mieux, équipement légendaire, étoiles, ascensions, missions"), $settings.tellsFinds)
                divider
                toggle(tr("Progress", "Progression"), tr("A chapter cleared, a new arena league", "Un chapitre terminé, une nouvelle ligue d'Arène"), $settings.tellsFights)
                divider
                toggle(tr("My limits", "Mes limites"), tr("At \(Int(LimitAlarm.first))%, then at \(Int(LimitAlarm.last))%, if you show them", "À \(Int(LimitAlarm.first)) %, puis à \(Int(LimitAlarm.last)) %, si tu les affiches"), $settings.tellsLimits)
            }
            section(tr("Tokens", "Tokens")) {
                toggle(tr("Show my official limits", "Afficher mes limites officielles"), tr("Uses the logins of your tools, in your keychain for Claude Code, to ask for them and nothing else", "Se sert des connexions de tes outils, dans ton trousseau pour Claude Code, pour les demander et rien d'autre"), Binding { settings.readsLimits } set: { isOn in
                    settings.readsLimits = isOn
                    if isOn { Task { await limits.refresh(byHand: true) } } else { limits.forget() }
                })
                divider
                Button { navigator.open(.accounts) } label: {
                    KitRow(title: tr("Claude accounts and keys", "Comptes Claude et clés"), detail: tr("A key each, so that macOS stops asking", "Une clé chacun, pour que macOS ne demande plus rien")) { EmptyView() } trail: { chevron }
                        .padding(.vertical, 10).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            section(tr("Menu bar", "Barre de menu")) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(tr("Shown next to the hero", "Affiché à côté du héros")).font(Kit.strong)
                    Choice(options: [(AppSettings.MenuText.depth, tr("Place", "Position")), (.tokens, tr("Tokens", "Tokens")), (.both, tr("Both", "Les deux")), (.none, tr("Nothing", "Rien"))], selection: $settings.menuText)
                }
                .padding(.vertical, 10)
                divider
                toggle(tr("My 5-hour limit", "Ma limite sur 5 heures"), tr("Of the account you worked with last, if you show your limits", "Celle du compte utilisé en dernier, si tu affiches tes limites"), $settings.showsLimitInMenu)
                divider
                toggle(tr("Animated hero", "Héros animé"), tr("Runs while your tools are working", "Court pendant que tes outils travaillent"), $settings.animatesMenu)
                divider
                toggle(tr("Open at login", "Ouvrir à la connexion"), nil, Binding(get: { startsAtLogin }, set: { on in
                    do { try LoginItem.setEnabled(on) } catch { message = tr("Could not change it: \(error.localizedDescription)", "Impossible de le changer : \(error.localizedDescription)") }
                    startsAtLogin = LoginItem.isEnabled
                }))
            }
            section(tr("Account and save", "Compte et sauvegarde")) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        TextField(store.account.name, text: $name).textFieldStyle(.plain).font(Kit.body)
                            .padding(.horizontal, 12).frame(height: 30)
                            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Kit.raised))
                            .onSubmit(rename)
                            .accessibilityLabel(tr("Guild's name", "Nom de la guilde"))
                        Button(tr("Rename", "Renommer"), action: rename).buttonStyle(.kitQuiet).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    Choice(options: Language.allCases.map { ($0, $0.label) }, selection: $settings.language)
                    HStack(spacing: 8) {
                        Button(tr("Export the save", "Exporter la sauvegarde"), action: export).buttonStyle(.stone(.plain, wide: true))
                        Button(tr("Import a save", "Importer une sauvegarde"), action: restore).buttonStyle(.stone(.plain, wide: true))
                    }
                    Text(tr("A copy is kept each day, the last \(SaveFile.backupsKept).", "Une copie est gardée chaque jour, les \(SaveFile.backupsKept) dernières.")).font(Kit.small).foregroundStyle(.secondary)
                    if let message { Text(message).font(Kit.small).fixedSize(horizontal: false, vertical: true) }
                }
                .padding(.vertical, 12)
            }
            section("HeroTokenBar \(AppInfo.version)") {
                VStack(alignment: .leading, spacing: 10) {
                    UpdateCard(updater: updater, isFull: true)
                    HStack(spacing: 8) {
                        Button(tr("Look for an update", "Chercher une mise à jour")) { Task { await updater.check() } }.buttonStyle(.stone(.plain, wide: true))
                        Button(tr("What's new", "Quoi de neuf")) { navigator.open(.news) }.buttonStyle(.stone(.plain, wide: true))
                    }
                }
                .padding(.vertical, 12)
                divider
                toggle(tr("Look for updates by itself", "Chercher les mises à jour tout seul"), tr("Asks GitHub every six hours. You choose when to install.", "Demande à GitHub toutes les six heures. Tu choisis quand installer."), $settings.checksUpdates)
            }
            Text(tr("Heroes and places: art released by Counterplay Games in the OpenDuelyst project (CC0). Fonts: Marcellus and Barlow Condensed, SIL Open Font License.",
                    "Héros et lieux : dessins libérés par Counterplay Games dans le projet OpenDuelyst (CC0). Polices : Marcellus et Barlow Condensed, licence SIL Open Font."))
                .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button(tr("Quit HeroTokenBar", "Quitter HeroTokenBar")) { NSApp.terminate(nil) }.buttonStyle(.stone(.plain, wide: true))
        }
    }

    private var chevron: some View { Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary) }

    private var divider: some View { Divider().opacity(0.5) }

    /// A block: its title above, its rows in a card.
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            KitSection(text: title)
            VStack(alignment: .leading, spacing: 0) { content() }
                .padding(.horizontal, Kit.padding).padding(.vertical, 2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: Kit.radius, style: .continuous).fill(Kit.card))
                .overlay(RoundedRectangle(cornerRadius: Kit.radius, style: .continuous).strokeBorder(Kit.hairline))
        }
        .padding(.top, 4)
    }

    /// A setting on or off: its words, and a switch in the action's blue.
    private func toggle(_ title: String, _ line: String?, _ value: Binding<Bool>) -> some View {
        Button { value.wrappedValue.toggle() } label: {
            KitRow(title: title, detail: line) { EmptyView() } trail: {
                ZStack(alignment: value.wrappedValue ? .trailing : .leading) {
                    Capsule().fill(value.wrappedValue ? Kit.action : Kit.raised)
                    Circle().fill(Color.white).frame(width: 18, height: 18).padding(2)
                }
                .frame(width: 38, height: 22)
            }
            .padding(.vertical, 10)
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
        panel.nameFieldStringValue = "HeroTokenBar \(Moment.of(Date()).day).json"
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
            message = tr("Welcome back, \(store.account.name). The game it replaces was copied first.", "Bon retour, \(store.account.name). La partie remplacée a d'abord été copiée.")
        } catch { message = tr("This file is not a HeroTokenBar save. Nothing changed.", "Ce fichier n'est pas une sauvegarde HeroTokenBar. Rien n'a changé.") }
    }
}

enum AppInfo {
    static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
}
