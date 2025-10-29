// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "NetworkPipeline",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "NetworkPipeline", targets: ["Network"]),
    ],
    dependencies: [
        .package(path: "../../observability/ObservabilityKit"),
    ],
    targets: [
        .target(
            name: "Network",
            dependencies: ["ObservabilityKit"],
            path: "Sources/Network"
        ),
        .testTarget(
            name: "NetworkTests",
            dependencies: ["Network", "ObservabilityKit"],
            path: "Tests/NetworkTests"
        ),
    ]
)
