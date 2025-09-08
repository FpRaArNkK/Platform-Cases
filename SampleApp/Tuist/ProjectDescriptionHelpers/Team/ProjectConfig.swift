//
//  ProjectConfig.swift
//  SampleApp
//
//  Created by 박민서 on 9/8/25.
//

import ProjectDescription

public enum ProjectConfig {
    public static let bundleIdPrefix: String = "io.platformcases.sampleapp"
    public static let defaultDestinations: Destinations = [.iPhone, .iPad]
    public static let modulesRoot: String = "Modules"
    public static let sourcesDirectory: String = "Sources"
    public static let testsDirectory: String = "Tests"
    public static let examplesSourcesDirectory: String = "Examples/Sources"
    public static let examplesResourcesDirectory: String = "Examples/Resources"
}
