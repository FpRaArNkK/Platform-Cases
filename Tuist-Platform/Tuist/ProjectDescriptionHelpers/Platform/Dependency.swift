import ProjectDescription

/// Core 모듈이 사용할 수 있는 의존성
/// - Core → Core ✅
/// - Core → External ✅
public enum CoreDependency: Sendable {
    case core(String)                          // 표준 경로: Modules/{name}
    case coreAtPath(name: String, path: String) // 커스텀 경로: {path}/{name}
    case external(String)                      // 외부 패키지

    /// `.core(name:path:)` API를 유지하면서 내부 저장 case를 분리한다.
    /// Swift 6.2의 동일 case-name 오버로드 패턴 매칭 이슈를 우회하기 위한 호환 레이어다.
    public static func core(name: String, path: String) -> Self {
        .coreAtPath(name: name, path: path)
    }
}

/// Feature 모듈이 사용할 수 있는 의존성
/// - Feature → Core ✅
/// - Feature → External ✅
/// - Feature → Feature ❌ (타입 자체가 없음)
public enum FeatureDependency: Sendable {
    case core(String)                          // 표준 경로: Modules/{name}
    case coreAtPath(name: String, path: String) // 커스텀 경로: {path}/{name}
    case external(String)                      // 외부 패키지

    /// `.core(name:path:)` API를 유지하면서 내부 저장 case를 분리한다.
    /// Swift 6.2의 동일 case-name 오버로드 패턴 매칭 이슈를 우회하기 위한 호환 레이어다.
    public static func core(name: String, path: String) -> Self {
        .coreAtPath(name: name, path: path)
    }
    // .feature() 없음 → 컴파일 타임 차단
}

/// App 모듈이 사용할 수 있는 의존성
/// - App → Core ✅
/// - App → Feature ✅
/// - App → External ✅
/// - App → App ❌ (타입 자체가 없음)
public enum AppDependency: Sendable {
    case core(String)                               // 표준 경로: Modules/{name}
    case coreAtPath(name: String, path: String)    // 커스텀 경로: {path}/{name}
    case feature(String)                            // 표준 경로: Modules/{name}
    case featureAtPath(name: String, path: String) // 커스텀 경로: {path}/{name}
    case external(String)                           // 외부 패키지

    /// `.core(name:path:)` API를 유지하면서 내부 저장 case를 분리한다.
    public static func core(name: String, path: String) -> Self {
        .coreAtPath(name: name, path: path)
    }

    /// `.feature(name:path:)` API를 유지하면서 내부 저장 case를 분리한다.
    public static func feature(name: String, path: String) -> Self {
        .featureAtPath(name: name, path: path)
    }
}
