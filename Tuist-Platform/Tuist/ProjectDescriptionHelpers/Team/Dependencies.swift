import ProjectDescription

/// `Project.swift`가 참조하는 팀 공용 의존성 맵.
public enum Dependencies {

    // MARK: - Feature 모듈 의존성

    public static let featureHome: [FeatureDependency] = [
        .core("CoreDomain"),
    ]
}
