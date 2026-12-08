import Foundation

/// Opens the app at login, through a launch agent written in the user's own folder: started at login, and again after a
/// crash, never after a plain quit.
enum LoginItem {
    static let label = "io.github.killianhzr.herotokenbar.login"

    static var folder: URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents", isDirectory: true) }
    static func file(in folder: URL) -> URL { folder.appendingPathComponent(label + ".plist") }
    static var isEnabled: Bool { isEnabled(in: folder) }
    static func isEnabled(in folder: URL) -> Bool { FileManager.default.fileExists(atPath: file(in: folder).path) }

    static func agent(executable: String) -> [String: Any] {
        ["Label": label, "ProgramArguments": [executable], "RunAtLoad": true, "KeepAlive": ["SuccessfulExit": false], "ThrottleInterval": 10,
         "LimitLoadToSessionType": "Aqua", "ProcessType": "Interactive"]
    }

    static func setEnabled(_ on: Bool, in folder: URL = LoginItem.folder, executable: String? = Bundle.main.executablePath) throws {
        let url = file(in: folder)
        guard on else {
            if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
            return
        }
        guard let executable else { throw CocoaError(.fileNoSuchFile) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: agent(executable: executable), format: .xml, options: 0).write(to: url, options: .atomic)
    }
}
