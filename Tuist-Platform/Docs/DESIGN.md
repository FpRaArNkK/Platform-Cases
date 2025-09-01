# Tuist-Platform Design Notes

## 설계 목표
- Tuist API 사용을 `ModuleFactory`로 수렴해 정책을 코드로 강제한다.
- 팀 단위에서 동일한 모듈 구조와 검증 흐름을 반복 가능하게 만든다.

## 핵심 구조

### ModuleFactory 중심 설계
- `makeCore`, `makeFeature`, `makeApp`이 모듈 생성의 단일 진입점이다.
- 타겟/테스트/예제/설정/정책 가드를 중앙에서 처리한다.
- 목적: 모듈별 편차를 줄이고 정책 누락을 컴파일 또는 generate 단계에서 조기 차단.

### 의존성 타입 제약
- `CoreDependency`: Core 계열 의존성 모델.
- `FeatureDependency`: Feature 모듈에서 사용할 의존성 모델.
- `AppDependency`: App 모듈에서 Core/Feature 조립을 위한 의존성 모델.
- 타입 수준 제약으로 Feature → Feature, Core → Feature 같은 금지 방향을 차단한다.

## 주요 확장 의도

### Info.plist Factory
- 공통 Info.plist를 중앙화하고 모듈별 값을 병합한다.
- 효과: 중복 제거 + 기본 정책 일관성 유지.

### Scheme Factory
- 자동 스킴 생성 대신 명시적 스킴을 사용한다.
- 효과: Run/Test 구성을 팀 규칙에 맞게 표준화.

### CLI Scaffold
- 템플릿 기반 모듈 생성을 제공한다.
- 효과: 신규 모듈 생성 속도와 구조 일관성 확보.

### Path-aware Dependency
- `.core(name:, path:)` 형태를 지원해 다중 경로/계층 시나리오를 수용한다.
- 효과: 구조 확장성 확보, 기존 `.core("...")`와 공존.

### Resources 정책
- `resources`를 사용하는 모듈에서 `.staticFramework`를 금지한다.
- `resources + .staticFramework`는 fail-fast로 즉시 차단한다.
- 효과: 런타임 이슈를 generate 단계에서 조기 노출.

## 트레이드오프
- 장점: 정책 일관성, 온보딩 단순화, 검증 자동화.
- 비용: Factory/스크립트 정책을 따라야 하므로 모듈별 자유도는 낮아진다.

## 운영 원칙
- 설계 의도 변경은 코드와 검증 스크립트를 먼저 수정하고 문서를 맞춘다.
- 이 문서는 프로젝트 내부 설계 기준 문서로 사용한다.
