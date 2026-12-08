import AppKit

let arguments = Array(CommandLine.arguments.dropFirst())
switch arguments.first {
case "--balance": Balance.run(Array(arguments.dropFirst()))
case "--shots": MainActor.assumeIsolated { Shots.run(Array(arguments.dropFirst())) }
case "--specimens": MainActor.assumeIsolated { Specimens.run(Array(arguments.dropFirst())) }
case "--film": MainActor.assumeIsolated { Shots.film(Array(arguments.dropFirst())) }
case "--reel": MainActor.assumeIsolated { Reel.run(Array(arguments.dropFirst())) }
case "--panel": MainActor.assumeIsolated { PanelCheck.run() }
case "--notes": print(Release.notes(of: Changelog.all[0]), terminator: "")
case "--save": MainActor.assumeIsolated { Shots.save(Array(arguments.dropFirst())) }
default: MainActor.assumeIsolated { AppDelegate.launch() }
}
