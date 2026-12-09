// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SluiceCore",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "SluiceCore", targets: ["SluiceCore"]),
        .library(name: "SluiceSystem", targets: ["SluiceSystem"]),
        .executable(name: "sluice", targets: ["sluice"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.5.0"),
    ],
    targets: [
        // Rule model, engine, router and persistence. Foundation only.
        .target(name: "SluiceCore"),
        // Launch Services and NSWorkspace: browser and app discovery, opening URLs.
        .target(name: "SluiceSystem", dependencies: ["SluiceCore"]),
        .executableTarget(
            name: "sluice",
            dependencies: [
                "SluiceCore",
                "SluiceSystem",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ]
        ),
        .testTarget(name: "SluiceCoreTests", dependencies: ["SluiceCore"]),
        .testTarget(name: "SluiceSystemTests", dependencies: ["SluiceSystem"]),
        .testTarget(name: "sluiceTests", dependencies: ["sluice"]),
    ],
    swiftLanguageModes: [.v5]
)
