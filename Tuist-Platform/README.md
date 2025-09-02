# Tuist-Platform

Tuist `ProjectDescriptionHelpers` 래퍼 시스템.

## 목적

- 반복 제거
- 표준화
- 정책 통합
- 검증 자동화

## 프로젝트 성격

- 이 프로젝트는 앱 완성본이 아니라, 팀이 앱 프로젝트를 안정적으로 구성하기 위한 Tuist 플랫폼 기준선입니다.
- 현재 모듈은 정책/검증 파이프라인을 증명하기 위한 스켈레톤 성격이며, 실사용 화면/로직은 후속 `SampleApp`에서 확장합니다.
- `SampleApp`은 `Network`, `ImagePipeline`, `ObservabilityKit` 같은 실모듈을 연결하는 통합 예제로 발전시킵니다.

## 구조

```
Tuist/
└── ProjectDescriptionHelpers/
    ├── Platform/    ← 래퍼 시스템 (공통)
    └── Team/        ← 팀 커스터마이징
```

## Prerequisites

### mise (필수)
이 프로젝트는 Tuist 버전 관리를 위해 mise를 사용합니다.

**설치**:
```bash
curl https://mise.run | sh
```

**Tuist 버전**: 4.52.2 (`.mise.toml`에서 자동 관리)

**검증**:
```bash
mise exec -- tuist version
# 출력: 4.52.2
```

### 요구사항
- iOS 16.0+

## Remote Docs

원격 전달/리뷰 상황에서 필요한 최소 문서 세트입니다.

- [POLICY](Docs/POLICY.md)
- [VALIDATION](Docs/VALIDATION.md)
- [DESIGN](Docs/DESIGN.md)
- [MODULE_CLASSIFICATION](Docs/MODULE_CLASSIFICATION.md)
- [APP_MODULE_POLICY](Docs/APP_MODULE_POLICY.md)

---

## M2: 사용 예시

### Core 모듈 생성

```bash
mkdir -p Modules/MyCoreModule/Sources
mkdir -p Modules/MyCoreModule/Tests
```

**Modules/MyCoreModule/Project.swift**:
```swift
import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeCore(
    name: "MyCoreModule",
    hasTests: true
)
```

### Feature 모듈 생성

```bash
mkdir -p Modules/MyFeature/Sources
mkdir -p Modules/MyFeature/Tests
```

**Modules/MyFeature/Project.swift**:
```swift
import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeFeature(
    name: "MyFeature",
    dependencies: [
        .core("MyCoreModule")
    ],
    hasTests: true
)
```

### 빌드

```bash
cd Modules/MyCoreModule
tuist generate
xcodebuild -scheme MyCoreModule build
```

### 예시 모듈

- `Modules/CoreDomain/` - Core 모듈 예시
- `Modules/FeatureHome/` - Feature 모듈 예시

---

## 고급 사용법

### Product Type

**Static Framework** (기본값):
```swift
ModuleFactory.makeCore(
    name: "MyCore",
    productType: .staticFramework
)
```

**Dynamic Framework**:
```swift
ModuleFactory.makeCore(
    name: "MyCore",
    productType: .framework
)
```

### Resources 정책 (M17)

리소스를 사용하는 모듈은 `resources`를 지정하고 `productType: .framework`를 명시해야 합니다.

```swift
ModuleFactory.makeCore(
    name: "CoreDesignSystem",
    productType: .framework,
    resources: ["Resources/**"]
)
```

정책상 아래 조합은 허용되지 않습니다.

```swift
ModuleFactory.makeCore(
    name: "CoreDesignSystem",
    resources: ["Resources/**"]   // productType 기본값: .staticFramework
)
```

위 경우 generate 시 즉시 실패합니다:

```text
[ModuleFactory] Resources require .framework. Set productType: .framework for module 'CoreDesignSystem'.
```

### Deployment Target

```swift
ModuleFactory.makeCore(
    name: "MyCore",
    deploymentTarget: .iOS17  // iOS 17.0+
)
```

**옵션**:
- `.iOS16` (기본값) - iOS 16.0+
- `.iOS17` - iOS 17.0+
- `.iOS18` - iOS 18.0+

