import ProjectDescription

let project = Project(
    name: "TuistPlatform",
    targets: [
        .target(
            name: "TuistPlatform",
            destinations: .iOS,
            product: .app,
            bundleId: "io.tuist.TuistPlatform",
            infoPlist: .extendingDefault(
                with: [
                    "UILaunchScreen": [
                        "UIColorName": "",
                        "UIImageName": "",
                    ],
                ]
            ),
            sources: ["TuistPlatform/Sources/**"],
            resources: ["TuistPlatform/Resources/**"],
            dependencies: []
        ),
        .target(
            name: "TuistPlatformTests",
            destinations: .iOS,
            product: .unitTests,
            bundleId: "io.tuist.TuistPlatformTests",
            infoPlist: .default,
            sources: ["TuistPlatform/Tests/**"],
            resources: [],
            dependencies: [.target(name: "TuistPlatform")]
        ),
    ]
)
