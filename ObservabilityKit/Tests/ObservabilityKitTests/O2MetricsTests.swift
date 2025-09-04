import XCTest
@testable import ObservabilityKit

final class O2MetricsTests: XCTestCase {

    // MARK: - O2-CT-001

    func test_O2_CT_001_metricEnvelope_hasRequiredKeysAndTypes() async throws {
        let observability = Observability()
        let context = ObservabilityContext(traceID: "trace-o2-ct-001", spanID: "span-o2-ct-001")

        let event = ObservabilityEvent(
            kind: .metric,
            name: "image.cache.hit",
            subsystem: "com.platform.image",
            category: "ImagePipeline",
            attributes: [
                "result": .string("success"),
            ]
        )

        let line = try await observability.withContext(context) {
            try await observability.emit(event)
        }

        guard let line else {
            return XCTFail("[O2-CT-001] line should exist")
        }

        let json = try decodeJSONLine(line)
        XCTAssertEqual(json["v"] as? Int, 1)
        XCTAssertEqual(json["kind"] as? String, "metric")
        XCTAssertEqual(json["name"] as? String, "image.cache.hit")
        XCTAssertEqual(json["subsystem"] as? String, "com.platform.image")
        XCTAssertEqual(json["category"] as? String, "ImagePipeline")
        XCTAssertEqual(json["trace_id"] as? String, "trace-o2-ct-001")
        XCTAssertEqual(json["span_id"] as? String, "span-o2-ct-001")
        XCTAssertNotNil(json["ts"] as? String)
    }

    // MARK: - O2-CT-002

    func test_O2_CT_002_durationMetric_requiresDurationMSAsNumber() async throws {
        let observability = Observability()

        let event = ObservabilityEvent(
            kind: .metric,
            name: "network.fetch.latency_ms",
            subsystem: "com.platform.network",
            category: "NetworkPipeline",
            durationMS: 42.5
        )

        let line = try await observability.emit(event)
        guard let line else {
            return XCTFail("[O2-CT-002] line should exist")
        }

        let json = try decodeJSONLine(line)
        XCTAssertEqual(json["kind"] as? String, "metric")
        XCTAssertEqual(json["name"] as? String, "network.fetch.latency_ms")
        XCTAssertEqual(json["duration_ms"] as? Double, 42.5)
    }

    // MARK: - O2-PP-001

    func test_O2_PP_001_durationMS_mustBeNonNegative() async throws {
        let observability = Observability()

        let validEvent = ObservabilityEvent(
            kind: .metric,
            name: "image.decode.time_ms",
            subsystem: "com.platform.image",
            category: "ImageDecoder",
            durationMS: 0
        )

        let line = try await observability.emit(validEvent)
        guard let line else {
            return XCTFail("[O2-PP-001] line should exist")
        }

        let json = try decodeJSONLine(line)
        XCTAssertEqual(json["duration_ms"] as? Double, 0)

        let invalidEvent = ObservabilityEvent(
            kind: .metric,
            name: "image.decode.time_ms",
            subsystem: "com.platform.image",
            category: "ImageDecoder",
            durationMS: -1
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(invalidEvent)) { error in
            guard case .invalidField(let field) = error as? Observability.Failure else {
                return XCTFail("[O2-PP-001] expected invalidField, got: \(error)")
            }
            XCTAssertEqual(field, "durationMS.negative")
        }
    }

    // MARK: - O2-NEG-001

    func test_O2_NEG_001_durationMetric_missingDurationMS_throwsFailure() async throws {
        let observability = Observability()

        let event = ObservabilityEvent(
            kind: .metric,
            name: "network.fetch.latency_ms",
            subsystem: "com.platform.network",
            category: "NetworkPipeline"
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(event)) { error in
            guard case .invalidField(let field) = error as? Observability.Failure else {
                return XCTFail("[O2-NEG-001] expected invalidField, got: \(error)")
            }
            XCTAssertEqual(field, "durationMS.required")
        }
    }

    // MARK: - O2-NEG-002

    func test_O2_NEG_002_metricWithDenylistedAttribute_throwsFailure() async throws {
        let observability = Observability()

        let event = ObservabilityEvent(
            kind: .metric,
            name: "image.cache.miss",
            subsystem: "com.platform.image",
            category: "ImagePipeline",
            attributes: [
                "authorization": .string("secret-token"),
                "result": .string("failure"),
            ]
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(event)) { error in
            guard case .piiViolation(let key) = error as? Observability.Failure else {
                return XCTFail("[O2-NEG-002] expected piiViolation, got: \(error)")
            }
            XCTAssertEqual(key, "authorization")
        }
    }
}
