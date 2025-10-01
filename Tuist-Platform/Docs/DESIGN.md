# Tuist-Platform Design Notes

## 설계 목표
- Tuist API 사용을 `ModuleFactory`로 수렴해 정책을 코드로 강제한다.
- 팀 단위에서 동일한 모듈 구조와 검증 흐름을 반복 가능하게 만든다.

## 핵심 구조

### ModuleFactory 중심 설계
- `makeCore`, `makeFeature`, `makeApp`이 모듈 생성의 단일 진입점이다.
- 타겟/테스트/예제/설정/정책 가드를 중앙에서 처리한다.
- 모듈별 편차를 줄이고 정책 누락을 compile 또는 generate 단계에서 조기 차단한다.

### 의존성 타입 제약
- `CoreDependency`: Core 계열 의존성 모델.
- `FeatureDependency`: Feature 모듈에서 사용할 의존성 모델.
- `AppDependency`: App 모듈에서 Core/Feature 조립을 위한 의존성 모델.
- 타입 수준 제약으로 Feature → Feature, Core → Feature 같은 금지 방향을 차단한다.

## 주요 설계 포인트

### Info.plist Factory
- 공통 Info.plist를 중앙화하고 모듈별 값을 병합한다.
- 효과: 기본 설정 중복을 줄이고 모듈별 override 지점을 고정한다.

### Scheme Factory
- 자동 스킴 생성 대신 명시적 스킴을 사용한다.
- 효과: Run/Test 구성을 팀 규칙에 맞게 표준화한다.

### CLI Scaffold
- 템플릿 기반 모듈 생성을 제공한다.
- 효과: 신규 모듈 생성 속도와 구조 일관성을 함께 확보한다.

### Path-aware Dependency
- `.core(name:, path:)` 형태를 지원해 다중 경로/계층 시나리오를 수용한다.
- 효과: 구조 확장성을 열어 두면서 기존 `.core("...")`와 공존한다.

### Resources 정책
- `resources`를 사용하는 모듈에서 `.staticFramework`를 금지한다.
- `resources + .staticFramework`는 fail-fast로 즉시 차단한다.
- 효과: 런타임 이슈를 generate 단계에서 먼저 드러낸다.

## 트레이드오프
- 장점: 정책 일관성, 온보딩 단순화, 검증 자동화.
- 비용: Factory/스크립트 정책을 따라야 하므로 모듈별 자유도는 낮아진다.

## 운영 원칙
- 설계 의도 변경은 코드와 검증 스크립트를 먼저 수정하고 문서를 맞춘다.
- 이 문서는 구현 디테일보다는 helper 책임과 제약을 확인할 때 읽는다.
