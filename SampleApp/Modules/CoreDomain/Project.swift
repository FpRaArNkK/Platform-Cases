//
//  Project.swift
//  SampleApp
//
//  Created by 박민서 on 9/8/25.
//

import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeCore(
    name: "CoreDomain",
    dependencies: Dependencies.coreDomain,
    hasTests: false,
    hasExample: false
)
