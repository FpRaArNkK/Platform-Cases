import XCTest
@testable import ObservabilityKit

final class MetricEventTests: XCTestCase {

    func testBuildsEnvelopeWhenMetricEmissionIsValid() async throws {
        let observability = Observability()
        let context = ObservabilityContext(
            traceID: "trace-metric-envelope",
            spanID: "span-metric-envelope"
        )

        let cacheHitMetric = ObservabilityEvent(
            kind: .metric,
            name: "image.cache.hit",
            subsystem: "com.platform.image",
            category: "ImagePipeline",
            attributes: [
                "result": .string("success"),
            ]
        )

        let emittedLine = try await observability.withContext(context) {
            try await observability.emit(cacheHitMetric)
        }

        guard let emittedLine else {
            return XCTFail("metric emission should produce a serialized line")
        }

        let envelope = try decodeEnvelopeLine(emittedLine)
        XCTAssertEqual(envelope["v"] as? Int, 1)
        XCTAssertEqual(envelope["kind"] as? String, "metric")
        XCTAssertEqual(envelope["name"] as? String, "image.cache.hit")
        XCTAssertEqual(envelope["subsystem"] as? String, "com.platform.image")
        XCTAssertEqual(envelope["category"] as? String, "ImagePipeline")
        XCTAssertEqual(envelope["trace_id"] as? String, "trace-metric-envelope")
        XCTAssertEqual(envelope["span_id"] as? String, "span-metric-envelope")
        XCTAssertNotNil(envelope["ts"] as? String)
    }

    func testEncodesDurationWhenMetricUsesMillisecondsSuffix() async throws {
        let observability = Observability()

        let latencyMetric = ObservabilityEvent(
            kind: .metric,
            name: "network.fetch.latency_ms",
            subsystem: "com.platform.network",
            category: "NetworkPipeline",
            durationMS: 42.5
        )

        let emittedLine = try await observability.emit(latencyMetric)
        guard let emittedLine else {
            return XCTFail("duration metric should produce a serialized line")
        }

        let envelope = try decodeEnvelopeLine(emittedLine)
        XCTAssertEqual(envelope["kind"] as? String, "metric")
        XCTAssertEqual(envelope["name"] as? String, "network.fetch.latency_ms")
        XCTAssertEqual(envelope["duration_ms"] as? Double, 42.5)
    }

    func testValidatesDurationWhenMetricUsesMillisecondsSuffix() async throws {
        let observability = Observability()

        let zeroDurationMetric = ObservabilityEvent(
            kind: .metric,
            name: "image.decode.time_ms",
            subsystem: "com.platform.image",
            category: "ImageDecoder",
            durationMS: 0
        )

        let emittedLine = try await observability.emit(zeroDurationMetric)
        guard let emittedLine else {
            return XCTFail("zero-duration metric should still be emitted")
        }

        let envelope = try decodeEnvelopeLine(emittedLine)
        XCTAssertEqual(envelope["duration_ms"] as? Double, 0)

        let negativeDurationMetric = ObservabilityEvent(
            kind: .metric,
            name: "image.decode.time_ms",
            subsystem: "com.platform.image",
            category: "ImageDecoder",
            durationMS: -1
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(negativeDurationMetric)) { error in
            guard case .invalidField(let field) = error as? Observability.Failure else {
                return XCTFail("negative duration should fail with invalidField, got: \(error)")
            }
            XCTAssertEqual(field, "durationMS.negative")
        }
    }

    func testRejectsMetricWhenDurationIsMissing() async throws {
        let observability = Observability()

        let missingDurationMetric = ObservabilityEvent(
            kind: .metric,
            name: "network.fetch.latency_ms",
            subsystem: "com.platform.network",
            category: "NetworkPipeline"
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(missingDurationMetric)) { error in
            guard case .invalidField(let field) = error as? Observability.Failure else {
                return XCTFail("missing duration should fail with invalidField, got: \(error)")
            }
            XCTAssertEqual(field, "durationMS.required")
        }
    }

    func testRejectsDenylistedAttributesWhenMetricEmissionRunsInStrictMode() async throws {
        let observability = Observability()

        let metricWithPII = ObservabilityEvent(
            kind: .metric,
            name: "image.cache.miss",
            subsystem: "com.platform.image",
            category: "ImagePipeline",
            attributes: [
                "authorization": .string("secret-token"),
                "result": .string("failure"),
            ]
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(metricWithPII)) { error in
            guard case .piiViolation(let key) = error as? Observability.Failure else {
                return XCTFail("denylisted metric attributes should fail with piiViolation, got: \(error)")
            }
            XCTAssertEqual(key, "authorization")
        }
    }
}
