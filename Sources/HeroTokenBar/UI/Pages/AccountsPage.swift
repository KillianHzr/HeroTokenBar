import SwiftUI

/// Every Claude account of this Mac and its key: with one, its limits are read without ever asking for the keychain.
struct AccountsPage: View {
    let limits: LimitKeeper
    let settings: AppSettings
    let meter: TokenMeter

    var body: some View {
        PageFrame(title: tr("Claude accounts", "Comptes Claude"), purpose: tr("Give an account its key, and its limits are read by themselves: macOS never asks you for the keychain again.", "Donne sa clé à un compte, et ses limites se lisent toutes seules : macOS ne te redemande plus l'accès au trousseau.")) {
            KitSection(text: tr("Accounts of this Mac", "Comptes de ce Mac"), trailing: "\(limits.seats.count)")
            if limits.seats.isEmpty {
                KitRow(title: tr("No Claude account found", "Aucun compte Claude trouvé"), detail: tr("Sign in to Claude Code once, or add its folder below.", "Connecte-toi une fois à Claude Code, ou ajoute son dossier plus bas.")) {
                    KitIcon(symbol: "person.crop.circle.badge.questionmark", color: .secondary)
                } trail: { EmptyView() }
                .kitCard()
            }
            ForEach(limits.seats) { SeatCard(seat: $0, limits: limits, settings: settings) }
            help
            folders
        }
        .task { await limits.findSeats() }
    }

