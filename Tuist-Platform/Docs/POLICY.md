# Tuist-Platform Policy

## 문서 목적
- 이 문서는 `Tuist-Platform/`만 단독 공유될 때 필요한 최소 정책을 제공한다.
- 상세 원문(SSOT)은 `/Users/parkminseo/My_Development_Storage/Swift/Study/Platform-Cases/Docs/Tuist/SSOT/`를 우선 기준으로 한다.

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
- 모듈 생성은 `ModuleFactory.makeCore` / `ModuleFactory.makeFeature`를 사용한다.
- `Project()` 직접 사용으로 정책을 우회하지 않는다.

### 3) 네이밍 prefix
- Core 모듈은 `Core` prefix를 사용한다.
- Feature 모듈은 `Feature` prefix를 사용한다.
- Shared 계열은 팀 합의된 예외만 허용한다.

### 4) Build Settings 오버라이드
- 화이트리스트 기반으로만 허용한다.
- 화이트리스트 외 항목은 정책 위반으로 본다.

### 5) Resources 정책 (M17)
- `resources`를 사용하는 모듈은 `productType: .framework`를 명시한다.
- `resources + .staticFramework` 조합은 금지다.
- 금지 조합은 fail-fast 메시지로 즉시 실패해야 한다.

### 6) 검증 및 완료 규칙
- 변경 후 `./scripts/validate_tuist_platform.sh`를 기본 검증으로 실행한다.
- 순환 의존성은 `./scripts/check_cycles.sh`로 확인한다.
- Phase/Milestone/Cycle 완료 시 `STATUS.md`를 즉시 반영한다.

## 금지 패턴
- Feature가 Feature를 참조하는 의존성 추가
- Core가 Feature를 참조하는 역방향 의존성 추가
- Factory 없이 `Project()` 직접 생성
- 정책에 없는 Build Settings 오버라이드
- `resources`가 있는데 `.staticFramework`를 사용하는 설정

## 운영 원칙
- 이 문서는 Remote 최소 문서다. 구현 세부/이력은 SSOT를 본다.
- 충돌 시 SSOT를 우선하고 이 문서를 갱신한다.
