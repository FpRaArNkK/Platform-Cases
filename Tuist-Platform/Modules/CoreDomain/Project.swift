import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeCore(
    name: "CoreDomain",
    dependencies: Dependencies.coreDomain,
    hasTests: false,
    hasExample: false)
