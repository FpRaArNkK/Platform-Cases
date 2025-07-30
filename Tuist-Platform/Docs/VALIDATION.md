# Tuist-Platform Validation Guide

## 목적
- 정책 위반을 로컬에서 조기에 차단한다.
- PR 전 pass/fail 기준을 동일하게 맞춘다.

## 기본 검증 명령

```bash
./scripts/validate_tuist_platform.sh
./scripts/check_cycles.sh
```

## 실행 순서
1. `./scripts/validate_tuist_platform.sh`
2. 필요 시 상세 확인으로 `./scripts/check_cycles.sh`

## pass/fail 기준

### `validate_tuist_platform.sh`
- pass: 모든 Layer가 통과하고 exit code 0
- fail: 하나라도 실패하거나 exit code가 0이 아님

### `check_cycles.sh`
- pass: 순환 의존성 없음
- fail: 순환 의존성 발견 또는 파싱 실패

## 실패 시 대응 순서
1. 로그와 exit code를 먼저 확인한다.
2. 의존성 방향, prefix, Factory 우회, resources/staticFramework 정책 위반 여부를 확인한다.
3. 임시 변경이 섞였으면 원복한 뒤 재실행한다.

## 자주 실패하는 케이스
- `Project()` 직접 사용으로 Factory 정책 우회
- Core/Feature prefix 불일치
- Feature → Feature 우회 의존성
- `resources` 설정 시 `productType: .framework` 누락

## 완료 조건
- `validate_tuist_platform.sh` pass
- 필요한 경우 `check_cycles.sh` pass
- 실패 이력 발생 시 수정/원복 후 재검증까지 완료
