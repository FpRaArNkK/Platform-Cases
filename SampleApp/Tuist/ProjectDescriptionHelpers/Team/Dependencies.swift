//
//  Dependencies.swift
//  SampleApp
//
//  Created by 박민서 on 9/8/25.
//

import ProjectDescription

public enum Dependencies {
    public static let featureHome: [FeatureDependency] = [
        .core("CoreDomain"),
    ]
}
