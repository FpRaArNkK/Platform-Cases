import ProjectDescription

/// Core 모듈이 사용할 수 있는 의존성
/// - Core → Core ✅
/// - Core → External ✅
public enum CoreDependency: Sendable {
    case core(String)       // 다른 Core 모듈
    case external(String)   // 외부 패키지
}

/// Feature 모듈이 사용할 수 있는 의존성
/// - Feature → Core ✅
/// - Feature → External ✅
/// - Feature → Feature ❌ (타입 자체가 없음)
public enum FeatureDependency: Sendable {
    case core(String)       // Core 모듈만
    case external(String)   // 외부 패키지
    // .feature() 없음 → 컴파일 타임 차단
}
