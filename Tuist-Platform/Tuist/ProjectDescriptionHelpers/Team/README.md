# Team — 팀 커스터마이징 영역

이 디렉토리는 **팀에서 관리하는 영역**입니다.

## 파일 구조

- `Dependencies.swift`: 전체 의존성 맵 (Single Source of Truth)

## 사용 방법

1. `Dependencies.swift`에 모듈 의존성 정의
2. `Project.swift`에서 `ModuleFactory`와 함께 사용

예시:
```swift
import ProjectDescription
import ProjectDescriptionHelpers

let project = ModuleFactory.makeFeature(
    name: "FeatureHome",
    dependencies: Dependencies.featureHome
)
```

## 주의사항

- `Platform/` 디렉토리는 **수정 금지** (래퍼 시스템)
- `Team/`만 커스터마이징 가능
