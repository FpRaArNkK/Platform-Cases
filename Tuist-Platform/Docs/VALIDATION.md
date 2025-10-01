# Tuist-Platform Validation Guide

## 목적
- 로컬에서 정책 위반을 먼저 걸러낸다.
- PR 전 pass/fail 기준을 같은 순서로 맞춘다.

## 기본 검증 명령

```bash
mise exec -- tuist generate --path Modules/AppMain
./scripts/validate_tuist_platform.sh
./scripts/check_cycles.sh
```

## 실행 순서
1. `mise exec -- tuist generate --path Modules/AppMain`
2. `./scripts/validate_tuist_platform.sh`
3. 필요 시 `./scripts/check_cycles.sh`

## pass/fail 기준

### `mise exec -- tuist generate --path Modules/AppMain`
- pass: `AppMain` workspace/project 생성 성공
- fail: local package, helper 설정, dependency 선언 문제로 generate 실패

### `validate_tuist_platform.sh`
- pass: 모든 Layer가 통과하고 exit code 0
- fail: 하나라도 실패하거나 exit code가 0이 아님

### `check_cycles.sh`
- pass: 순환 의존성 없음
- fail: 순환 의존성 발견 또는 파싱 실패

## 실패 시 대응 순서
1. 로그와 exit code를 먼저 확인한다.
2. generate 단계가 실패했으면 local package 상태와 dependency 선언부터 확인한다.
3. 의존성 방향, prefix, Factory 우회, resources/staticFramework 정책 위반 여부를 확인한다.
4. 임시 변경이 섞였으면 원복한 뒤 재실행한다.

## 자주 실패하는 케이스
- `Project()` 직접 사용으로 Factory 정책 우회
- Core/Feature prefix 불일치
- Feature → Feature 우회 의존성
- `resources` 설정 시 `productType: .framework` 누락

## 완료 조건
- `mise exec -- tuist generate --path Modules/AppMain` pass
- `validate_tuist_platform.sh` pass
- 필요한 경우 `check_cycles.sh` pass
- 실패 이력 발생 시 수정/원복 후 재검증까지 완료