### 의존성 설정

### 의존성 단일 소스 정책 (M18A)

Core/Feature 모듈은 `Project.swift`에서 inline dependencies를 직접 선언하지 않고, 반드시 `Dependencies.*`를 경유해야 합니다.

**허용**:
```swift
let project = ModuleFactory.makeFeature(
    name: "FeatureHome",
    dependencies: Dependencies.featureHome
)
```

**금지**:
```swift
let project = ModuleFactory.makeFeature(
    name: "FeatureHome",
    dependencies: [
        .core("CoreDomain")
    ]
)
```

위반 시 `./scripts/validate_tuist_platform.sh` Layer 10에서 실패하며 `exit 10`을 반환합니다.

**Core 모듈 참조**:
```swift
extension Dependencies {
    public static let featureProfile: [FeatureDependency] = [
        .core("CoreDomain"),
        .core("CoreNetwork")
    ]
}
```

```swift
ModuleFactory.makeFeature(
    name: "FeatureProfile",
    dependencies: Dependencies.featureProfile
)
```

**External 패키지** (SPM):
```swift
extension Dependencies {
    public static let featureNetwork: [FeatureDependency] = [
        .external("Alamofire"),
        .external("RxSwift")
    ]
}
```

### Tests 비활성화

```swift
ModuleFactory.makeCore(
    name: "CoreUtility",
    hasTests: false  // Tests 타겟 생성 안함
)
```

### Example 타겟 (M4)

모듈별 독립 실행 가능한 Example App을 생성할 수 있습니다.

**디렉토리 구조**:
```bash
mkdir -p Modules/MyModule/Examples/Sources
mkdir -p Modules/MyModule/Examples/Resources
```

**Project.swift**:
```swift
ModuleFactory.makeCore(
    name: "MyModule",
    hasExample: true  // [Name]Example App 타겟 생성
)
```

**Examples/Sources/AppDelegate.swift**:
```swift
import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = UIViewController()
        window?.rootViewController?.view.backgroundColor = .white
        window?.makeKeyAndVisible()
        return true
    }
}
```

**빌드**:
```bash
cd Modules/MyModule
tuist generate
xcodebuild -project MyModule.xcodeproj -target MyModuleExample \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO \
  build
```

**사용 예시**: [Modules/CoreDomain/](Modules/CoreDomain/)

### Build Settings 오버라이드 (M6)

팀 정책으로 허용된 Build Settings만 오버라이드할 수 있습니다.

**허용된 설정 (화이트리스트)**:
- `enableUserScriptSandboxing`: Tuist 기본 이슈 대응용
- `strictConcurrency`: Swift 6 Concurrency 대비
- `preprocessorMacros`: Debug/Release 분기용 매크로

**사용 예시**:

```swift
ModuleFactory.makeCore(
    name: "MyCore",
    overrides: [
        .strictConcurrency: "complete"
    ]
)
```

**여러 설정 동시 적용**:

```swift
ModuleFactory.makeFeature(
    name: "MyFeature",
    dependencies: [.core("CoreDomain")],
    overrides: [
        .strictConcurrency: "complete",
        .preprocessorMacros: "DEBUG=1"
    ]
)
```

**제약사항**:
- 화이트리스트에 없는 설정은 **컴파일 타임에 차단**됩니다
- 새로운 설정이 필요한 경우 `Platform/BuildSettings.swift`를 수정해야 합니다

**참조**: [Decision Record 005 - Build Settings 화이트리스트](../../Docs/Tuist/Decisions/005-build-settings-whitelist.md)

### CoreTestSupport 공유 모듈 (M5)

테스트 코드에서 공통으로 사용하는 Mock 객체와 Helper 함수를 제공하는 공유 모듈입니다.

**위치**: `Modules/CoreTestSupport`

**제공 기능**:
- `TestHelper`: 테스트용 유틸리티 함수
  - `randomString(length:)`: 랜덤 문자열 생성
  - `wait(seconds:)`: 비동기 테스트용 대기 함수
