import XCTest
@testable import ObservabilityKit

final class O1ContractTests: XCTestCase {

    // MARK: - O1-CT-001

    func test_O1_CT_001_envelopeV1_hasRequiredKeysAndTypes() async throws {
        let observability = Observability()
        let context = ObservabilityContext(traceID: "trace-o1-ct-001", spanID: "span-o1-ct-001")

        let event = ObservabilityEvent(
            name: "network.request.start",
            subsystem: "com.platform.network",
            category: "LoggingInterceptor",
            attributes: [
                "http.method": .string("GET"),
                "http.status_code": .number(200),
            ]
        )

        let line = try await observability.withContext(context) {
            try await observability.emit(event)
        }

        guard let line else {
            return XCTFail("[O1-CT-001] line should exist")
        }

        XCTAssertFalse(line.contains("\n"), "[O1-CT-001] JSON line must be single-line")

        let json = try decodeJSONLine(line)

        XCTAssertEqual(json["v"] as? Int, 1)
        XCTAssertNotNil(json["ts"] as? String)
        XCTAssertEqual(json["kind"] as? String, "log")
        XCTAssertEqual(json["name"] as? String, "network.request.start")
        XCTAssertEqual(json["subsystem"] as? String, "com.platform.network")
        XCTAssertEqual(json["category"] as? String, "LoggingInterceptor")
        XCTAssertEqual(json["trace_id"] as? String, "trace-o1-ct-001")
        XCTAssertEqual(json["span_id"] as? String, "span-o1-ct-001")

        if let timestamp = json["ts"] as? String {
            assertISO8601Date(timestamp)
        }

        guard let attrs = json["attrs"] as? [String: Any] else {
            return XCTFail("[O1-CT-001] attrs should exist")
        }
        XCTAssertEqual(attrs["http.method"] as? String, "GET")
        XCTAssertEqual(attrs["http.status_code"] as? Double, 200)
    }

    // MARK: - O1-CT-002

    func test_O1_CT_002_namingRule_acceptsValidAndRejectsInvalid() async throws {
        let observability = Observability()

        let validNames = [
            "network.request.start",
            "image.cache.lookup",
            "sync.flush",
        ]

        for name in validNames {
            let event = ObservabilityEvent(
                name: name,
                subsystem: "com.platform.network",
                category: "ContractTest"
            )
            _ = try await observability.emit(event)
        }

        let invalidNames = [
            "Network.request.start",
            "network",
            "network..start",
            "network.request.start.extra",
            "network.request-start",
        ]

        for name in invalidNames {
            let event = ObservabilityEvent(
                name: name,
                subsystem: "com.platform.network",
                category: "ContractTest"
            )

            await XCTAssertThrowsErrorAsync(try await observability.emit(event)) { error in
                guard case Observability.Failure.invalidEventName = error else {
                    return XCTFail("[O1-CT-002] expected invalidEventName, got: \(error)")
                }
            }
        }
    }
}
