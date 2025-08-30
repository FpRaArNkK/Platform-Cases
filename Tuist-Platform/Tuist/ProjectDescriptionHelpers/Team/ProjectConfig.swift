import ProjectDescription

/// 팀 커스터마이징 가능한 프로젝트 공통 설정.
/// Platform 레이어는 하드코딩 대신 이 값을 참조한다.
public enum ProjectConfig {

    /// 번들 ID prefix (예: "com.company", "io.tuistplatform")
    public static let bundleIdPrefix: String = "io.tuistplatform"

    /// 기본 지원 디바이스
    public static let defaultDestinations: Destinations = [.iPhone, .iPad]

    /// 모듈 루트 경로 (예: "Modules")
    public static let modulesRoot: String = "Modules"

    /// 소스 디렉토리 이름
    public static let sourcesDirectory: String = "Sources"

    /// 테스트 디렉토리 이름
    public static let testsDirectory: String = "Tests"

    /// Example 소스 디렉토리
    public static let examplesSourcesDirectory: String = "Examples/Sources"

    /// Example 리소스 디렉토리
    public static let examplesResourcesDirectory: String = "Examples/Resources"
}