- `MockCoreComponent`: 테스트용 Mock 객체 예시

**사용 방법**:

Tests 타겟에서 CoreTestSupport를 import하여 사용합니다.

```swift
import XCTest
@testable import CoreDomain
import CoreTestSupport

final class CoreDomainTests: XCTestCase {
    func testWithMock() {
        let mock = MockCoreComponent()
        let result = mock.performAction(input: "test")

        XCTAssertEqual(mock.callCount, 1)
        XCTAssertEqual(result, "Mock: test")
    }

    func testRandomString() {
        let str = TestHelper.randomString(length: 10)
        XCTAssertEqual(str.count, 10)
    }
}
```

**Project.swift 설정**:

정책상 모듈은 `Project()`를 직접 생성하지 않고 `ModuleFactory`를 사용합니다.

```swift
import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeCore(
    name: "CoreDomain",
    dependencies: Dependencies.coreKit,
    hasTests: true,
    hasExample: true
)
```

의존성도 `Project.swift` 인라인 배열이 아니라 `Dependencies.*`를 통해 선언합니다.

**주의사항**:
- CoreTestSupport는 **Tests 타겟에서만** 사용해야 합니다
- Production 코드(`Sources`)에서는 절대 import하지 마세요

### 순환 의존성 검증 (M7)

모듈 간 순환 의존성(Cycle)을 자동으로 검출하는 스크립트가 포함되어 있습니다.

**검증 스크립트 실행**:
```bash
./scripts/check_cycles.sh
```

**통합 검증** (빌드 + 테스트 + 순환 의존성 체크):
```bash
./scripts/validate_tuist_platform.sh
```

**destination override (M18B)**:
```bash
# 기본값 사용
./scripts/validate_tuist_platform.sh

# 로컬 환경에 맞는 시뮬레이터로 override
VALIDATION_DESTINATION='platform=iOS Simulator,name=iPhone 15,OS=17.5' \
./scripts/validate_tuist_platform.sh
```

**CI 예시**:
```bash
export VALIDATION_DESTINATION='platform=iOS Simulator,name=iPhone 14 Pro,OS=16.0'
./scripts/validate_tuist_platform.sh
```

`VALIDATION_DESTINATION` 형식은 반드시 `platform=iOS Simulator,name=<Device>,OS=<Version>` 이어야 하며, 사용 가능한 시뮬레이터가 아니면 스크립트는 `exit 11`로 실패합니다.

**동작 방식**:
- `Team/Dependencies.swift`를 파싱하여 모듈 간 의존성 관계 추출
- `tsort` 유틸리티를 이용한 위상 정렬(Topological Sort)
- 순환 의존성 발견 시 에러 출력 및 종료 (Exit Code 1)

**예시 출력**:
```
✅ No cyclic dependencies detected.
```

또는 순환이 있는 경우:
```
❌ Cyclic dependency detected!
tsort output:
  tsort: cycle in data
  tsort: CoreDomain
  tsort: CoreNetwork
```

**주의사항**:
- 주석 처리된 의존성(`//`)은 검사 대상에서 제외됩니다
- 의존성 정의 포맷 변경 시 스크립트 수정 필요

### Info.plist Factory (M8)

모든 모듈에 공통으로 적용될 Info.plist 설정을 한 곳에서 관리할 수 있습니다.

**공통 설정 위치**: `Tuist/ProjectDescriptionHelpers/Team/Settings.swift`

```swift
public enum BaseSettings {
    public static let baseInfoPlist: [String: Plist.Value] = [
        "CFBundleDevelopmentRegion": "ko_KR",
        "UISupportedInterfaceOrientations": [
            "UIInterfaceOrientationPortrait"
        ]
    ]
}
```

**자동 병합**:

`ModuleFactory`를 사용하면 `baseInfoPlist` 설정이 자동으로 적용됩니다.

```swift
ModuleFactory.makeCore(
    name: "MyCore"
    // baseInfoPlist가 자동으로 병합됨
)
```

**커스텀 설정 추가**:

모듈별로 추가 Info.plist 설정이 필요한 경우 `infoPlist` 파라미터로 전달합니다.

