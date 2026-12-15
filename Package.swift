// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HeroTokenBar",
    platforms: [.macOS(.v14)],
    targets: [
        // The rules of the game, pure and deterministic: no UI, no clock, no global state.
        .target(name: "HeroRules", path: "Sources/HeroRules", resources: [.copy("Data")]),
        .testTarget(name: "HeroRulesTests", dependencies: ["HeroRules"], path: "Tests/HeroRulesTests"),
        // Months of play in seconds: `swift run -c release HeroSim 30`.
        .executableTarget(name: "HeroSim", dependencies: ["HeroRules"], path: "Sources/HeroSim"),
        .executableTarget(
            name: "HeroTokenBar",
            dependencies: ["HeroRules"],
            path: "Sources/HeroTokenBar",
            resources: [.copy("Resources/Art"), .copy("Resources/Units"), .copy("Resources/Scenes"), .copy("Resources/Town"), .copy("Resources/Fonts"), .copy("Resources/tiles.json")],
            linkerSettings: [.linkedLibrary("sqlite3")]
        ),
        .testTarget(
            name: "HeroTokenBarTests",
            dependencies: ["HeroTokenBar"],
            path: "Tests/HeroTokenBarTests",
            resources: [.copy("Fixtures/CodexFork"), .copy("Fixtures/CodexSubagent")]
        ),
    ]
)
