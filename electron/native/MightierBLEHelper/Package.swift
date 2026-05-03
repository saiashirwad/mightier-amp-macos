// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MightierBLEHelper",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "MightierBLEHelper", targets: ["MightierBLEHelper"])
    ],
    dependencies: [
        .package(path: "../../..")
    ],
    targets: [
        .executableTarget(
            name: "MightierBLEHelper",
            dependencies: [
                .product(name: "MightierCore", package: "mighty.app")
            ]
        ),
        .testTarget(
            name: "MightierBLEHelperTests",
            dependencies: ["MightierBLEHelper"]
        )
    ]
)