    private var help: some View {
        VStack(alignment: .leading, spacing: 8) {
            KitSection(text: tr("Where is the key?", "Où trouver la clé ?")).padding(.top, 4)
            VStack(alignment: .leading, spacing: 10) {
            step(1, tr("In your browser, open claude.ai, signed in to the right account.", "Dans ton navigateur, ouvre claude.ai, connecté au bon compte."))
            step(2, tr("Open the developer tools (⌥⌘I), then Application in Chrome, Storage in Safari and Firefox, then Cookies and claude.ai.", "Ouvre les outils de développement (⌥⌘I), puis Application dans Chrome, Stockage dans Safari et Firefox, puis Cookies et claude.ai."))
            step(3, tr("Copy the value of sessionKey: it starts with sk‑ant‑sid. Paste it above.", "Copie la valeur de sessionKey : elle commence par sk‑ant‑sid. Colle-la plus haut."))
            Button(tr("Open claude.ai", "Ouvrir claude.ai")) { NSWorkspace.shared.open(URL(string: "https://claude.ai")!) }.buttonStyle(.stone(.plain, wide: true))
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Image(systemName: "lock.fill").font(.system(size: 10)).foregroundStyle(.secondary)
                Text(tr("It is worth a password: whoever has it has your Claude account. It stays in a file only you can read on this Mac, and only goes to claude.ai. Signing out of claude.ai kills it.",
                        "Elle vaut un mot de passe : qui l'a entre dans ton compte Claude. Elle reste dans un fichier que toi seul peux lire sur ce Mac, et ne part que vers claude.ai. Te déconnecter de claude.ai la rend inutilisable."))
                    .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            }
            .kitCard()
        }
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Text("\(number)").font(Kit.figure(11)).foregroundStyle(.white).frame(width: 20, height: 20).background(Kit.action, in: Circle())
            Text(text).font(Kit.body).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var added: [String] { settings.claudeFolders.split(whereSeparator: \.isNewline).map(String.init) }

    private var folders: some View {
        VStack(alignment: .leading, spacing: 8) {
            KitSection(text: tr("An account is missing?", "Il manque un compte ?")).padding(.top, 4)
            VStack(alignment: .leading, spacing: 10) {
            Text(tr("The folders named ~/.claude-something are found by themselves. If you keep one elsewhere (CLAUDE_CONFIG_DIR), add it: its limits and its tokens will count.",
                    "Les dossiers nommés ~/.claude-quelquechose sont trouvés tout seuls. Si tu en gardes un ailleurs (CLAUDE_CONFIG_DIR), ajoute-le : ses limites et ses tokens compteront."))
                .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            ForEach(added, id: \.self) { path in
                HStack {
                    Text(path).font(Kit.body).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button(tr("Take away", "Retirer")) { change(added.filter { $0 != path }) }.buttonStyle(.kitQuiet)
                }
            }
            Button(tr("Add a folder", "Ajouter un dossier"), action: pick).buttonStyle(.stone(.plain, wide: true))
            }
            .kitCard()
        }
    }

    private func pick() {
        let panel = NSOpenPanel()
        (panel.canChooseDirectories, panel.canChooseFiles, panel.showsHiddenFiles) = (true, false, true)
        panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let path = (url.path as NSString).abbreviatingWithTildeInPath
        if !added.contains(path) { change(added + [path]) }
    }

    private func change(_ paths: [String]) {
        settings.claudeFolders = paths.joined(separator: "\n")
        Task {
            await limits.findSeats()
            await meter.accountsChanged()
            await limits.refresh(byHand: false, tool: "claude_code")
        }
    }
}

/// One account: whose it is, and its key.
private struct SeatCard: View {
    let seat: ClaudeSeat
    let limits: LimitKeeper
    let settings: AppSettings
    @State private var pasted = ""
    @State private var isWorking = false
    @State private var isChanging = false
    @State private var trouble: String?
    @State private var organizations: [SessionKeyOrganization] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(seat.title).font(Kit.title(15)).lineLimit(1).truncationMode(.middle)
                    if seat.place != seat.title { Text(seat.place).font(Kit.small).foregroundStyle(.secondary).lineLimit(1) }
                }
                Spacer(minLength: 8)
                badge
            }
            if seat.key != .saved || isChanging {
                HStack(spacing: 8) {
                    SecureField("sk-ant-sid...", text: $pasted).textFieldStyle(.plain).font(Kit.body).padding(.horizontal, 12).frame(height: 30).background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Kit.raised)).onSubmit(save)
                        .accessibilityLabel(tr("Key of \(seat.title)", "Clé de \(seat.title)"))
                    Button(isWorking ? tr("Checking...", "Vérification...") : tr("Save", "Enregistrer"), action: save).buttonStyle(.kit).disabled(pasted.isEmpty || isWorking)
                }
            }
            if seat.key != .none {
                HStack(spacing: 8) {
                    if seat.key == .saved { Button(isChanging ? tr("Keep the one I have", "Garder celle que j'ai") : tr("Change the key", "Changer la clé")) { isChanging.toggle(); pasted = ""; trouble = nil }.buttonStyle(.kitQuiet) }
                    Button(tr("Take the key away", "Retirer la clé")) {
                        (organizations, pasted, trouble) = ([], "", nil)
                        Task { await limits.clearSessionKey(folder: seat.folder) }
                    }
                    .buttonStyle(.kitQuiet)
                }
            }
            if organizations.count > 1 {
                VStack(alignment: .leading, spacing: 6) {
                    Text(tr("Which organization's limits?", "Les limites de quelle organisation ?")).font(Kit.strong)
                    ForEach(organizations) { one in
                        Button { Task { try? await limits.choose(organization: one.id, folder: seat.folder) } } label: {
                            HStack(spacing: 8) {
                                Image(systemName: one.id == seat.organization ? "largecircle.fill.circle" : "circle").foregroundStyle(one.id == seat.organization ? Kit.action : Color.secondary)
                                Text(one.name).font(Kit.body).lineLimit(1)
                                Spacer()
                                if !one.hasUsageData { Text(tr("never used", "jamais utilisée")).font(Kit.small).foregroundStyle(.secondary) }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityAddTraits(one.id == seat.organization ? .isSelected : [])
                    }
                }
            }
            if let trouble { HStack(alignment: .firstTextBaseline, spacing: 6) { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 10)); Text(trouble).foregroundStyle(.primary).fixedSize(horizontal: false, vertical: true) }.font(Kit.small).foregroundStyle(Kit.worse) }
        }
        .kitCard()
        .task(id: seat.key) { if seat.key == .saved, organizations.isEmpty { organizations = (try? await limits.organizations(folder: seat.folder)) ?? [] } }
    }

    private var badge: some View {
        let (symbol, text, color): (String, String, Color) = switch seat.key {
        case .saved: ("checkmark.circle.fill", tr("Key saved", "Clé enregistrée"), Kit.better)
        case .refused: ("exclamationmark.triangle.fill", tr("Key refused", "Clé refusée"), Kit.worse)
        case .none: ("key.slash", tr("No key", "Sans clé"), Color.secondary)
        }
        return HStack(spacing: 5) { Image(systemName: symbol).font(.system(size: 10)); Text(text).font(.system(size: 11, weight: .semibold)) }.foregroundStyle(color).padding(.horizontal, 9).frame(height: 22).background(Kit.raised, in: Capsule()).fixedSize()
    }

    private func save() {
        guard !pasted.isEmpty, !isWorking else { return }
        (isWorking, trouble) = (true, nil)
        // A key is only of use to the limits.
        settings.readsLimits = true
        Task {
            do {
                try await limits.saveSessionKey(pasted, folder: seat.folder)
                // Never kept on the screen once it is safe.
                (pasted, isChanging) = ("", false)
                organizations = (try? await limits.organizations(folder: seat.folder)) ?? []
            } catch { trouble = SeatCard.text(error) }
            isWorking = false
        }
    }

    static func text(_ error: any Error) -> String {
        switch error as? LimitsError {
        case .sessionKeyMalformed: tr("This is not a claude.ai key: it starts with sk‑ant‑sid.", "Ce n'est pas une clé claude.ai : elle commence par sk‑ant‑sid.")
        case .sessionKeyInvalid, .httpStatus(401): tr("claude.ai refuses this key. Copy it again, signed in to this account.", "claude.ai refuse cette clé. Recopie-la, connecté à ce compte.")
        case .sessionKeyNoOrganization: tr("This key works, but its account has no limits to read.", "Cette clé marche, mais son compte n'a pas de limites à lire.")
        case .rateLimited: tr("claude.ai is asked too often. Try again in a few minutes.", "claude.ai reçoit trop de demandes. Réessaie dans quelques minutes.")
        default: tr("claude.ai did not answer. Try again later.", "claude.ai n'a pas répondu. Réessaie plus tard.")
        }
    }
}
