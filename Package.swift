// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Doorstop",
    platforms: [.macOS(.v13)],
    targets: [
        // Finding and verifying updates, without AppKit, so `swift test` can cover it.
        .target(name: "DoorstopCore", path: "Sources/DoorstopCore"),
        .executableTarget(name: "Doorstop", dependencies: ["DoorstopCore"], path: "Sources/Doorstop"),
        .testTarget(name: "DoorstopTests", dependencies: ["Doorstop"], path: "Tests/DoorstopTests"),
        .testTarget(name: "DoorstopCoreTests", dependencies: ["DoorstopCore"], path: "Tests/DoorstopCoreTests"),
    ]
)
