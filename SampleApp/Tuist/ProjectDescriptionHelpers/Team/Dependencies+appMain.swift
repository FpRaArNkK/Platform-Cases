//
//  Dependencies+appMain.swift
//  SampleApp
//
//  Created by 박민서 on 9/10/25.
//

import ProjectDescription

extension Dependencies {
    public static let appMain: [AppDependency] = [
        .feature("FeatureHome"),
        .core("CoreDomain"),
        .external("NetworkPipeline"),
        .external("ObservabilityKit"),
    ]
}
