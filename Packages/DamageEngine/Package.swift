// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DamageEngine",
    defaultLocalization: "en",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "DamageEngine", targets: ["DamageEngine"]),
    ],
    targets: [
        .target(
            name: "DamageEngine",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "DamageEngineTests",
            dependencies: ["DamageEngine"]
        ),
    ]
)
