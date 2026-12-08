import SwiftUI

/// The first evening: a name, and two people foolish enough to go down first.
struct FoundingView: View {
    let store: GameStore
    @Bindable var settings: AppSettings
    var frozen: Date?
    @State private var name = ""
    @State private var chosen = Founders.all[0].id
    @State private var seed = UInt64.random(in: 1...UInt64.max / 2)

    private var founders: Founders { Founders.all.first { $0.id == chosen } ?? Founders.all[0] }

    var body: some View {
        ZStack(alignment: .bottom) {
            Scene("dawn")
            LinearGradient(stops: [.init(color: Ink.pit.opacity(0.45), location: 0), .init(color: .clear, location: 0.25), .init(color: Ink.pit.opacity(0.35), location: 0.5), .init(color: Ink.pit.opacity(0.95), location: 0.68), .init(color: Ink.pit, location: 1)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 6) {
                Text("HeroTokenBar").font(Letters.title(50))
                Text(tr("Your work feeds the lantern. They do the rest.", "Ton travail nourrit la lanterne. Ils font le reste.")).font(Letters.title(16)).foregroundStyle(Ink.bone.opacity(0.9))
            }
            .shadow(color: .black.opacity(0.6), radius: 8, y: 1).frame(maxHeight: .infinity, alignment: .top).padding(.top, 44)
            VStack(spacing: 16) {
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(founders.figures) { figure in
                        VStack(spacing: 5) {
                            ZStack(alignment: .bottom) {
                                GroundShadow(width: 170)
                                Performer(name: figure.art, scale: 4, frozen: frozen)
                            }
                            .frame(width: 196, height: 280, alignment: .bottom)
                            Text(figure.name.text).font(Letters.title(22))
                            HStack(spacing: 5) { Glyph(figure.heroClass.rawValue, size: 15, color: Ink.lantern); Text(figure.heroClass.name.text).font(Letters.display).foregroundStyle(Ink.ash) }
                        }
                    }
                }
                .id(chosen).transition(.opacity)
                Text(founders.line.text).font(Letters.title(16)).foregroundStyle(Ink.bone.opacity(0.9))
                Choice(options: Founders.all.map { ($0.id, $0.name.text) }, selection: $chosen)
                if store.loadFailed {
                    Text(store.isFromBefore ? tr("This version starts a new story. Your old game was set aside in HeroTokenBar's folder, untouched.", "Cette version commence une nouvelle histoire. Ton ancienne partie est mise de côté dans le dossier de HeroTokenBar, intacte.")
                        : tr("The last save could not be read. It was set aside in HeroTokenBar's folder, untouched.", "La dernière sauvegarde est illisible. Elle a été mise de côté dans le dossier de HeroTokenBar, intacte."))
                        .font(Letters.small).foregroundStyle(store.isFromBefore ? Ink.ash : Ink.coal).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 10) {
                    Text(tr("Citadel's name", "Nom de la citadelle")).font(Letters.display).foregroundStyle(Ink.ash)
                    TextField(tr("Lanternhold", "Fort-Lanterne"), text: $name).textFieldStyle(.plain).font(Letters.display).padding(.horizontal, 14).frame(height: 36).background(Ink.ledge, in: Capsule())
                }
                Button(tr("Light the lantern", "Allumer la lanterne")) {
                    settings.knowsTheRopes = false
                    store.found(name: name, founders: founders, seed: seed)
                }
                .buttonStyle(.stone(.main, wide: true)).keyboardShortcut(.defaultAction)
                HStack(spacing: 14) {
                    ForEach(Language.allCases, id: \.self) { language in
                        Button(language.label) { settings.language = language }.buttonStyle(.plain).font(Letters.display).foregroundStyle(settings.language == language ? Ink.bone : Ink.dust)
                    }
                }
            }
            .padding(.horizontal, 24).padding(.bottom, 18)
        }
    }
}
