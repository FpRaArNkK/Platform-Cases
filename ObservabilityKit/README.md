# ObservabilityKit

ObservabilityKit emits logs, metrics, and spans as single-line JSON envelopes.

- `emit` validates the event name, required fields, and trace/span identity before encoding.
- Attributes pass through an allowlist and denylist policy before they reach the serialized output.
- `lineHandler` receives the encoded line after validation succeeds, and `emit` also returns that same line to the caller.

The default configuration keeps a fixed schema version, uses `trace_id` and `span_id` for identity, and treats denylisted keys as PII violations by default.

## Integration (SwiftPM)

- Product: `ObservabilityKit`
- Import: `import ObservabilityKit`

## Quick Start

```swift
import ObservabilityKit

let observability = Observability { encodedLine in
    print(encodedLine)
}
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

## Behavior Notes

- Event names must use two or three lowercase dot-separated segments such as `network.request.start`.
- Span events require both context identity and `duration_ms`.
- Metric names ending in `_ms` require `duration_ms`; other metric names must not include it.
- Non-allowlisted attributes are dropped, and denylisted attributes fail fast in the default configuration.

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
