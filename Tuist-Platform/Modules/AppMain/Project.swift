import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeApp(
    name: "AppMain",
    dependencies: Dependencies.appMain,
    hasTests: true
)
