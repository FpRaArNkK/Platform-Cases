import ProjectDescription

public enum ModuleFactory {
    
    /// Core 모듈 생성
    /// - Parameters:
    ///   - name: 모듈 이름 (예: "CoreKit")
    ///   - dependencies: 의존성 목록 (CoreDependency만)
    ///   - productType: 제품 타입 (기본값: .staticFramework)
    ///   - deploymentTarget: 배포 타겟 (기본값: .iOS16)
    ///   - hasTests: Tests 타겟 포함 여부 (기본값: false)
    ///   - hasExample: Example 타겟 포함 여부 (기본값: false)
    ///   - overrides: 오버라이드할 Build Settings (화이트리스트만 허용)
    ///   - infoPlist: 커스텀 Info.plist 설정 (baseInfoPlist와 병합됨)
    /// - Returns: Project
    public static func makeCore(
        name: String,
        dependencies: [CoreDependency] = [],
        productType: ModuleProductType = .staticFramework,
        deploymentTarget: ModuleDeploymentTarget = .iOS16,
        hasTests: Bool = false,
        hasExample: Bool = false,
        overrides: [OverridableSettings: SettingValue] = [:],
        infoPlist: [String: Plist.Value]? = nil
    ) -> Project {
        var targets: [Target] = []

        // Build Settings 적용
        let settings = overrides.isEmpty ? nil : OverridableSettings.toTuistSettings(overrides)

        // Info.plist 병합 (Base + Custom, Custom이 우선)
        let mergedInfoPlist = BaseSettings.baseInfoPlist.merging(infoPlist ?? [:]) { (_, new) in new }
        let finalInfoPlist: InfoPlist = .extendingDefault(with: mergedInfoPlist)

        // 주 타겟
        let mainTarget = Target.target(
            name: name,
            destinations: [.iPhone, .iPad],
            product: productType.toTuist,
            bundleId: "io.tuistplatform.core.\(name.lowercased())",
            deploymentTargets: deploymentTarget.toTuist,
            infoPlist: finalInfoPlist,
            sources: ["Sources/**"],
            dependencies: dependencies.map { convertCoreDependency($0) },
            settings: settings
        )
        targets.append(mainTarget)
        
        // Tests 타겟
        if hasTests {
            let testsTarget = Target.target(
                name: "\(name)Tests",
                destinations: [.iPhone, .iPad],
                product: .unitTests,
                bundleId: "io.tuistplatform.core.\(name.lowercased()).tests",
                deploymentTargets: deploymentTarget.toTuist,
                infoPlist: .default,
                sources: ["Tests/**"],
                dependencies: [.target(name: name)]
            )
            targets.append(testsTarget)
        }

        // Example 타겟
        if hasExample {
            let exampleTarget = makeExampleTarget(
                name: name,
                bundleIdPrefix: "io.tuistplatform.core",
                deploymentTarget: deploymentTarget
            )
            targets.append(exampleTarget)
        }

        return Project(
            name: name,
            targets: targets
        )
    }
    
    /// Feature 모듈 생성
    /// - Parameters:
    ///   - name: 모듈 이름 (예: "FeatureHome")
    ///   - dependencies: 의존성 목록 (FeatureDependency만, Feature 금지)
    ///   - productType: 제품 타입 (기본값: .staticFramework)
    ///   - deploymentTarget: 배포 타겟 (기본값: .iOS16)
    ///   - hasTests: Tests 타겟 포함 여부 (기본값: false)
    ///   - hasExample: Example 타겟 포함 여부 (기본값: false)
    ///   - overrides: 오버라이드할 Build Settings (화이트리스트만 허용)
    ///   - infoPlist: 커스텀 Info.plist 설정 (baseInfoPlist와 병합됨)
    /// - Returns: Project
    public static func makeFeature(
        name: String,
        dependencies: [FeatureDependency] = [],
        productType: ModuleProductType = .staticFramework,
        deploymentTarget: ModuleDeploymentTarget = .iOS16,
        hasTests: Bool = false,
        hasExample: Bool = false,
        overrides: [OverridableSettings: SettingValue] = [:],
        infoPlist: [String: Plist.Value]? = nil
    ) -> Project {
        var targets: [Target] = []

        // Build Settings 적용
        let settings = overrides.isEmpty ? nil : OverridableSettings.toTuistSettings(overrides)

        // Info.plist 병합 (Base + Custom, Custom이 우선)
        let mergedInfoPlist = BaseSettings.baseInfoPlist.merging(infoPlist ?? [:]) { (_, new) in new }
        let finalInfoPlist: InfoPlist = .extendingDefault(with: mergedInfoPlist)

        let mainTarget = Target.target(
            name: name,
            destinations: [.iPhone, .iPad],
            product: productType.toTuist,
            bundleId: "io.tuistplatform.feature.\(name.lowercased())",
            deploymentTargets: deploymentTarget.toTuist,
            infoPlist: finalInfoPlist,
            sources: ["Sources/**"],
            dependencies: dependencies.map { convertFeatureDependency($0) },
            settings: settings
        )
        targets.append(mainTarget)
        
        if hasTests {
            let testsTarget = Target.target(
                name: "\(name)Tests",
                destinations: [.iPhone, .iPad],
                product: .unitTests,
                bundleId: "io.tuistplatform.feature.\(name.lowercased()).tests",
                deploymentTargets: deploymentTarget.toTuist,
                infoPlist: .default,
                sources: ["Tests/**"],
                dependencies: [.target(name: name)]
            )
            targets.append(testsTarget)
        }

        // Example 타겟
        if hasExample {
            let exampleTarget = makeExampleTarget(
                name: name,
                bundleIdPrefix: "io.tuistplatform.feature",
                deploymentTarget: deploymentTarget
            )
            targets.append(exampleTarget)
        }

        return Project(
            name: name,
            targets: targets
        )
    }
    
    // MARK: - Private Helpers

    private static func makeExampleTarget(
        name: String,
        bundleIdPrefix: String,
        deploymentTarget: ModuleDeploymentTarget
    ) -> Target {
        return Target.target(
            name: "\(name)Example",
            destinations: [.iPhone, .iPad],
            product: .app,
            bundleId: "\(bundleIdPrefix).\(name.lowercased()).example",
            deploymentTargets: deploymentTarget.toTuist,
            infoPlist: .default,
            sources: ["Examples/Sources/**"],
            resources: ["Examples/Resources/**"],
            dependencies: [.target(name: name)]
        )
    }

    private static func convertCoreDependency(_ dep: CoreDependency) -> TargetDependency {
        switch dep {
        case .core(let name):
            return .project(target: name, path: .relativeToRoot("Modules/\(name)"))
        case .external(let name):
            return .external(name: name)
        }
    }
    
    private static func convertFeatureDependency(_ dep: FeatureDependency) -> TargetDependency {
        switch dep {
        case .core(let name):
            return .project(target: name, path: .relativeToRoot("Modules/\(name)"))
        case .external(let name):
            return .external(name: name)
        }
    }
}

