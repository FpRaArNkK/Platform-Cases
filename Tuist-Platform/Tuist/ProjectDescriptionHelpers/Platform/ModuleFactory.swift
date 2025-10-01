import ProjectDescription

public enum ModuleFactory {

    /// Core 모듈의 기본 target과 scheme을 만든다.
    /// `resources`를 쓰면 `productType: .framework`를 명시해야 한다.
    public static func makeCore(
        name: String,
        dependencies: [CoreDependency] = [],
        productType: ModuleProductType = .staticFramework,
        deploymentTarget: ModuleDeploymentTarget = .iOS16,
        hasTests: Bool = false,
        testDependencies: [CoreDependency] = [],
        hasExample: Bool = false,
        exampleDependencies: [CoreDependency] = [],
        overrides: [OverridableSettings: SettingValue] = [:],
        infoPlist: [String: Plist.Value]? = nil,
        resources: ResourceFileElements? = nil
    ) -> Project {
        var targets: [Target] = []

        if resources != nil && productType == .staticFramework {
            fatalError("[ModuleFactory] Resources require .framework. Set productType: .framework for module '\(name)'.")
        }

        let overrideSettings = overrides.isEmpty ? nil : OverridableSettings.toTuistSettings(overrides)
        let resolvedInfoPlistValues = BaseSettings.baseInfoPlist.merging(infoPlist ?? [:]) { (_, new) in new }
        let moduleInfoPlist: InfoPlist = .extendingDefault(with: resolvedInfoPlistValues)

        let moduleTarget = Target.target(
            name: name,
            destinations: ProjectConfig.defaultDestinations,
            product: productType.toTuist,
            bundleId: "\(ProjectConfig.bundleIdPrefix).core.\(name.lowercased())",
            deploymentTargets: deploymentTarget.toTuist,
            infoPlist: moduleInfoPlist,
            sources: ["\(ProjectConfig.sourcesDirectory)/**"],
            resources: resources,
            dependencies: dependencies.map { convertCoreDependency($0) },
            settings: overrideSettings
        )
        targets.append(moduleTarget)

        if hasTests {
            let unitTestTarget = Target.target(
                name: "\(name)Tests",
                destinations: ProjectConfig.defaultDestinations,
                product: .unitTests,
                bundleId: "\(ProjectConfig.bundleIdPrefix).core.\(name.lowercased()).tests",
                deploymentTargets: deploymentTarget.toTuist,
                infoPlist: .default,
                sources: ["\(ProjectConfig.testsDirectory)/**"],
                dependencies: [.target(name: name)] + testDependencies.map { convertCoreDependency($0) }
            )
            targets.append(unitTestTarget)
        }

        if hasExample {
            let exampleAppTarget = makeExampleAppTarget(
                name: name,
                bundleIdPrefix: "\(ProjectConfig.bundleIdPrefix).core",
                deploymentTarget: deploymentTarget,
                dependencies: exampleDependencies.map { convertCoreDependency($0) }
            )
            targets.append(exampleAppTarget)
        }

        return Project(
            name: name,
            options: .options(automaticSchemesOptions: .disabled),
            targets: targets,
            schemes: [makeScheme(name: name, hasTests: hasTests, hasExample: hasExample)]
        )
    }

    /// Feature 모듈의 기본 target과 scheme을 만든다.
    /// Feature는 타입 수준에서 다른 Feature를 직접 참조하지 못한다.
    public static func makeFeature(
        name: String,
        dependencies: [FeatureDependency] = [],
        productType: ModuleProductType = .staticFramework,
        deploymentTarget: ModuleDeploymentTarget = .iOS16,
        hasTests: Bool = false,
        testDependencies: [FeatureDependency] = [],
        hasExample: Bool = false,
        exampleDependencies: [FeatureDependency] = [],
        overrides: [OverridableSettings: SettingValue] = [:],
        infoPlist: [String: Plist.Value]? = nil,
        resources: ResourceFileElements? = nil
    ) -> Project {
        var targets: [Target] = []

        if resources != nil && productType == .staticFramework {
            fatalError("[ModuleFactory] Resources require .framework. Set productType: .framework for module '\(name)'.")
        }

        let overrideSettings = overrides.isEmpty ? nil : OverridableSettings.toTuistSettings(overrides)
        let resolvedInfoPlistValues = BaseSettings.baseInfoPlist.merging(infoPlist ?? [:]) { (_, new) in new }
        let moduleInfoPlist: InfoPlist = .extendingDefault(with: resolvedInfoPlistValues)

        let moduleTarget = Target.target(
            name: name,
            destinations: ProjectConfig.defaultDestinations,
            product: productType.toTuist,
            bundleId: "\(ProjectConfig.bundleIdPrefix).feature.\(name.lowercased())",
            deploymentTargets: deploymentTarget.toTuist,
            infoPlist: moduleInfoPlist,
            sources: ["\(ProjectConfig.sourcesDirectory)/**"],
            resources: resources,
            dependencies: dependencies.map { convertFeatureDependency($0) },
            settings: overrideSettings
        )
        targets.append(moduleTarget)

        if hasTests {
            let unitTestTarget = Target.target(
                name: "\(name)Tests",
                destinations: ProjectConfig.defaultDestinations,
                product: .unitTests,
                bundleId: "\(ProjectConfig.bundleIdPrefix).feature.\(name.lowercased()).tests",
                deploymentTargets: deploymentTarget.toTuist,
                infoPlist: .default,
                sources: ["\(ProjectConfig.testsDirectory)/**"],
                dependencies: [.target(name: name)] + testDependencies.map { convertFeatureDependency($0) }
            )
            targets.append(unitTestTarget)
        }

        if hasExample {
            let exampleAppTarget = makeExampleAppTarget(
                name: name,
                bundleIdPrefix: "\(ProjectConfig.bundleIdPrefix).feature",
                deploymentTarget: deploymentTarget,
                dependencies: exampleDependencies.map { convertFeatureDependency($0) }
            )
            targets.append(exampleAppTarget)
        }

        return Project(
            name: name,
            options: .options(automaticSchemesOptions: .disabled),
            targets: targets,
            schemes: [makeScheme(name: name, hasTests: hasTests, hasExample: hasExample)]
        )
    }

