import XCTest
@testable import ObservabilityKit

final class EventEnvelopeValidationTests: XCTestCase {

    func testBuildsEnvelopeWhenLogEmissionIsValid() async throws {
        let observability = Observability()
        let context = ObservabilityContext(
            traceID: "trace-contract-log-envelope",
            spanID: "span-contract-log-envelope"
        )

        let requestStartLog = ObservabilityEvent(
            name: "network.request.start",
            subsystem: "com.platform.network",
            category: "LoggingInterceptor",
            attributes: [
                "http.method": .string("GET"),
                "http.status_code": .number(200),
            ]
        )

        let emittedLine = try await observability.withContext(context) {
            try await observability.emit(requestStartLog)
        }

        guard let emittedLine else {
            return XCTFail("log emission should produce a serialized line")
        }

        XCTAssertFalse(emittedLine.contains("\n"), "serialized envelope must stay on one line")

        let envelope = try decodeEnvelopeLine(emittedLine)

        XCTAssertEqual(envelope["v"] as? Int, 1)
        XCTAssertNotNil(envelope["ts"] as? String)
        XCTAssertEqual(envelope["kind"] as? String, "log")
        XCTAssertEqual(envelope["name"] as? String, "network.request.start")
        XCTAssertEqual(envelope["subsystem"] as? String, "com.platform.network")
        XCTAssertEqual(envelope["category"] as? String, "LoggingInterceptor")
        XCTAssertEqual(envelope["trace_id"] as? String, "trace-contract-log-envelope")
        XCTAssertEqual(envelope["span_id"] as? String, "span-contract-log-envelope")

        if let timestamp = envelope["ts"] as? String {
            assertFractionalSecondTimestamp(timestamp)
        }

        guard let serializedAttributes = envelope["attrs"] as? [String: Any] else {
            return XCTFail("allowlisted attributes should be encoded into the envelope")
        }
        XCTAssertEqual(serializedAttributes["http.method"] as? String, "GET")
        XCTAssertEqual(serializedAttributes["http.status_code"] as? Double, 200)
    }

    func testValidatesEventNameWhenSegmentShapeChanges() async throws {
        let observability = Observability()

        let acceptedNames = [
            "network.request.start",
            "image.cache.lookup",
            "sync.flush",
        ]

        for acceptedName in acceptedNames {
            let candidateEvent = ObservabilityEvent(
                name: acceptedName,
                subsystem: "com.platform.network",
                category: "EventNameValidator"
            )
            _ = try await observability.emit(candidateEvent)
        }

        let rejectedNames = [
            "Network.request.start",
            "network",
            "network..start",
            "network.request.start.extra",
            "network.request-start",
        ]

        for rejectedName in rejectedNames {
            let candidateEvent = ObservabilityEvent(
                name: rejectedName,
                subsystem: "com.platform.network",
                category: "EventNameValidator"
            )

            await XCTAssertThrowsErrorAsync(try await observability.emit(candidateEvent)) { error in
                guard case Observability.Failure.invalidEventName = error else {
                    return XCTFail("invalid event names should fail with invalidEventName, got: \(error)")
                }
            }
        }
    }
}
