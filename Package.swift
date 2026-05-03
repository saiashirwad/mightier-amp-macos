// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MightierAmp",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "MightierCore", targets: ["MightierCore"]),
        .library(name: "MightierBLE", targets: ["MightierBLE"]),
        .library(name: "MightierStorage", targets: ["MightierStorage"]),
        .library(name: "MightierQR", targets: ["MightierQR"])
    ],
    targets: [
        .target(name: "MightierCore"),
        .target(name: "MightierBLE", dependencies: ["MightierCore"]),
        .target(name: "MightierStorage", dependencies: ["MightierCore"]),
        .target(name: "MightierQR", dependencies: ["MightierCore"]),
        .target(name: "MightierAmp", dependencies: ["MightierCore", "MightierBLE", "MightierStorage", "MightierQR"], path: "MightierAmp", exclude: ["App", "Resources", "Views", "Assets.xcassets", "MightierAmpApp.swift"]),
        .testTarget(name: "MightierCoreTests", dependencies: ["MightierCore"]),
        .testTarget(name: "MightierBLETests", dependencies: ["MightierBLE"]),
        .testTarget(name: "MightierStorageTests", dependencies: ["MightierStorage"]),
        .testTarget(name: "MightierQRTests", dependencies: ["MightierQR"]),
        .testTarget(name: "MightierAmpTests", dependencies: ["MightierAmp", "MightierCore", "MightierBLE", "MightierStorage"])
    ]
)
