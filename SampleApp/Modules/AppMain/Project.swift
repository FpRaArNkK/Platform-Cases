//
//  Project.swift
//  SampleApp
//
//  Created by 박민서 on 9/10/25.
//

import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeApp(
    name: "AppMain",
    dependencies: Dependencies.appMain,
    hasTests: true
)
