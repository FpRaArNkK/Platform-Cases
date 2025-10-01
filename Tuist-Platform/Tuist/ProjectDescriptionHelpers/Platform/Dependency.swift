import ProjectDescription

/// Core 모듈 전용 의존성 타입.
public enum CoreDependency: Sendable {
    case core(String) // Modules/{name}
    case coreAtPath(name: String, path: String) // {path}/{name}
    case external(String)

    /// public API는 유지하고, path-aware 저장만 분리한다.
    public static func core(name: String, path: String) -> Self {
        .coreAtPath(name: name, path: path)
    }
}

/// Feature 모듈 전용 의존성 타입.
public enum FeatureDependency: Sendable {
    case core(String) // Modules/{name}
    case coreAtPath(name: String, path: String) // {path}/{name}
    case external(String)

    /// public API는 유지하고, path-aware 저장만 분리한다.
    public static func core(name: String, path: String) -> Self {
        .coreAtPath(name: name, path: path)
    }
}

/// App 조립 모듈 전용 의존성 타입.
public enum AppDependency: Sendable {
    case core(String) // Modules/{name}
    case coreAtPath(name: String, path: String) // {path}/{name}
    case feature(String) // Modules/{name}
    case featureAtPath(name: String, path: String) // 커스텀 경로: {path}/{name}
    case external(String)

    /// public API는 유지하고, path-aware 저장만 분리한다.
    public static func core(name: String, path: String) -> Self {
        .coreAtPath(name: name, path: path)
    }

    /// public API는 유지하고, path-aware 저장만 분리한다.
    public static func feature(name: String, path: String) -> Self {
        .featureAtPath(name: name, path: path)
    }
}
