import HeroRules
import SwiftUI

/// The first evening: the hero who answers first, picked among four cards, and a name for the guild. One blue button.
struct FoundingView: View {
    let store: AccountStore
    @Bindable var settings: AppSettings
    var frozen: Date?
    @State private var name = ""
    @State private var chosen = Play.starters[0]

    init(store: AccountStore, settings: AppSettings, frozen: Date? = nil) {
        self.store = store
        self.settings = settings
        self.frozen = frozen
    }

    private var starter: HeroData { Roster.byID[chosen] ?? Roster.all[0] }

    var body: some View {
        VStack(alignment: .leading, spacing: Kit.gap) {
            header
            KitSection(text: tr("Your first hero", "Ton premier héros"), trailing: tr("one per affinity", "un par affinité")).padding(.top, 6)
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(Play.starters.enumerated()), id: \.element) { k, id in
                    if k > 0 { Spacer(minLength: 4) }
                    choice(id)
                }
            }
            hero
            KitSection(text: tr("Your guild", "Ta guilde")).padding(.top, 6)
            TextField(tr("Lanternhold", "Fort-Lanterne"), text: $name)
                .textFieldStyle(.plain).font(Kit.body)
                .padding(.horizontal, 12).frame(height: 36)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Kit.card))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Kit.hairline))
                .accessibilityLabel(tr("Guild's name", "Nom de la guilde"))
            Button { store.found(name: name, starter: chosen) } label: {
                Text(tr("Found the guild with \(starter.name.en)", "Fonder la guilde avec \(starter.name.fr)"))
            }
            .buttonStyle(.stone(.main, wide: true)).keyboardShortcut(.defaultAction)
            if store.loadFailed {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 10)).foregroundStyle(Kit.worse)
                    Text(tr("The last save could not be read. It was set aside in HeroTokenBar's folder, untouched.", "La dernière sauvegarde est illisible. Elle a été mise de côté dans le dossier de HeroTokenBar, intacte."))
                        .font(Kit.small).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            languages
        }
        .padding(.horizontal, 16).padding(.top, 18).padding(.bottom, 18)
        .frame(width: PanelView.size.width, height: PanelView.size.height, alignment: .topLeading)
        .background(Kit.ground)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("HeroTokenBar").font(Kit.title(22))
            Text(tr("Your tokens become energy. Your heroes do the rest.", "Tes tokens deviennent de l'énergie. Tes héros font le reste.")).font(Kit.body).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The language, at the foot: it can be changed later in the settings.
    private var languages: some View {
        HStack(spacing: 6) {
            Spacer(minLength: 0)
            ForEach(Language.allCases, id: \.self) { language in
                Button { settings.language = language } label: { KitChip(text: language.label, isOn: settings.language == language) }
                    .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: The one who answers first

    /// The chosen hero standing on its affinity's light, and who they are.
    private var hero: some View {
        let data = starter, faction = Faction.byID[data.faction]
        return HStack(alignment: .center, spacing: 12) {
            ZStack(alignment: .bottom) {
                GroundShadow(width: 110)
                Performer(name: "u/\(data.id)", scale: 2.8, frozen: frozen)
            }
            .frame(width: 140, height: 160, alignment: .bottom)
            .clipped()
            VStack(alignment: .leading, spacing: 7) {
                Text(data.name.text).font(Kit.title(19)).lineLimit(1).minimumScaleFactor(0.7)
                Text(data.title.text.prefix(1).uppercased() + data.title.text.dropFirst()).font(Kit.body).foregroundStyle(.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    tag(data.affinity.symbol, data.affinity.color, data.affinity.name.text)
                    tag(data.role.symbol, .secondary, data.role.name.text)
                }
                HStack(spacing: 6) {
                    tag(faction?.symbol ?? "flag.fill", faction?.color ?? .secondary, faction?.name.text ?? data.faction)
                }
                FoundingEdge(affinity: data.affinity).help(FoundingView.line(data))
            }
            Spacer(minLength: 0)
        }
        .kitTinted(data.affinity.color)
        .id(chosen).transition(.opacity)
        .animation(.easeOut(duration: 0.2), value: chosen)
    }

    private func tag(_ symbol: String, _ color: Color, _ text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 10, weight: .bold)).foregroundStyle(color)
            Text(text).lineLimit(1)
        }
        .font(.system(size: 11.5, weight: .semibold))
        .padding(.horizontal, 9).frame(height: 22)
        .background(Capsule().fill(Kit.raised))
        .fixedSize()
    }

    /// Who they are, and what their affinity beats.
    static func line(_ data: HeroData) -> String {
        let motto = Faction.byID[data.faction]?.motto.text ?? ""
        let edge = switch data.affinity {
        case .tide: tr("Tide beats ember and yields to grove.", "La marée bat la braise et cède au bosquet.")
        case .ember: tr("Ember beats grove and yields to tide.", "La braise bat le bosquet et cède à la marée.")
        case .grove: tr("Grove beats tide and yields to ember.", "Le bosquet bat la marée et cède à la braise.")
        case .void: tr("Void beats nobody and fears nobody.", "Le néant ne bat personne et ne craint personne.")
        }
        return motto.isEmpty ? edge : "\(motto). \(edge)"
    }

    /// One starter to pick, as a card: one per affinity.
    private func choice(_ id: String) -> some View {
        let data = Roster.byID[id] ?? Roster.all[0], isOn = chosen == id
        return Button { chosen = id } label: {
            HeroCard(data: data, width: 86, isSelected: isOn).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// What an affinity beats and what it yields to, in symbols and words.
struct FoundingEdge: View {
    let affinity: Affinity

    var body: some View {
        HStack(spacing: 5) {
            if let (beats, yields) = FoundingEdge.edge(affinity) {
                Text(tr("beats", "bat")).foregroundStyle(.secondary)
                symbol(beats)
                Text("·").foregroundStyle(.tertiary).padding(.horizontal, 2)
                Text(tr("yields to", "cède à")).foregroundStyle(.secondary)
                symbol(yields)
            } else {
                Text(tr("beats nobody, fears nobody", "ne bat personne, ne craint personne")).foregroundStyle(.secondary)
            }
        }
        .font(Kit.small)
        .lineLimit(1)
    }

    private func symbol(_ affinity: Affinity) -> some View {
        HStack(spacing: 3) {
            Image(systemName: affinity.symbol).font(.system(size: 10, weight: .bold)).foregroundStyle(affinity.color)
            Text(affinity.name.text).foregroundStyle(.primary)
        }
        .help(affinity.name.text)
    }

    static func edge(_ affinity: Affinity) -> (Affinity, Affinity)? {
        switch affinity {
        case .tide: (.ember, .grove)
        case .ember: (.grove, .tide)
        case .grove: (.tide, .ember)
        case .void: nil
        }
    }
}
