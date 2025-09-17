import ProjectDescription

public enum ModuleFactory {
    
    /// Core 모듈 생성
    /// - Parameters:
    ///   - name: 모듈 이름 (예: "CoreKit")
    ///   - dependencies: 의존성 목록 (CoreDependency만)
    ///   - productType: 제품 타입 (기본값: .staticFramework)
    ///   - deploymentTarget: 배포 타겟 (기본값: .iOS16)
    ///   - hasTests: Tests 타겟 포함 여부 (기본값: false)
    ///   - testDependencies: Tests 타겟 추가 의존성 (기본값: [])
    ///   - hasExample: Example 타겟 포함 여부 (기본값: false)
    ///   - exampleDependencies: Example 타겟 추가 의존성 (기본값: [])
    ///   - overrides: 오버라이드할 Build Settings (화이트리스트만 허용)
    ///   - infoPlist: 커스텀 Info.plist 설정 (baseInfoPlist와 병합됨)
    ///   - resources: 리소스 파일 경로 (리소스 사용 시 productType은 .framework 필요)
    /// - Returns: Project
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

        // Build Settings 적용
        let settings = overrides.isEmpty ? nil : OverridableSettings.toTuistSettings(overrides)

        // Info.plist 병합 (Base + Custom, Custom이 우선)
        let mergedInfoPlist = BaseSettings.baseInfoPlist.merging(infoPlist ?? [:]) { (_, new) in new }
        let finalInfoPlist: InfoPlist = .extendingDefault(with: mergedInfoPlist)

        // 주 타겟
        let mainTarget = Target.target(
            name: name,
            destinations: ProjectConfig.defaultDestinations,
            product: productType.toTuist,
            bundleId: "\(ProjectConfig.bundleIdPrefix).core.\(name.lowercased())",
            deploymentTargets: deploymentTarget.toTuist,
            infoPlist: finalInfoPlist,
            sources: ["\(ProjectConfig.sourcesDirectory)/**"],
            resources: resources,
            dependencies: dependencies.map { convertCoreDependency($0) },
            settings: settings
        )
        targets.append(mainTarget)
        
        // Tests 타겟
        if hasTests {
            let testsTarget = Target.target(
                name: "\(name)Tests",
                destinations: ProjectConfig.defaultDestinations,
                product: .unitTests,
                bundleId: "\(ProjectConfig.bundleIdPrefix).core.\(name.lowercased()).tests",
                deploymentTargets: deploymentTarget.toTuist,
                infoPlist: .default,
                sources: ["\(ProjectConfig.testsDirectory)/**"],
                dependencies: [.target(name: name)] + testDependencies.map { convertCoreDependency($0) }
            )
            targets.append(testsTarget)
        }

        // Example 타겟
        if hasExample {
            let exampleTarget = makeExampleTarget(
                name: name,
                bundleIdPrefix: "\(ProjectConfig.bundleIdPrefix).core",
                deploymentTarget: deploymentTarget,
                dependencies: exampleDependencies.map { convertCoreDependency($0) }
            )
            targets.append(exampleTarget)
        }

