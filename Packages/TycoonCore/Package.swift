// swift-tools-version: 5.9
import PackageDescription

// Game rules with no UI: balance numbers, save format, economy and number formatting.
// The iOS app depends on this package. Run `swift test` in this folder to test it on its own.
let package = Package(
    name: "TycoonCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "TycoonCore", targets: ["TycoonCore"]),
    ],
    targets: [
        .target(name: "TycoonCore"),
        .testTarget(name: "TycoonCoreTests", dependencies: ["TycoonCore"]),
    ]
)
