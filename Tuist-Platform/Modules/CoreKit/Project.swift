import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeCore(
    name: "CoreKit",
    dependencies: Dependencies.coreKit,
    hasTests: true,
    hasExample: true
)
