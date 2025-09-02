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

    // MARK: - Feature 모듈 의존성
    
    public static let featureHome: [FeatureDependency] = [
        .core("CoreDomain"),
    ]
}
