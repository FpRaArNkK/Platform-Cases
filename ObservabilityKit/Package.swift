// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "ObservabilityKit",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "ObservabilityKit", targets: ["ObservabilityKit"]),
    ],
    targets: [
        .target(
            name: "ObservabilityKit",
            path: "Sources/ObservabilityKit"
        ),
        .testTarget(
            name: "ObservabilityKitTests",
            dependencies: ["ObservabilityKit"],
            path: "Tests/ObservabilityKitTests"
        ),
    ]
)
