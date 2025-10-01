# NetworkPipeline

SwiftPM으로 배포하는 iOS 네트워크 코어 모듈이다.
외부 모듈은 `import Network`만으로 `TargetType`, `RequestTask`, `NetworkServiceProtocol`, `NetworkServiceFactory`를 사용한다.
내부 요청 흐름은 `build → adapt → execute → validate → decode` 순서로 고정한다.

## Boundary

- `Interceptor`/`InterceptorPipeline`은 외부로 노출하지 않는다. (`package` 유지)
- 확장이 필요하면 아래 두 경로 중 하나로만 진행한다.
  1. `NetworkServiceFactory.Configuration` 옵션 확장
  2. Network 모듈 내부 구현 추가

## Usage

### Integration

- Product: `NetworkPipeline`
- Import: `import Network`

### Quick Start

### 1. Target 정의

```swift
import Foundation
import Network

struct UserProfileTarget: TargetType {
    var baseURL: URL { URL(string: "https://api.example.com")! }
    var path: String { "/v1/me" }
    var method: HTTPMethod { .get }
    var task: RequestTask { .requestPlain }
}
```

### 2. Service 생성

```swift
import Network

let factory = NetworkServiceFactory()
let service = factory.make(
    configuration: .production(
        auth: .sessionID(tokenProvider: { /* async */ "token" }),
        retry: .enabled(maxRetryCount: 3)
    )
)
```

### 3. Request 실행

```swift
struct UserProfile: Decodable { let id: Int }
let profile = try await service.request(UserProfileTarget(), as: UserProfile.self)
```

### Configuration

### Auth 헤더 커스터마이즈

```swift
let config = NetworkServiceFactory.Configuration.production(
    auth: .header(
        field: "Authorization",
        scheme: "Bearer",
        tokenProvider: { "token" }
    )
)
```

### JSONDecoder 커스터마이즈

- 기본 정책
  - `dateDecodingStrategy = .iso8601`
  - `keyDecodingStrategy = .convertFromSnakeCase`

필요 시 `decoderFactory`로 교체한다.

```swift
let config = NetworkServiceFactory.Configuration.production(
    decoderFactory: {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .useDefaultKeys
        return decoder
    }
)
```

### Testing

외부 모듈은 `NetworkServiceProtocol`에 의존하고, 테스트에서는 해당 프로토콜을 직접 구현한 Fake로 대체한다.

## Validation

```sh
swift test --package-path NetworkPipeline
```
