import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeCore(
    name: "CoreNetwork",
    dependencies: Dependencies.coreNetwork,
    hasTests: false,
    hasExample: false)
