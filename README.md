# Platform-Cases

iOS 플랫폼 개발을 위한 재사용 가능한 모듈 및 도구 모음.

## Modules

| Module | Description | Status |
|--------|-------------|--------|
| Tuist-Platform | Tuist ProjectDescriptionHelpers 래퍼 시스템 | 진행중 |

## Requirements

- Xcode 15.0+
- iOS 16.0+
- Tuist 4.52.2 (Tuist-Platform)

## Tuist version pinning (mise)

This repo pins Tuist via `Platform-Cases/.mise.toml`.

```sh
cd Platform-Cases
mise trust
mise install
mise x tuist -- version
```
