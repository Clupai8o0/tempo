// swift-tools-version: 6.2
import PackageDescription

// TempoCore holds Tempo's rules and storage (docs/21). GRDB is the only dependency.
let package = Package(
    name: "TempoCore",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "TempoCore", targets: ["TempoCore"]),
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.0.0"),
    ],
    targets: [
        .target(
            name: "TempoCore",
            dependencies: [.product(name: "GRDB", package: "GRDB.swift")],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "TempoCoreTests",
            dependencies: ["TempoCore"]
        ),
    ]
)
