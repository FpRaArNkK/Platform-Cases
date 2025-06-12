import ProjectDescription

/// 프로젝트 전체 의존성 맵
/// 
/// 사용 예시:
/// ```swift
/// ModuleFactory.makeFeature(
///     name: "FeatureHome",
///     dependencies: Dependencies.featureHome
/// )
/// ```
public enum Dependencies {
    
    // MARK: - Core 모듈 의존성
    
    public static let coreKit: [CoreDependency] = [
        // 예: 다른 Core 모듈에 의존
        // .core("CoreNetwork"),
    ]
    
    // MARK: - Feature 모듈 의존성
    
    public static let featureHome: [FeatureDependency] = [
        // 예: Core 모듈에 의존
        // .core("CoreKit"),
        // .external("SnapKit"),
    ]
}
