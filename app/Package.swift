// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Tintara",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "TintaraCore"),
        .executableTarget(name: "Tintara", dependencies: ["TintaraCore"]),
        .testTarget(name: "TintaraCoreTests", dependencies: ["TintaraCore"]),
        .testTarget(name: "TintaraTests", dependencies: ["Tintara", "TintaraCore"]),
    ]
)
