import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeFeature(
    name: "FeatureHome",
    dependencies: Dependencies.featureHome,
    hasTests: true
)
