//
//  Dependencies+appMainProof.swift
//  SampleApp
//
//  Created by 박민서 on 9/12/25.
//

import ProjectDescription

extension Dependencies {
    public static let appMainProof: [AppDependency] = [
        .feature("FeatureHome"),
        .core("CoreDomain"),
    ]
}
