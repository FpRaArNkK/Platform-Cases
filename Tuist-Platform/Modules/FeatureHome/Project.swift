import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeFeature(
    name: "FeatureHome",
    dependencies: [
        // .core("CoreKit")  // M3에서 실제 연결
    ],
    hasTests: true
)
