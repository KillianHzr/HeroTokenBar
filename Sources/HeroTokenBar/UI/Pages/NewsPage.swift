import SwiftUI

struct NewsPage: View {
    let settings: AppSettings

    var body: some View {
        PageFrame(title: tr("What's new", "Quoi de neuf"), scene: "dawn") {
            ForEach(Changelog.all) { version in
                VStack(alignment: .leading, spacing: 8) {
                    Heading(version.version) { Text(version.date).font(Letters.small).foregroundStyle(Ink.dust) }
                    ForEach(Array(version.entries.enumerated()), id: \.offset) { _, entry in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(label(entry.kind)).font(Letters.display).foregroundStyle(entry.kind == .fixed ? Ink.tide : Ink.lantern).frame(width: 58, alignment: .leading)
                            Text(entry.text.text).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .slab(padding: 14)
            }
        }
        .onAppear { settings.newsRead = Changelog.all.first?.version ?? "" }
    }

    private func label(_ kind: Changelog.Entry.Kind) -> String {
        switch kind {
        case .new: tr("New", "Nouveau")
        case .better: tr("Better", "Mieux")
        case .fixed: tr("Fixed", "Corrigé")
        }
    }
}
