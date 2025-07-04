# Tuist-Platform

Tuist `ProjectDescriptionHelpers` 래퍼 시스템.

## 목적

- 반복 제거
- 표준화
- 정책 통합
- 검증 자동화

## 구조

```
Tuist/
└── ProjectDescriptionHelpers/
    ├── Platform/    ← 래퍼 시스템 (공통)
    └── Team/        ← 팀 커스터마이징
```

## Requirements

- Tuist 4.52.2
- iOS 16.0+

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

- `Modules/CoreKit/` - Core 모듈 예시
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

**Core 모듈 참조**:
```swift
ModuleFactory.makeFeature(
    name: "FeatureProfile",
    dependencies: [
        .core("CoreKit"),
        .core("CoreNetwork")
    ]
)
```

**External 패키지** (SPM):
```swift
dependencies: [
    .external("Alamofire"),
    .external("RxSwift")
]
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

**사용 예시**: [Modules/CoreKit/](Modules/CoreKit/)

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