    /// App 조립 모듈을 만들고, 필요하면 unit test target을 함께 붙인다.
    public static func makeApp(
        name: String,
        dependencies: [AppDependency] = [],
        deploymentTarget: ModuleDeploymentTarget = .iOS16,
        hasTests: Bool = false,
        testDependencies: [AppDependency] = []
    ) -> Project {
        var targets: [Target] = []

        let appModuleTarget = Target.target(
            name: name,
            destinations: ProjectConfig.defaultDestinations,
            product: .app,
            bundleId: "\(ProjectConfig.bundleIdPrefix).app.\(name.lowercased())",
            deploymentTargets: deploymentTarget.toTuist,
            infoPlist: .default,
            sources: ["\(ProjectConfig.sourcesDirectory)/**"],
            dependencies: dependencies.map { convertAppDependency($0) }
        )
        targets.append(appModuleTarget)

        if hasTests {
            let unitTestTarget = Target.target(
                name: "\(name)Tests",
                destinations: ProjectConfig.defaultDestinations,
                product: .unitTests,
                bundleId: "\(ProjectConfig.bundleIdPrefix).app.\(name.lowercased()).tests",
                deploymentTargets: deploymentTarget.toTuist,
                infoPlist: .default,
                sources: ["\(ProjectConfig.testsDirectory)/**"],
                dependencies: [.target(name: name)] + testDependencies.map { convertAppDependency($0) }
            )
            targets.append(unitTestTarget)
        }

        return Project(
            name: name,
            options: .options(automaticSchemesOptions: .disabled),
            targets: targets,
            schemes: [makeScheme(name: name, hasTests: hasTests, hasExample: false)]
        )
    }

    // MARK: - Private Helpers

    /// 모듈/테스트/Example 구성을 기준으로 기본 scheme을 만든다.
    private static func makeScheme(
        name: String,
        hasTests: Bool,
        hasExample: Bool
    ) -> Scheme {
        return Scheme.scheme(
            name: name,
            shared: true,
            buildAction: .buildAction(targets: [.init(stringLiteral: name)]),
            testAction: hasTests ? .targets([.init(stringLiteral: "\(name)Tests")]) : nil,
            runAction: hasExample
                ? .runAction(executable: .init(stringLiteral: "\(name)Example"))
                : .runAction(executable: .init(stringLiteral: name))
        )
    }

    private static func makeExampleAppTarget(
        name: String,
        bundleIdPrefix: String,
        deploymentTarget: ModuleDeploymentTarget,
        dependencies: [TargetDependency] = []
    ) -> Target {
        return Target.target(
            name: "\(name)Example",
            destinations: ProjectConfig.defaultDestinations,
            product: .app,
            bundleId: "\(bundleIdPrefix).\(name.lowercased()).example",
            deploymentTargets: deploymentTarget.toTuist,
            infoPlist: .default,
            sources: ["\(ProjectConfig.examplesSourcesDirectory)/**"],
            resources: ["\(ProjectConfig.examplesResourcesDirectory)/**"],
            dependencies: [.target(name: name)] + dependencies
        )
    }

    private static func convertCoreDependency(_ dep: CoreDependency) -> TargetDependency {
        switch dep {
        case .coreAtPath(name: let name, path: let path):
            return .project(target: name, path: .relativeToRoot("\(path)/\(name)"))
        case .core(let name):
            return .project(target: name, path: .relativeToRoot("\(ProjectConfig.modulesRoot)/\(name)"))
        case .external(let name):
            return .external(name: name)
        }
    }
    
    private static func convertFeatureDependency(_ dep: FeatureDependency) -> TargetDependency {
        switch dep {
        case .coreAtPath(name: let name, path: let path):
            return .project(target: name, path: .relativeToRoot("\(path)/\(name)"))
        case .core(let name):
            return .project(target: name, path: .relativeToRoot("\(ProjectConfig.modulesRoot)/\(name)"))
        case .external(let name):
            return .external(name: name)
        }
    }

    private static func convertAppDependency(_ dep: AppDependency) -> TargetDependency {
        switch dep {
        case .coreAtPath(name: let name, path: let path):
            return .project(target: name, path: .relativeToRoot("\(path)/\(name)"))
        case .core(let name):
            return .project(target: name, path: .relativeToRoot("\(ProjectConfig.modulesRoot)/\(name)"))
        case .featureAtPath(name: let name, path: let path):
            return .project(target: name, path: .relativeToRoot("\(path)/\(name)"))
        case .feature(let name):
            return .project(target: name, path: .relativeToRoot("\(ProjectConfig.modulesRoot)/\(name)"))
        case .external(let name):
            return .external(name: name)
        }
    }
}
