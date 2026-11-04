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
        .target(name: "BurrowCore"),
        .executableTarget(name: "burrow", dependencies: ["BurrowCore"]),
        .executableTarget(name: "BurrowApp", dependencies: ["BurrowCore"]),
        .testTarget(name: "BurrowCoreTests", dependencies: ["BurrowCore"]),
    ],
    swiftLanguageModes: [.v5]
)
