// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CropCast",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "CropCast", targets: ["CropCast"]),
    ],
    dependencies: [
        .package(path: "Packages/VirtualDisplay"),
        .package(path: "Packages/RegionMirror"),
        .package(path: "Packages/RegionFrame"),
        .package(path: "Packages/WindowSnap"),
    ],
    targets: [
        .target(
            name: "CropCastCore",
            dependencies: [.product(name: "WindowSnap", package: "WindowSnap")]
        ),
        .executableTarget(
            name: "CropCast",
            dependencies: [
                "CropCastCore",
                .product(name: "VirtualDisplay", package: "VirtualDisplay"),
                .product(name: "RegionMirror", package: "RegionMirror"),
                .product(name: "RegionFrame", package: "RegionFrame"),
                .product(name: "WindowSnap", package: "WindowSnap"),
            ]
        ),
        .testTarget(
            name: "CropCastCoreTests",
            dependencies: ["CropCastCore", .product(name: "WindowSnap", package: "WindowSnap")]
        ),
        .testTarget(
            name: "CropCastAppTests",
            dependencies: ["CropCast"]
        ),
    ]
)
