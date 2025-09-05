# ObservabilityKit

- Problem: Cross-pipeline observability had no single schema and no regression-proof policy for identity/PII.
- Decision: O1 fixes a JSON line event contract with `trace_id`/`span_id`, naming rules, allowlist attrs, and denylist-first PII policy.
- Trade-off: Strict policy can drop or reject useful debug fields unless they are explicitly promoted to the allowlist.
- Proof: O1 contract/policy/negative/resilience tests (`O1-CT/PP/NEG/RS`) validate schema, identity, PII, and concurrency safety.

## Integration (SwiftPM)

- Product: `ObservabilityKit`
- Import: `import ObservabilityKit`

## Quick Start

```swift
import ObservabilityKit

let observability = Observability()
let context = ObservabilityContext(traceID: "trace-123", spanID: "span-abc")

try await observability.withContext(context) {
    _ = try await observability.emit(
        ObservabilityEvent(
            name: "network.request.start",
            subsystem: "com.platform.network",
            category: "LoggingInterceptor",
            attributes: [
                "http.method": .string("GET"),
                "url.host": .string("api.example.com"),
                "url.path_template": .string("/v1/me")
            ]
        )
    )
}
```

## Example JSON lines

```json
{"attrs":{"http.method":"GET","url.host":"api.example.com","url.path_template":"/v1/me"},"category":"LoggingInterceptor","kind":"log","level":"info","name":"network.request.start","span_id":"span-abc","subsystem":"com.platform.network","trace_id":"trace-123","ts":"2026-02-22T03:00:00.000Z","v":1}
{"attrs":{"cache.hit":true,"url.host":"cdn.example.com"},"category":"ImageLoader","kind":"log","level":"info","name":"image.cache.lookup","subsystem":"com.platform.image","ts":"2026-02-22T03:00:01.000Z","v":1}
{"attrs":{"result":"success"},"category":"NetworkPipeline","duration_ms":42.5,"kind":"metric","level":"info","name":"network.fetch.latency_ms","subsystem":"com.platform.network","ts":"2026-02-22T03:00:02.000Z","v":1}
{"attrs":{"span.parent_id":"span-root-001"},"category":"TracingInterceptor","duration_ms":18.2,"kind":"span","level":"info","name":"network.request","span_id":"span-child-001","subsystem":"com.platform.network","trace_id":"trace-xyz-001","ts":"2026-02-22T03:00:03.000Z","v":1}
```

## Validation

```bash
swift build
swift test
```
