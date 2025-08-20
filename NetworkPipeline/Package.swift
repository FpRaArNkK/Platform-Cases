// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "NetworkPipeline",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "NetworkPipeline", targets: ["Network"]),
    ],
    targets: [
        .target(
            name: "Network",
            path: "Sources/Network"
        ),
        .testTarget(
            name: "NetworkTests",
            dependencies: ["Network"],
            path: "Tests/NetworkTests"
        ),
    ]
)
