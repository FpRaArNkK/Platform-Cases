//
//  Project.swift
//  SampleApp
//
//  Created by 박민서 on 9/9/25.
//

import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeFeature(
    name: "FeatureHome",
    dependencies: Dependencies.featureHome,
    hasTests: true
)
