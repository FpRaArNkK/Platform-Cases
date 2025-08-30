# Team — 팀 커스터마이징 영역

이 디렉토리는 **팀에서 관리하는 영역**입니다.

## 파일 구조

- `Dependencies.swift`: 전체 의존성 맵 (Single Source of Truth)
- `Settings.swift`: 공통 Info.plist 기본값
- `ProjectConfig.swift`: 팀 커스터마이징 가능한 프로젝트 설정값(번들 prefix/경로/destinations)

## 사용 방법

1. `Dependencies.swift`에 모듈 의존성 정의
2. 필요 시 `ProjectConfig.swift`에서 팀별 기본값 조정
3. `Project.swift`에서 `ModuleFactory`와 함께 사용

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
- `ProjectConfig`의 경로 변경 시 검증 스크립트 변수화(PT3) 반영 전까지는 일부 스크립트와 불일치할 수 있음
