import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeCore(
    name: "CoreTestSupport",
    productType: .staticFramework,
    deploymentTarget: .iOS16,
    hasTests: false
)
