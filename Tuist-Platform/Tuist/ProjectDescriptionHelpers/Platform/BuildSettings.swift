import ProjectDescription

/// 팀 정책으로 허용한 Build Settings만 노출한다.
public enum OverridableSettings: String {
    /// Tuist 기본 스크립트 실행 이슈 대응용.
    case enableUserScriptSandboxing = "ENABLE_USER_SCRIPT_SANDBOXING"

    /// Swift strict concurrency 레벨.
    case strictConcurrency = "SWIFT_STRICT_CONCURRENCY"

    /// Debug/Release 분기나 feature flag용 매크로.
    case preprocessorMacros = "GCC_PREPROCESSOR_DEFINITIONS"
}

extension OverridableSettings {
    /// 화이트리스트 기반 override를 Tuist `Settings`로 바꾼다.
    public static func toTuistSettings(_ overrides: [OverridableSettings: SettingValue]) -> Settings {
        let baseSettings: [String: SettingValue] = overrides.reduce(into: [:]) { result, pair in
            result[pair.key.rawValue] = pair.value
        }
        return .settings(base: baseSettings)
    }
}
