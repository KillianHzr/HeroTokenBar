// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HeroTokenBar",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "HeroTokenBar",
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
