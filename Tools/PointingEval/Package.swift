// swift-tools-version: 6.0
// pointing-eval: captures and runs the pointing eval (M3.6). See docs/eval.md.
import PackageDescription

let package = Package(
    name: "PointingEval",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../../Packages/PipCore")],
    targets: [
        .executableTarget(
            name: "pointing-eval",
            dependencies: ["PipCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
