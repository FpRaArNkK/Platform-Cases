import ProjectDescription

/// Platform helper가 참조하는 팀 공용 경로/식별자 설정.
public enum ProjectConfig {

    /// 모든 모듈 bundle ID의 공통 prefix.
    public static let bundleIdPrefix: String = "io.tuistplatform"

    /// 기본 지원 디바이스.
    public static let defaultDestinations: Destinations = [.iPhone, .iPad]

    /// 모듈 루트 디렉토리.
    public static let modulesRoot: String = "Modules"

    /// 기본 소스 디렉토리.
    public static let sourcesDirectory: String = "Sources"

    /// 기본 테스트 디렉토리.
    public static let testsDirectory: String = "Tests"

    /// Example 소스 디렉토리.
    public static let examplesSourcesDirectory: String = "Examples/Sources"

    /// Example 리소스 디렉토리.
    public static let examplesResourcesDirectory: String = "Examples/Resources"
}
