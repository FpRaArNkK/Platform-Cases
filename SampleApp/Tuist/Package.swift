// swift-tools-version: 5.9

//
//  Package.swift
//  SampleApp
//
//  Created by 박민서 on 9/15/25.
//

import PackageDescription

let package = Package(
    name: "SampleAppDependencies",
    dependencies: [
        .package(path: "../../NetworkPipeline"),
        .package(path: "../../ObservabilityKit"),
    ]
)
