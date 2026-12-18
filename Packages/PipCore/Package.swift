// swift-tools-version: 6.0
// PipCore: Pip's pure, testable logic (no AppKit). Builds and tests on macOS
// and Linux, so it can be checked quickly in CI.
import PackageDescription

let package = Package(
    name: "PipCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "PipCore", targets: ["PipCore"]),
    ],
    targets: [
        .target(
            name: "PipCore",
            resources: [.copy("Resources/prompts"), .copy("Resources/catalog")]
        ),
        .testTarget(
            name: "PipCoreTests",
            dependencies: ["PipCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