```swift
ModuleFactory.makeFeature(
    name: "MyFeature",
    dependencies: [.core("CoreDomain")],
    infoPlist: [
        "NSCameraUsageDescription": "카메라 권한이 필요합니다",
        "NSPhotoLibraryUsageDescription": "사진 라이브러리 접근이 필요합니다"
    ]
)
```

**병합 규칙**:
- Base + Custom 병합 (Dictionary.merging 사용)
- 충돌 시 **Custom이 우선**
- 최종 결과: `.extendingDefault(with: merged)`

**예시 (충돌 시)**:

```swift
// Base
BaseSettings.baseInfoPlist = [
    "CFBundleDevelopmentRegion": "ko_KR"
]

// Custom
infoPlist: [
    "CFBundleDevelopmentRegion": "en_US"  // 덮어쓰기
]

// 결과: "en_US" (Custom 우선)
```

**주의사항**:
- `BaseSettings.baseInfoPlist` 수정 시 모든 모듈에 영향
- 권한 설명(`NSCameraUsageDescription` 등)은 모듈별로 커스터마이징 권장

### Scheme Factory (M9)

모듈별 Scheme을 **명시적으로 생성**해 Test/Run 구성을 표준화합니다.

**동작 요약**:
- `Project`에 `options: .options(automaticSchemesOptions: .disabled)` 적용
- `schemes: [Scheme]`를 주입하여 자동 생성 스킴 제거
- 이름 규칙: `[Name]`, Example은 `[Name]Example`

**Action 규칙**:
- `hasTests: true`면 Test Action에 `[Name]Tests` 추가
- `hasExample: true`면 Run Action은 `[Name]Example` 실행
- `hasExample: false`면 Run Action은 `[Name]`를 가리킴

**사용 예시**:
```swift
ModuleFactory.makeFeature(
    name: "FeatureHome",
    hasTests: true,
    hasExample: false
)
```

**스킴 정리**:
- 기존 스킴이 남아 보이면 `mise exec -- tuist clean` 후 재생성

### CLI Scaffold (M10)

`tuist scaffold`로 Core/Feature 모듈을 빠르게 생성합니다.

**사용 예시**:
```bash
mise exec -- tuist scaffold module --name CoreFoo --module_type core --has-tests true --has-example false
mise exec -- tuist scaffold module --name FeatureBar --module_type feature --has-tests true --has-example true
mise exec -- tuist scaffold module --name CoreDesignSystem --module_type core --has-tests true --has-example false --has-resources true
```

**파라미터**:
- `name`: 모듈 이름 (예: `CoreFoo`)
- `module_type`: `core` 또는 `feature`
- `hasTests`: 테스트 타겟 생성 여부
- `hasExample`: Example 앱 타겟 생성 여부
- `hasResources`: 모듈 리소스(`Resources/**`) 생성 여부. `true`면 `Project.swift`에 `productType: .framework`와 `resources`가 자동 반영됨

**생성 결과**:
- `Modules/{Name}/` 디렉토리와 기본 파일 생성
- `hasResources: true`면 `Modules/{Name}/Resources/.gitkeep` 생성
- `Tuist/ProjectDescriptionHelpers/Team/Dependencies+{Name}.swift` 자동 생성

**주의사항**:
- `Dependencies.swift`는 직접 수정하지 않고 확장 파일을 사용합니다
- `hasTests/hasExample`이 false여도 디렉토리는 생성되며, 타겟만 비활성화됩니다
- 리소스가 필요한 모듈은 반드시 `.framework`를 사용해야 합니다 (자동 전환 없음)

---

## 제약사항

### 의존성 방향 규칙

```
Feature → Core  ✅ 허용
Feature → Feature  ❌ 금지 (컴파일 에러)
Core → Core  ✅ 허용
Core → Feature  ❌ 금지 (컴파일 에러)
```

**타입 시스템으로 강제**:
- `FeatureDependency`에는 `.feature()` case가 없음
- Feature 모듈은 다른 Feature에 의존할 수 없음
- 의존성 방향 위반은 컴파일 타임에 방지됨
