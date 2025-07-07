import ProjectDescription

/// Build Settings 오버라이드 가능한 화이트리스트
///
/// 팀 정책으로 허용된 Build Settings만 오버라이드할 수 있도록 제한합니다.
/// 새로운 설정이 필요한 경우 이 Enum을 확장해야 합니다.
///
/// ## 허용된 설정
/// - `enableUserScriptSandboxing`: Tuist 기본 이슈 대응용
/// - `strictConcurrency`: Swift 6 Concurrency 대비
/// - `preprocessorMacros`: Debug/Release 분기용 매크로
///
/// ## 참조
/// - Decision Record: `Docs/Tuist/Decisions/005-build-settings-whitelist.md`
public enum OverridableSettings: String {
    /// ENABLE_USER_SCRIPT_SANDBOXING
    /// Tuist의 기본 스크립트 실행 이슈 대응용
    case enableUserScriptSandboxing = "ENABLE_USER_SCRIPT_SANDBOXING"

    /// SWIFT_STRICT_CONCURRENCY
    /// Swift 6 Concurrency 모델 대비 (complete, targeted, minimal)
    case strictConcurrency = "SWIFT_STRICT_CONCURRENCY"

    /// GCC_PREPROCESSOR_DEFINITIONS
    /// Debug/Release 분기, Feature Flag 등 매크로 정의
    case preprocessorMacros = "GCC_PREPROCESSOR_DEFINITIONS"
}

extension OverridableSettings {
    /// OverridableSettings Dictionary를 Tuist Settings로 변환
    ///
    /// - Parameter overrides: 오버라이드할 설정 Dictionary
    /// - Returns: Tuist Settings 객체
    public static func toTuistSettings(_ overrides: [OverridableSettings: SettingValue]) -> Settings {
        let base: [String: SettingValue] = overrides.reduce(into: [:]) { result, pair in
            result[pair.key.rawValue] = pair.value
        }
        return .settings(base: base)
    }
}
