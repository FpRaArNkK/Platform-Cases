import XCTest
@testable import ObservabilityKit

final class SpanEventTests: XCTestCase {

    func testBuildsEnvelopeWhenSpanEmissionIsValid() async throws {
        let observability = Observability()
        let context = ObservabilityContext(
            traceID: "trace-span-envelope",
            spanID: "span-span-envelope"
        )

        let requestSpan = ObservabilityEvent(
            kind: .span,
            name: "network.request",
            subsystem: "com.platform.network",
            category: "TracingInterceptor",
            durationMS: 12.5
        )

        let emittedLine = try await observability.withContext(context) {
            try await observability.emit(requestSpan)
        }

        guard let emittedLine else {
            return XCTFail("span emission should produce a serialized line")
        }

        let envelope = try decodeEnvelopeLine(emittedLine)
        XCTAssertEqual(envelope["v"] as? Int, 1)
        XCTAssertEqual(envelope["kind"] as? String, "span")
        XCTAssertEqual(envelope["name"] as? String, "network.request")
        XCTAssertEqual(envelope["subsystem"] as? String, "com.platform.network")
        XCTAssertEqual(envelope["category"] as? String, "TracingInterceptor")
        XCTAssertEqual(envelope["trace_id"] as? String, "trace-span-envelope")
        XCTAssertEqual(envelope["span_id"] as? String, "span-span-envelope")
        XCTAssertEqual(envelope["duration_ms"] as? Double, 12.5)
        XCTAssertNotNil(envelope["ts"] as? String)
    }

    func testEncodesDurationWhenSpanEmissionIsValid() async throws {
        let observability = Observability()
        let context = ObservabilityContext(
            traceID: "trace-span-duration",
            spanID: "span-span-duration"
        )

        let decodeSpan = ObservabilityEvent(
            kind: .span,
            name: "image.decode",
            subsystem: "com.platform.image",
            category: "ImageDecoder",
            durationMS: 4
        )

        let emittedLine = try await observability.emit(decodeSpan, context: context)
        guard let emittedLine else {
            return XCTFail("span emission should produce a serialized line")
        }

        let envelope = try decodeEnvelopeLine(emittedLine)
        XCTAssertEqual(envelope["kind"] as? String, "span")
        XCTAssertEqual(envelope["duration_ms"] as? Double, 4)
    }

    func testKeepsParentSpanReferenceWhenEncodingChildSpan() async throws {
        let observability = Observability()
        let context = ObservabilityContext(
            traceID: "trace-child-span",
            spanID: "span-child-retry"
        )

        let retrySpan = ObservabilityEvent(
            kind: .span,
            name: "network.retry",
            subsystem: "com.platform.network",
            category: "RetryInterceptor",
            attributes: [
                "span.parent_id": .string("span-parent-request"),
                "result": .string("success"),
            ],
            durationMS: 2.5
        )

        let emittedLine = try await observability.emit(retrySpan, context: context)
        guard let emittedLine else {
            return XCTFail("child span should produce a serialized line")
        }

        let envelope = try decodeEnvelopeLine(emittedLine)
        guard let serializedAttributes = envelope["attrs"] as? [String: Any] else {
            return XCTFail("child span should retain allowlisted parent attributes")
        }
        XCTAssertEqual(serializedAttributes["span.parent_id"] as? String, "span-parent-request")
    }

    func testRequiresExplicitContextWhenEmittingSpanFromDetachedTask() async throws {
        let observability = Observability()
        let context = ObservabilityContext(
            traceID: "trace-detached-span",
            spanID: "span-detached-span"
        )

        let requestSpan = ObservabilityEvent(
            kind: .span,
            name: "network.request",
            subsystem: "com.platform.network",
            category: "TracingInterceptor",
            durationMS: 5
        )

        await XCTAssertThrowsErrorAsync(
            try await observability.withContext(context) {
                try await Task.detached {
                    try await observability.emit(requestSpan)
                }.value
            }
        ) { error in
            guard case .missingIdentity = error as? Observability.Failure else {
                return XCTFail("detached span without explicit context should fail with missingIdentity, got: \(error)")
            }
        }

        let emittedLine = try await Task.detached {
            try await observability.emit(requestSpan, context: context)
        }.value

        XCTAssertNotNil(emittedLine, "explicit context should restore span emission inside detached tasks")
    }

    func testRejectsSpanWhenDurationIsMissing() async throws {
        let observability = Observability()
        let context = ObservabilityContext(
            traceID: "trace-span-missing-duration",
            spanID: "span-span-missing-duration"
        )

        let spanMissingDuration = ObservabilityEvent(
            kind: .span,
            name: "network.request",
            subsystem: "com.platform.network",
            category: "TracingInterceptor"
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(spanMissingDuration, context: context)) { error in
            guard case .invalidField(let field) = error as? Observability.Failure else {
                return XCTFail("span without duration should fail with invalidField, got: \(error)")
            }
            XCTAssertEqual(field, "durationMS.required")
        }
    }

    func testRejectsSpanWhenContextIsMissing() async throws {
        let observability = Observability()

        let requestSpan = ObservabilityEvent(
            kind: .span,
            name: "network.request",
            subsystem: "com.platform.network",
            category: "TracingInterceptor",
            durationMS: 3
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(requestSpan)) { error in
            guard case .missingIdentity = error as? Observability.Failure else {
                return XCTFail("span without context should fail with missingIdentity, got: \(error)")
            }
        }
    }

    func testRejectsSpanParentIDWhenItIsEmptyOrSelfReferential() async throws {
        let observability = Observability()
        let context = ObservabilityContext(
            traceID: "trace-invalid-parent-span",
            spanID: "span-current-request"
        )

        let spanWithEmptyParent = ObservabilityEvent(
            kind: .span,
            name: "network.retry",
            subsystem: "com.platform.network",
            category: "RetryInterceptor",
            attributes: [
                "span.parent_id": .string(""),
            ],
            durationMS: 2
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(spanWithEmptyParent, context: context)) { error in
            guard case .invalidField(let field) = error as? Observability.Failure else {
                return XCTFail("empty parent span identifier should fail with invalidField, got: \(error)")
            }
            XCTAssertEqual(field, "span.parent_id.empty")
        }

        let spanReferencingItself = ObservabilityEvent(
            kind: .span,
            name: "network.retry",
            subsystem: "com.platform.network",
            category: "RetryInterceptor",
            attributes: [
                "span.parent_id": .string("span-current-request"),
            ],
            durationMS: 2
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(spanReferencingItself, context: context)) { error in
            guard case .invalidField(let field) = error as? Observability.Failure else {
                return XCTFail("self-referencing parent span identifier should fail with invalidField, got: \(error)")
            }
            XCTAssertEqual(field, "span.parent_id.self")
        }
    }
}