        return Project(
            name: name,
            options: .options(automaticSchemesOptions: .disabled),
            targets: targets,
            schemes: [makeScheme(name: name, hasTests: hasTests, hasExample: hasExample)]
        )
    }

    /// Feature 모듈 생성
    /// - Parameters:
    ///   - name: 모듈 이름 (예: "FeatureHome")
    ///   - dependencies: 의존성 목록 (FeatureDependency만, Feature 금지)
    ///   - productType: 제품 타입 (기본값: .staticFramework)
    ///   - deploymentTarget: 배포 타겟 (기본값: .iOS16)
    ///   - hasTests: Tests 타겟 포함 여부 (기본값: false)
    ///   - testDependencies: Tests 타겟 추가 의존성 (기본값: [])
    ///   - hasExample: Example 타겟 포함 여부 (기본값: false)
    ///   - exampleDependencies: Example 타겟 추가 의존성 (기본값: [])
    ///   - overrides: 오버라이드할 Build Settings (화이트리스트만 허용)
    ///   - infoPlist: 커스텀 Info.plist 설정 (baseInfoPlist와 병합됨)
    ///   - resources: 리소스 파일 경로 (리소스 사용 시 productType은 .framework 필요)
    /// - Returns: Project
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

        // Build Settings 적용
        let settings = overrides.isEmpty ? nil : OverridableSettings.toTuistSettings(overrides)

        // Info.plist 병합 (Base + Custom, Custom이 우선)
        let mergedInfoPlist = BaseSettings.baseInfoPlist.merging(infoPlist ?? [:]) { (_, new) in new }
        let finalInfoPlist: InfoPlist = .extendingDefault(with: mergedInfoPlist)

        let mainTarget = Target.target(
            name: name,
            destinations: ProjectConfig.defaultDestinations,
            product: productType.toTuist,
            bundleId: "\(ProjectConfig.bundleIdPrefix).feature.\(name.lowercased())",
            deploymentTargets: deploymentTarget.toTuist,
            infoPlist: finalInfoPlist,
            sources: ["\(ProjectConfig.sourcesDirectory)/**"],
            resources: resources,
            dependencies: dependencies.map { convertFeatureDependency($0) },
            settings: settings
        )
        targets.append(mainTarget)
        
        if hasTests {
            let testsTarget = Target.target(
                name: "\(name)Tests",
                destinations: ProjectConfig.defaultDestinations,
                product: .unitTests,
                bundleId: "\(ProjectConfig.bundleIdPrefix).feature.\(name.lowercased()).tests",
                deploymentTargets: deploymentTarget.toTuist,
                infoPlist: .default,
                sources: ["\(ProjectConfig.testsDirectory)/**"],
                dependencies: [.target(name: name)] + testDependencies.map { convertFeatureDependency($0) }
            )
            targets.append(testsTarget)
        }

        // Example 타겟
        if hasExample {
            let exampleTarget = makeExampleTarget(
                name: name,
                bundleIdPrefix: "\(ProjectConfig.bundleIdPrefix).feature",
                deploymentTarget: deploymentTarget,
                dependencies: exampleDependencies.map { convertFeatureDependency($0) }
            )
            targets.append(exampleTarget)
        }

        return Project(
            name: name,
            options: .options(automaticSchemesOptions: .disabled),
            targets: targets,
            schemes: [makeScheme(name: name, hasTests: hasTests, hasExample: hasExample)]
        )
    }

    /// App 모듈 생성
    /// - Parameters:
    ///   - name: 모듈 이름 (예: "AppMain")
    ///   - dependencies: 의존성 목록 (AppDependency만)
    ///   - deploymentTarget: 배포 타겟 (기본값: .iOS16)
    /// - Returns: Project
    public static func makeApp(
        name: String,
        dependencies: [AppDependency] = [],
        deploymentTarget: ModuleDeploymentTarget = .iOS16,
        hasTests: Bool = false,
        testDependencies: [AppDependency] = []
    ) -> Project {
        var targets: [Target] = []

        let appTarget = Target.target(
            name: name,
            destinations: ProjectConfig.defaultDestinations,
            product: .app,
            bundleId: "\(ProjectConfig.bundleIdPrefix).app.\(name.lowercased())",
            deploymentTargets: deploymentTarget.toTuist,
            infoPlist: .default,
            sources: ["\(ProjectConfig.sourcesDirectory)/**"],
            dependencies: dependencies.map { convertAppDependency($0) }
        )
        targets.append(appTarget)

        if hasTests {
            let testsTarget = Target.target(
                name: "\(name)Tests",
                destinations: ProjectConfig.defaultDestinations,
                product: .unitTests,
                bundleId: "\(ProjectConfig.bundleIdPrefix).app.\(name.lowercased()).tests",
                deploymentTargets: deploymentTarget.toTuist,
                infoPlist: .default,
                sources: ["\(ProjectConfig.testsDirectory)/**"],
                dependencies: [.target(name: name)] + testDependencies.map { convertAppDependency($0) }
            )
            targets.append(testsTarget)
        }

        return Project(
            name: name,
            options: .options(automaticSchemesOptions: .disabled),
            targets: targets,
            schemes: [makeScheme(name: name, hasTests: hasTests, hasExample: false)]
        )
    }

    // MARK: - Private Helpers

    /// Scheme 생성 헬퍼
    /// - Parameters:
    ///   - name: 모듈 이름
    ///   - hasTests: Tests 타겟 포함 여부
    ///   - hasExample: Example 타겟 포함 여부
    /// - Returns: Scheme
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

    private static func makeExampleTarget(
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
