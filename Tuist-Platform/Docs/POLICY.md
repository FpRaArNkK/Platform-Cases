# Tuist-Platform Policy

## 목적
- `Tuist-Platform/`만 따로 봐도 코드/검증 경계를 빠르게 확인할 수 있게 정리한다.

## 정책 우선순위
1. 반복 제거 (Eliminate Repetition)
2. 표준화 (Standardization)
3. 정책 단일화 (Single Source)
4. 검증 자동화 (Validation)

## 핵심 정책

### 1) 의존성 방향
- Feature → Core: 허용
- Core → Core: 허용
- Feature → Feature: 금지
- Core → Feature: 금지

### 2) Factory 강제
- 모듈 생성은 `ModuleFactory.makeCore` / `ModuleFactory.makeFeature` / `ModuleFactory.makeApp`를 사용한다.
- `Project()` 직접 사용으로 정책을 우회하지 않는다.

### 3) 네이밍 prefix
- Core 모듈은 `Core` prefix를 사용한다.
- Feature 모듈은 `Feature` prefix를 사용한다.
- Shared 계열은 팀 합의된 예외만 허용한다.

### 4) Build Settings 오버라이드
- 화이트리스트 기반으로만 허용한다.
- 화이트리스트 외 항목은 정책 위반으로 본다.

### 5) Resources 정책
- `resources`를 사용하는 모듈은 `productType: .framework`를 명시한다.
- `resources + .staticFramework` 조합은 금지다.
- 금지 조합은 fail-fast 메시지로 즉시 실패해야 한다.

### 6) 검증 규칙
- 빠른 smoke check는 `mise exec -- tuist generate --path Modules/AppMain`로 본다.
- 변경 후 `./scripts/validate_tuist_platform.sh`를 기본 회귀 검증으로 실행한다.
- 순환 의존성은 `./scripts/check_cycles.sh`로 확인한다.
- 완료 단위 변경 시 관련 문서를 즉시 반영한다.

## 금지 패턴
- Feature가 Feature를 참조하는 의존성 추가
- Core가 Feature를 참조하는 역방향 의존성 추가
- Factory 없이 `Project()` 직접 생성
- 정책에 없는 Build Settings 오버라이드
- `resources`가 있는데 `.staticFramework`를 사용하는 설정

## 운영 원칙
- 정책 변경 시 코드와 검증 스크립트를 먼저 수정하고 문서를 동기화한다.
