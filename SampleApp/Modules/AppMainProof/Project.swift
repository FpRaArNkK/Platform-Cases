//
//  Project.swift
//  SampleApp
//
//  Created by 박민서 on 9/12/25.
//

import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeApp(
    name: "AppMainProof",
    dependencies: Dependencies.appMainProof,
    hasTests: true
)
