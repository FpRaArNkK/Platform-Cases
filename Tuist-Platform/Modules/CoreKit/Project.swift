import ProjectDescription
import ProjectDescriptionHelpers

let project = Project(
    name: "CoreKit",
    targets: [
        // Main Target
        .target(
            name: "CoreKit",
            destinations: [.iPhone, .iPad],
            product: .staticFramework,
            bundleId: "io.tuistplatform.core.corekit",
            deploymentTargets: .iOS("16.0"),
            infoPlist: .default,
            sources: ["Sources/**"],
            dependencies: []
        ),
        // Tests Target
        .target(
            name: "CoreKitTests",
            destinations: [.iPhone, .iPad],
            product: .unitTests,
            bundleId: "io.tuistplatform.core.corekit.tests",
            deploymentTargets: .iOS("16.0"),
            infoPlist: .default,
            sources: ["Tests/**"],
            dependencies: [
                .target(name: "CoreKit"),
                .project(target: "TestSupport", path: .relativeToRoot("Modules/Shared/TestSupport"))
            ]
        ),
        // Example Target
        .target(
            name: "CoreKitExample",
            destinations: [.iPhone, .iPad],
            product: .app,
            bundleId: "io.tuistplatform.core.corekit.example",
            deploymentTargets: .iOS("16.0"),
            infoPlist: .default,
            sources: ["Examples/Sources/**"],
            resources: ["Examples/Resources/**"],
            dependencies: [.target(name: "CoreKit")]
        )
    ]
)
