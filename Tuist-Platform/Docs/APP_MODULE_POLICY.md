# APP MODULE POLICY (M20 MC1/MC2)

- Status: Accepted (Scope 3.2 설계 기준)
- Owner: Tuist Track
- Last Updated: 2026-02-08

## 1) Context

Cycle 3 Scope 3.2에서 App 조립 레이어(`AppDependency`, `ModuleFactory.makeApp`)를 도입하려고 한다.
기존 정책은 Core/Feature 경계에 집중되어 있어, App 레이어를 추가할 때 허용/금지 경계와 validate 확장 기준을 먼저 고정할 필요가 있다.

## 2) Decision Criteria

1. 기존 Core/Feature 정책과 충돌 없이 확장 가능해야 한다.
2. 컴파일 타임 타입 제한과 validate 정책이 같은 방향을 바라봐야 한다.
3. 기존 모듈 호출부를 깨지 않는 점진적 도입이 가능해야 한다.

## 3) Accepted Policy

### 3.1 의존성 방향

```text
App     -> Core ✅ | Feature ✅ | App ❌
Feature -> Core ✅ | Feature ❌ | App ❌
Core    -> Core ✅ | Feature ❌ | App ❌
```

### 3.2 타입 레벨 경계

`AppDependency`는 아래 의존성만 표현한다.

- `core(String)`
- `core(name:path:)`
- `feature(String)`
- `feature(name:path:)`
- `external(String)`

`app(String)` 계열은 제공하지 않는다. (App -> App 차단)

### 3.3 ModuleFactory API 경계

`makeApp`는 App 조립 전용 엔트리로 도입한다.

- 목적: App 루트 타겟 생성 (`.app` 고정)
- 입력: `dependencies: [AppDependency]`
- 비목적: Core/Feature 생성 API 대체

## 4) Validate 확장 기준 (MC2)

Layer 확장 기준은 아래와 같다.

1. Layer 8 (Factory + Prefix)
- `makeApp(` 사용 파일은 App prefix 규칙(`App*`)을 따라야 한다.

2. Layer 9 (Dependency target validation)
- `AppDependency.core("...")`는 `Core` prefix만 허용
- `AppDependency.feature("...")`는 `Feature` prefix만 허용
- 비허용 prefix는 정책 위반으로 실패

3. Layer 10 (Dependency Source Policy)
- App 모듈도 `dependencies: Dependencies.<key>` 경유만 허용
- inline array 직접 선언 금지

## 5) Trade-offs

- Gain:
  - App 조립 규칙을 코드/검증 정책으로 확장할 기준이 명확해진다.
  - Scope 3.2 후반 구현에서 재논의 비용을 줄인다.

- Cost:
  - validate 레이어 규칙이 늘어나 스크립트 복잡도가 증가한다.
  - App prefix 규칙이 팀 naming 규칙을 더 강하게 제약한다.

## 6) Deferred (Not Decided Yet)

아래 항목은 Scope 3.2 후반 구현 단계에서 확정한다.

- `makeApp` 세부 파라미터(`hasTests`, resources 허용 범위, scheme 정책)
- App용 template/scaffold 확장 시점
- App 검증을 shell에서 유지할지 Swift validator로 이관할지

This is a guess. 위 Deferred는 구현 난이도에 따라 Scope 3.3로 이월될 수 있다.
