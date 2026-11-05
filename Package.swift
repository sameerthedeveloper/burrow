// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Burrow",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "BurrowCore", targets: ["BurrowCore"]),
        .executable(name: "burrow", targets: ["burrow"]),
        .executable(name: "BurrowApp", targets: ["BurrowApp"]),
    ],
    targets: [
        .target(name: "UAF", cSettings: [.unsafeFlags(["-fobjc-arc"])]),
        .target(name: "BurrowCore", dependencies: ["UAF"]),
        .executableTarget(name: "burrow", dependencies: ["BurrowCore"]),
        .executableTarget(
            name: "BurrowApp", dependencies: ["BurrowCore"],
            // SwiftPM records SDK 14 in the binary, and macOS then draws the app in its old look
            // with no liquid glass. Say the real SDK so the new design applies.
            linkerSettings: [.unsafeFlags(["-Xlinker", "-platform_version", "-Xlinker", "macos", "-Xlinker", "14.0", "-Xlinker", "27.2"])]),
        .testTarget(name: "BurrowCoreTests", dependencies: ["BurrowCore"]),
    ],
    swiftLanguageModes: [.v5]
)
