import AppKit

let arguments = Array(CommandLine.arguments.dropFirst())
switch arguments.first {
case "--shots": MainActor.assumeIsolated { Shots.run(Array(arguments.dropFirst())) }
case "--panel": MainActor.assumeIsolated { PanelCheck.run() }
case "--notes": print(Release.notes(of: Changelog.all[0]), terminator: "")
case "--save": MainActor.assumeIsolated { Shots.save(Array(arguments.dropFirst())) }
case "--mockups": MainActor.assumeIsolated { Mockups.run(Array(arguments.dropFirst())) }
default: MainActor.assumeIsolated { AppDelegate.launch() }
}
