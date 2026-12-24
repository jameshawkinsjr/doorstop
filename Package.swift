// swift-tools-version:6.0
import Foundation
import PackageDescription

// STORE_BUILD=1 (set by the Mac App Store build, kit/store/store.sh) leaves Sparkle out of the app and its
// tests, and compiles the updater out (Sources/Doorstop/Updater.swift). The package stays declared, so
// Package.resolved doesn't change between the two builds. Direct builds are unchanged.
let store = ProcessInfo.processInfo.environment["STORE_BUILD"] == "1"
let sparkle: [Target.Dependency] = store ? [] : [.product(name: "Sparkle", package: "Sparkle")]
let storeDefines: [SwiftSetting] = store ? [.define("STORE_BUILD")] : []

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
            dependencies: ["DevonshireKit"] + sparkle,
            path: "Sources/Doorstop",
            swiftSettings: storeDefines
        ),
        .testTarget(
            name: "DoorstopTests",
            dependencies: ["Doorstop", "DevonshireKit"] + sparkle,
            path: "Tests/DoorstopTests",
            swiftSettings: storeDefines
        ),
    ]
)
