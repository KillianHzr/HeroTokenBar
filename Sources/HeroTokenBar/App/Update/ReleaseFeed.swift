import Foundation

/// Where releases come from.
protocol ReleaseFeed: Sendable {
    /// What GitHub answers about the latest one.
    func latest() async throws -> Data
    func download(_ release: Release, to file: URL) async throws
}

/// The web, as anyone can read it. Says nothing about the player: a plain question.
struct WebFeed: ReleaseFeed {
    func latest() async throws -> Data {
        var request = URLRequest(url: URL(string: "https://api.github.com/repos/\(Release.repository)/releases/latest")!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("HeroTokenBar", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.fileDoesNotExist) }
        return data
    }

    func download(_ release: Release, to file: URL) async throws {
        guard release.url.scheme == "https", release.url.host() == "github.com" else { throw URLError(.unsupportedURL) }
        let (temporary, response) = try await URLSession.shared.download(from: release.url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        try FileManager.default.moveItem(at: temporary, to: file)
    }
}

/// GitHub's own tool, signed in by the player: the way in while the repository is private.
struct CommandLineFeed: ReleaseFeed {
    private func gh(_ arguments: [String]) async throws -> Data {
        try await Task.detached(priority: .utility) {
            guard let path = BinaryLocator.resolve("gh", staticPaths: ["/opt/homebrew/bin/gh", "/usr/local/bin/gh"]) else { throw CocoaError(.fileNoSuchFile) }
            var environment = BinaryLocator.augmentedEnvironment(binaryPath: path)
            environment["GH_PROMPT_DISABLED"] = "1"
            environment["GH_NO_UPDATE_NOTIFIER"] = "1"
            return try Command.run(path, arguments, environment: environment)
        }.value
    }

    func latest() async throws -> Data { try await gh(["api", "repos/\(Release.repository)/releases/latest"]) }

    func download(_ release: Release, to file: URL) async throws {
        _ = try await gh(["release", "download", "v\(release.version)", "--repo", Release.repository, "--pattern", Release.archive, "--output", file.path, "--clobber"])
    }
}

/// A folder that plays GitHub, to rehearse an update: `DELVE_UPDATE_FEED=<folder>` with `release.json` and the archive.
struct FolderFeed: ReleaseFeed {
    let folder: URL

    func latest() async throws -> Data { try Data(contentsOf: folder.appendingPathComponent("release.json")) }
    func download(_ release: Release, to file: URL) async throws { try FileManager.default.copyItem(at: folder.appendingPathComponent(Release.archive), to: file) }
}

/// A tool run to its end, its answer read.
enum Command {
    struct Failure: Error { let status: Int32 }

    @discardableResult
    static func run(_ path: String, _ arguments: [String], environment: [String: String]? = nil) throws -> Data {
        let process = Process(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        if let environment { process.environment = environment }
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw Failure(status: process.terminationStatus) }
        return data
    }
}
