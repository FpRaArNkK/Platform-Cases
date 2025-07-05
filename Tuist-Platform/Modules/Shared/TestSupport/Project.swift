import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeCore(
    name: "TestSupport",
    productType: .staticFramework,
    deploymentTarget: .iOS16,
    hasTests: false
)
