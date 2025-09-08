# SampleApp

real SampleApp 제품형 통합 구현 표면이다.

## 역할

- `Tuist-Platform`이 제공하는 작성 플랫폼과 예시 fixture를 소비한다.
- `NetworkPipeline`, `ObservabilityKit`을 제품 경로에서 통합 검증한다.
- 앱 구현 중 드러난 generic feedback만 소유 Track으로 역반영한다.

## 경계

- real SampleApp 코드 위치: `Platform-Cases/SampleApp/*`
- `Platform-Cases/Tuist-Platform/Modules/*`의 동명 모듈은 validation fixture/reference skeleton으로 취급한다.
- 제품 편의 코드를 곧바로 Tuist/Network 정책으로 승격하지 않는다.

## 현재 상태

- `G1 Shell Ready` 구현 전 reserved surface
- 초기 구현은 `Modules/AppMain`, `Modules/FeatureHome`, `Modules/CoreDomain` 기준으로 시작한다.
