import Foundation

/// A published version of the game, as GitHub tells it.
struct Release: Equatable, Sendable {
    static let repository = "KillianHzr/HeroTokenBar"
    static let archive = "HeroTokenBar.zip"

    let version: String
    /// What changed, in each language.
    let notes: [Language: [String]]
    /// The archive's SHA-256, in hexadecimal: what is downloaded has to match it.
    let digest: String
    let url: URL
}

extension Release {
    private struct Answer: Decodable {
        struct Asset: Decodable {
            let name: String
            let digest: String?
            let browser_download_url: URL
        }

        let tag_name: String
        let body: String?
        let assets: [Asset]
    }

    /// Nothing without an archive to install and a digest to check it with.
    init?(_ data: Data) {
        guard let answer = try? JSONDecoder().decode(Answer.self, from: data), let asset = answer.assets.first(where: { $0.name == Release.archive }),
              let digest = asset.digest, digest.hasPrefix("sha256:"), digest.count == 7 + 64 else { return nil }
        version = answer.tag_name.hasPrefix("v") ? String(answer.tag_name.dropFirst()) : answer.tag_name
        notes = Release.parse(answer.body ?? "")
        self.digest = String(digest.dropFirst(7)).lowercased()
        url = asset.browser_download_url
    }

    /// 2.10 comes after 2.9, and 2.6 is 2.6.0. What is not a version is never newer, nor older.
    static func isNewer(_ one: String, than other: String) -> Bool {
        func parts(_ version: String) -> [Int]? {
            let parts = version.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
            return parts.contains(nil) ? nil : parts.compactMap { $0 }
        }
        guard let a = parts(one), let b = parts(other) else { return false }
        for i in 0..<max(a.count, b.count) {
            let x = i < a.count ? a[i] : 0, y = i < b.count ? b[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    // MARK: Notes

    /// The notes of a version, as they go with its release: `HeroTokenBar --notes`.
    static func notes(of version: Changelog) -> String {
        Language.allCases.map { language in "### \(language.label)\n" + version.entries.map { "- " + $0.text.in(language) }.joined(separator: "\n") }.joined(separator: "\n\n") + "\n"
    }

    static func parse(_ body: String) -> [Language: [String]] {
        var out: [Language: [String]] = [:], language: Language?
        for line in body.split(whereSeparator: \.isNewline).map({ $0.trimmingCharacters(in: .whitespaces) }) {
            if line.hasPrefix("### ") { language = Language.allCases.first { $0.label == line.dropFirst(4) } } else if line.hasPrefix("- "), let language { out[language, default: []].append(String(line.dropFirst(2))) }
        }
        return out
    }
}
