import ProjectDescription

/// 프로젝트 공통 설정
///
/// 사용 예시:
/// ```swift
/// ModuleFactory.makeCore(
///     name: "CoreKit",
///     infoPlist: BaseSettings.baseInfoPlist.merging(["CustomKey": "CustomValue"]) { $1 }
/// )
/// ```
public enum BaseSettings {

    // MARK: - Base Info.plist

    /// 모든 모듈에 공통으로 적용될 기본 Info.plist 설정
    ///
    /// **주의**: 이 설정은 모든 모듈에 자동으로 적용됩니다.
    /// 모듈별 커스텀 설정은 ModuleFactory 호출 시 `infoPlist` 파라미터로 전달하면 병합됩니다.
    public static let baseInfoPlist: [String: Plist.Value] = [
        // 개발 리전
        "CFBundleDevelopmentRegion": "ko_KR",

        // 지원 인터페이스 방향 (iPhone)
        "UISupportedInterfaceOrientations": [
            "UIInterfaceOrientationPortrait"
        ],

        // 지원 인터페이스 방향 (iPad)
        "UISupportedInterfaceOrientations~ipad": [
            "UIInterfaceOrientationPortrait",
            "UIInterfaceOrientationPortraitUpsideDown",
            "UIInterfaceOrientationLandscapeLeft",
            "UIInterfaceOrientationLandscapeRight"
        ]
    ]
}
