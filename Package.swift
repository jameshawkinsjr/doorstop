// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Doorstop",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.1"),
    ],
    targets: [
        // The devonshire-labs UI kit, copied in by scripts/sync-kit.sh. Never edit it here.
        .target(name: "DevonshireKit", path: "Sources/DevonshireKit"),
        .executableTarget(
            name: "Doorstop",
            dependencies: ["DevonshireKit", .product(name: "Sparkle", package: "Sparkle")],
            path: "Sources/Doorstop"
        ),
        .testTarget(
            name: "DoorstopTests",
            dependencies: ["Doorstop", "DevonshireKit", .product(name: "Sparkle", package: "Sparkle")],
            path: "Tests/DoorstopTests"
        ),
    ]
)
