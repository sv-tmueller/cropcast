// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WindowSnap",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "WindowSnap", targets: ["WindowSnap"]),
    ],
    targets: [
        .target(name: "WindowSnap"),
        .testTarget(name: "WindowSnapTests", dependencies: ["WindowSnap"]),
    ],
    swiftLanguageModes: [.v6]
)
