import XCTest
@testable import ObservabilityKit

final class O3TracingTests: XCTestCase {

    // MARK: - O3-CT-001

    func test_O3_CT_001_spanEnvelope_hasRequiredKeysAndIdentity() async throws {
        let observability = Observability()
        let context = ObservabilityContext(traceID: "trace-o3-ct-001", spanID: "span-o3-ct-001")

        let event = ObservabilityEvent(
            kind: .span,
            name: "network.request",
            subsystem: "com.platform.network",
            category: "TracingInterceptor",
            durationMS: 12.5
        )

        let line = try await observability.withContext(context) {
            try await observability.emit(event)
        }

        guard let line else {
            return XCTFail("[O3-CT-001] line should exist")
        }

        let json = try decodeJSONLine(line)
        XCTAssertEqual(json["v"] as? Int, 1)
        XCTAssertEqual(json["kind"] as? String, "span")
        XCTAssertEqual(json["name"] as? String, "network.request")
        XCTAssertEqual(json["subsystem"] as? String, "com.platform.network")
        XCTAssertEqual(json["category"] as? String, "TracingInterceptor")
        XCTAssertEqual(json["trace_id"] as? String, "trace-o3-ct-001")
        XCTAssertEqual(json["span_id"] as? String, "span-o3-ct-001")
        XCTAssertEqual(json["duration_ms"] as? Double, 12.5)
        XCTAssertNotNil(json["ts"] as? String)
    }

    // MARK: - O3-CT-002

    func test_O3_CT_002_spanRequiresDurationMS() async throws {
        let observability = Observability()
        let context = ObservabilityContext(traceID: "trace-o3-ct-002", spanID: "span-o3-ct-002")

        let event = ObservabilityEvent(
            kind: .span,
            name: "image.decode",
            subsystem: "com.platform.image",
            category: "ImageDecoder",
            durationMS: 4
        )

        let line = try await observability.emit(event, context: context)
        guard let line else {
            return XCTFail("[O3-CT-002] line should exist")
        }

        let json = try decodeJSONLine(line)
        XCTAssertEqual(json["kind"] as? String, "span")
        XCTAssertEqual(json["duration_ms"] as? Double, 4)
    }

    // MARK: - O3-CT-003

    func test_O3_CT_003_childSpan_linksParentBySpanParentID() async throws {
        let observability = Observability()
        let context = ObservabilityContext(traceID: "trace-o3-ct-003", spanID: "child-o3-ct-003")

        let event = ObservabilityEvent(
            kind: .span,
            name: "network.retry",
            subsystem: "com.platform.network",
            category: "RetryInterceptor",
            attributes: [
                "span.parent_id": .string("parent-o3-ct-003"),
                "result": .string("success"),
            ],
            durationMS: 2.5
        )

        let line = try await observability.emit(event, context: context)
        guard let line else {
            return XCTFail("[O3-CT-003] line should exist")
        }

        let json = try decodeJSONLine(line)
        guard let attrs = json["attrs"] as? [String: Any] else {
            return XCTFail("[O3-CT-003] attrs should exist")
        }
        XCTAssertEqual(attrs["span.parent_id"] as? String, "parent-o3-ct-003")
    }

    // MARK: - O3-PP-001

    func test_O3_PP_001_detachedTask_requiresExplicitContextForSpan() async throws {
        let observability = Observability()
        let context = ObservabilityContext(traceID: "trace-o3-pp-001", spanID: "span-o3-pp-001")

        let event = ObservabilityEvent(
            kind: .span,
            name: "network.request",
            subsystem: "com.platform.network",
            category: "TracingInterceptor",
            durationMS: 5
        )

        await XCTAssertThrowsErrorAsync(
            try await observability.withContext(context) {
                try await Task.detached {
                    try await observability.emit(event)
                }.value
            }
        ) { error in
            guard case .missingIdentity = error as? Observability.Failure else {
                return XCTFail("[O3-PP-001] expected missingIdentity without explicit context, got: \(error)")
            }
        }

        let line = try await Task.detached {
            try await observability.emit(event, context: context)
        }.value

        XCTAssertNotNil(line, "[O3-PP-001] explicit context in detached task should succeed")
    }

    // MARK: - O3-NEG-001

    func test_O3_NEG_001_spanMissingDuration_throwsFailure() async throws {
        let observability = Observability()
        let context = ObservabilityContext(traceID: "trace-o3-neg-001", spanID: "span-o3-neg-001")

        let event = ObservabilityEvent(
            kind: .span,
            name: "network.request",
            subsystem: "com.platform.network",
            category: "TracingInterceptor"
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(event, context: context)) { error in
            guard case .invalidField(let field) = error as? Observability.Failure else {
                return XCTFail("[O3-NEG-001] expected invalidField, got: \(error)")
            }
            XCTAssertEqual(field, "durationMS.required")
        }
    }

    // MARK: - O3-NEG-002

    func test_O3_NEG_002_spanWithoutContext_throwsFailure() async throws {
        let observability = Observability()

        let event = ObservabilityEvent(
            kind: .span,
            name: "network.request",
            subsystem: "com.platform.network",
            category: "TracingInterceptor",
            durationMS: 3
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(event)) { error in
            guard case .missingIdentity = error as? Observability.Failure else {
                return XCTFail("[O3-NEG-002] expected missingIdentity, got: \(error)")
            }
        }
    }

    // MARK: - O3-NEG-003

    func test_O3_NEG_003_invalidSpanParentID_throwsFailure() async throws {
        let observability = Observability()
        let context = ObservabilityContext(traceID: "trace-o3-neg-003", spanID: "span-o3-neg-003")

        let emptyParent = ObservabilityEvent(
            kind: .span,
            name: "network.retry",
            subsystem: "com.platform.network",
            category: "RetryInterceptor",
            attributes: [
                "span.parent_id": .string(""),
            ],
            durationMS: 2
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(emptyParent, context: context)) { error in
            guard case .invalidField(let field) = error as? Observability.Failure else {
                return XCTFail("[O3-NEG-003] expected invalidField(empty), got: \(error)")
            }
            XCTAssertEqual(field, "span.parent_id.empty")
        }

        let selfReference = ObservabilityEvent(
            kind: .span,
            name: "network.retry",
            subsystem: "com.platform.network",
            category: "RetryInterceptor",
            attributes: [
                "span.parent_id": .string("span-o3-neg-003"),
            ],
            durationMS: 2
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(selfReference, context: context)) { error in
            guard case .invalidField(let field) = error as? Observability.Failure else {
                return XCTFail("[O3-NEG-003] expected invalidField(self), got: \(error)")
            }
            XCTAssertEqual(field, "span.parent_id.self")
        }
    }
}
