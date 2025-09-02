import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeCore(
    name: "CorePersistence",
    dependencies: Dependencies.corePersistence,
    hasTests: false,
    hasExample: false)
