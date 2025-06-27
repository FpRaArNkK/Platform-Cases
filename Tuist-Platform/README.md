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
