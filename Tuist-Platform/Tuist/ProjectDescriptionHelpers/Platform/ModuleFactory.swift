import ProjectDescription

public enum ModuleFactory {
    
    /// Core 모듈 생성
    /// - Parameters:
    ///   - name: 모듈 이름 (예: "CoreKit")
    ///   - dependencies: 의존성 목록 (CoreDependency만)
    ///   - productType: 제품 타입 (기본값: .staticFramework)
    ///   - deploymentTarget: 배포 타겟 (기본값: .iOS16)
    ///   - hasTests: Tests 타겟 포함 여부 (기본값: false)
    /// - Returns: Project (구현은 M2)
    public static func makeCore(
        name: String,
        dependencies: [CoreDependency] = [],
        productType: ModuleProductType = .staticFramework,
        deploymentTarget: ModuleDeploymentTarget = .iOS16,
        hasTests: Bool = false
    ) -> Project {
        fatalError("M2에서 구현 예정")
    }
    
    /// Feature 모듈 생성
    /// - Parameters:
    ///   - name: 모듈 이름 (예: "FeatureHome")
    ///   - dependencies: 의존성 목록 (FeatureDependency만, Feature 금지)
    ///   - productType: 제품 타입 (기본값: .staticFramework)
    ///   - deploymentTarget: 배포 타겟 (기본값: .iOS16)
    ///   - hasTests: Tests 타겟 포함 여부 (기본값: false)
    /// - Returns: Project (구현은 M2)
    public static func makeFeature(
        name: String,
        dependencies: [FeatureDependency] = [],
        productType: ModuleProductType = .staticFramework,
        deploymentTarget: ModuleDeploymentTarget = .iOS16,
        hasTests: Bool = false
    ) -> Project {
        fatalError("M2에서 구현 예정")
    }
}
