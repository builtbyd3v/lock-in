// swift-tools-version: 6.0
// Only for `swift test`: runs the rule's unit tests on the Mac, no simulator needed.
import PackageDescription

let package = Package(
    name: "LockInCore",
    platforms: [.macOS(.v14), .iOS("26.5")],
    targets: [
        .target(name: "LockInCore", path: "Core"),
        .testTarget(name: "LockInCoreTests", dependencies: ["LockInCore"], path: "Tests"),
    ],
    swiftLanguageModes: [.v5]
)
