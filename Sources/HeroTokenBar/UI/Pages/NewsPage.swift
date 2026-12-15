import SwiftUI

/// Every version, the latest first: what is new, better or fixed, in words for players.
struct NewsPage: View {
    let settings: AppSettings

    var body: some View {
        PageFrame(title: tr("What's new", "Quoi de neuf")) {
            ForEach(Changelog.all) { version in
                VStack(alignment: .leading, spacing: 8) {
                    KitSection(text: version.version, trailing: version.date).padding(.top, 4)
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(version.entries.enumerated()), id: \.offset) { _, entry in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                label(entry.kind)
                                Text(entry.text.text).font(Kit.body).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .kitCard()
                }
            }
        }
        .onAppear { settings.newsRead = Changelog.all.first?.version ?? "" }
    }

    /// The kind of change, as a word in a capsule of fixed width: the texts start on one line.
    private func label(_ kind: Changelog.Entry.Kind) -> some View {
        let (word, symbol): (String, String) = switch kind {
        case .new: (tr("New", "Nouveau"), "sparkles")
        case .better: (tr("Better", "Mieux"), "arrow.up")
        case .fixed: (tr("Fixed", "Corrigé"), "checkmark")
        }
        return HStack(spacing: 3) {
            Image(systemName: symbol).font(.system(size: 8.5, weight: .bold))
            Text(word).lineLimit(1)
        }
        .font(.system(size: 10.5, weight: .semibold))
        .foregroundStyle(kind == .new ? Kit.action : Color.secondary)
        .frame(width: 74, height: 20)
        .background(Capsule().fill(kind == .new ? Kit.action.opacity(0.15) : Kit.raised))
        .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 }
    }
}
