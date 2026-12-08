import SwiftUI

/// A newer version is there: what it brings, and the one button that installs it.
struct UpdateCard: View {
    let updater: Updater
    /// Not only when there is something new: the settings say it all.
    var isFull = false

    var body: some View {
        switch updater.state {
        case .available(let release):
            card(release) { Button(tr("Update", "Mettre à jour")) { Task { await updater.install() } }.buttonStyle(.stone(.main)).fixedSize() }
        case .downloading(let release):
            card(release) { busy(tr("Downloading", "Téléchargement")) }
        case .installing(let release):
            card(release) { busy(tr("Installing", "Installation")) }
        case .failed(let release?, let problem):
            card(release, problem: UpdateCard.words(problem)) { Button(tr("Try again", "Réessayer")) { Task { await updater.install() } }.buttonStyle(.stone(.main)).fixedSize() }
        case .failed(nil, let problem):
            if isFull { line("wifi.exclamationmark", Ink.coal, UpdateCard.words(problem)) }
        case .current:
            if isFull { line("checkmark.circle.fill", Ink.tide, tr("You have the latest version.", "Tu as la dernière version.")) }
        case .checking:
            if isFull { line("arrow.triangle.2.circlepath", Ink.ash, tr("Looking for a new version...", "Recherche d'une nouvelle version...")) }
        case .idle:
            EmptyView()
        }
    }

    private func card(_ release: Release, problem: String? = nil, @ViewBuilder action: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 11) {
                Image(systemName: "arrow.down.circle.fill").font(.system(size: 24)).foregroundStyle(Ink.lantern)
                VStack(alignment: .leading, spacing: 1) {
                    Text(tr("Version \(release.version) is here", "La version \(release.version) est là")).font(Letters.title(18)).lineLimit(1).minimumScaleFactor(0.8)
                    Text(problem ?? tr("The game restarts by itself. Your game stays as it is.", "Le jeu redémarre tout seul. Ta partie reste telle quelle.")).font(.system(size: 12)).foregroundStyle(problem == nil ? Ink.ash : Ink.coal).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                action()
            }
            NoteLines(notes: release.notes[Lang.current] ?? [])
        }
        .slab(Ink.ledge, edge: Ink.lantern, padding: 14)
    }

    private func busy(_ text: String) -> some View { HStack(spacing: 7) { ProgressView().controlSize(.small); Text(text).font(Letters.display).foregroundStyle(Ink.ash) }.fixedSize() }

    private func line(_ symbol: String, _ color: Color, _ text: String) -> some View { HStack(spacing: 7) { Image(systemName: symbol).font(.system(size: 12)).foregroundStyle(color); Text(text).font(.system(size: 12)).foregroundStyle(Ink.ash).fixedSize(horizontal: false, vertical: true) } }

    static func words(_ problem: Updater.Problem) -> String {
        switch problem {
        case .unreachable: tr("GitHub did not answer. Try again later.", "GitHub n'a pas répondu. Réessaie plus tard.")
        case .damaged: tr("What was downloaded is not right. Nothing was changed.", "Le fichier reçu n'est pas bon. Rien n'a été changé.")
        case .cannotWrite: tr("The app cannot be replaced where it is. Put it in Applications.", "Impossible de remplacer l'app à cet endroit. Mets-la dans Applications.")
        }
    }
}

/// The first few things a version brings.
struct NoteLines: View {
    let notes: [String]

    var body: some View {
        ForEach(Array(notes.prefix(3).enumerated()), id: \.offset) { _, note in
            HStack(alignment: .firstTextBaseline, spacing: 8) { Circle().fill(Ink.lantern).frame(width: 4, height: 4).offset(y: -3); Text(note).font(.system(size: 12.5)).foregroundStyle(Ink.bone.opacity(0.9)).lineLimit(3).fixedSize(horizontal: false, vertical: true) }
        }
    }
}

/// Once, after an update: what changed.
struct NewsCard: View {
    let settings: AppSettings
    @Environment(Navigator.self) private var navigator

    /// Newcomers know nothing older: there is nothing new to them.
    static func isDue(_ settings: AppSettings) -> Bool { settings.knowsTheRopes && settings.newsRead != Changelog.all[0].version }

    var body: some View {
        let latest = Changelog.all[0]
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(tr("New in \(latest.version)", "Nouveau dans la \(latest.version)")).font(Letters.title(18))
                Spacer()
                Button(tr("See all", "Tout voir")) { navigator.open(.news) }.buttonStyle(.stone(.quiet))
                RoundButton(symbol: "xmark", label: tr("Close", "Fermer"), size: 24) { withAnimation { settings.newsRead = latest.version } }
            }
            NoteLines(notes: latest.entries.map(\.text.text))
        }
        .slab(Ink.ledge, padding: 14)
    }
}
