// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "QLStephenCore",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "QLStephenCore", targets: ["QLStephenCore"]),
    ],
    targets: [
        .target(name: "QLStephenCore"),
        .testTarget(name: "QLStephenCoreTests", dependencies: ["QLStephenCore"]),
    ]
)
