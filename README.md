# Platform-Cases

iOS 플랫폼 개발을 위한 재사용 가능한 모듈 및 도구 모음.

## Modules

| Module | Description | Status |
|--------|-------------|--------|
| Tuist-Platform | Tuist ProjectDescriptionHelpers 래퍼 시스템 | 진행중 |
| NetworkPipeline | 네트워크 코어 모듈(SPM) — Foundation/Interceptor/Service | Cycle 2 완료 + Cycle 3(N11) 진행 |

## Requirements

- Xcode 15.0+
- iOS 16.0+
- Tuist 4.52.2 (Tuist-Platform)

## Quick Validation

```sh
# NetworkPipeline
cd NetworkPipeline
swift test
```

## Tuist version pinning (mise)

This repo pins Tuist via `Platform-Cases/.mise.toml`.

```sh
cd Platform-Cases
mise trust
mise install
mise x tuist -- version
```

## Network Integration (SPM)

- SwiftPM product: `NetworkPipeline`
- Import module: `Network`
- Service 생성은 `NetworkServiceFactory`를 사용한다. (Interceptor/Pipeline은 package 경계로 숨김)
