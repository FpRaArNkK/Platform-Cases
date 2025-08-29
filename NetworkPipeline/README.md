# NetworkPipeline

SwiftPM 기반 iOS 네트워크 코어 모듈이다.

- 5-step flow: build → adapt → execute → validate → decode
- Interceptor/Pipeline은 `package` 경계로 숨기고, 외부에는 최소 Public API만 노출한다.

## Integration (SwiftPM)

- Product: `NetworkPipeline`
- Import: `import Network`

## Quick Start

### 1) TargetType 구현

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

### 2) Service 생성 (Factory + Config)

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

### 3) Request 실행

```swift
struct UserProfile: Decodable { let id: Int }
let profile = try await service.request(UserProfileTarget(), as: UserProfile.self)
```

## Configuration Notes

### Auth scheme / header field 커스터마이즈

```swift
let config = NetworkServiceFactory.Configuration.production(
    auth: .header(
        field: "Authorization",
        scheme: "Bearer",
        tokenProvider: { "token" }
    )
)
```

### JSONDecoder 기본값과 커스터마이즈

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

## Boundary Policy (중요)

- `Interceptor`/`InterceptorPipeline`은 외부로 노출하지 않는다. (`package` 유지)
- 확장 요구는 아래 2가지 경로만 허용한다.
  1) `NetworkServiceFactory.Configuration` 옵션 확장(정책 표준화)  
  2) Network 모듈 PR로 구현체 추가(내부 구현으로 흡수)

## Testing

외부 모듈은 `NetworkServiceProtocol`에 의존하고, 테스트에서는 해당 프로토콜을 직접 구현한 Fake로 대체한다.

## Validation

```sh
swift test
```
