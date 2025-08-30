# MODULE CLASSIFICATION

Tuist-Platform에서 모듈을 `Core / Feature / App`으로 분류할 때 사용하는 최소 기준입니다.

## 의존성 방향

```text
App     → Core ✅ | Feature ✅ | App ❌
Feature → Core ✅ | Feature ❌ | App ❌
Core    → Core ✅ | Feature ❌ | App ❌
```

## 리트머스 테스트

1. 이 모듈이 Feature를 알아야 하는가?  
YES → `App`

2. 이 모듈만 떼어 Example로 실행했을 때 사용자 기능인가?  
YES → `Feature`  
NO → `Core`

## 모호 케이스 분류

| 케이스 | 분류 | 이유 |
|---|---|---|
| Coordinator / Router | App | 여러 Feature를 조립하고 화면 전환을 담당 |
| DI Container | App | Feature 조립/주입 책임 |
| AppDelegate / SceneDelegate | App | 앱 조립 루트 |
| DesignSystem | Core | 여러 Feature가 공유하는 UI 재료 |
| CoreNetwork / CoreDomain | Core | 인프라/도메인 공유 계층 |
| FeatureHome / FeatureProfile | Feature | 독립 사용자 기능 단위 |

## 운영 규칙

- 분류가 애매하면 먼저 이 문서 기준으로 임시 판정하고, 필요 시 Decision으로 확정한다.
- Feature 구현체 간 직접 의존은 허용하지 않는다.
