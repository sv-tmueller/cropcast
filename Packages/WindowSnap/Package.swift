// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WindowSnap",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "WindowSnap", targets: ["WindowSnap"]),
        .executable(name: "snap-demo", targets: ["SnapDemo"]),
    ],
    targets: [
        .target(name: "WindowSnap"),
        .executableTarget(name: "SnapDemo", dependencies: ["WindowSnap"]),
        .testTarget(name: "WindowSnapTests", dependencies: ["WindowSnap"]),
    ],
    swiftLanguageModes: [.v6]
)
