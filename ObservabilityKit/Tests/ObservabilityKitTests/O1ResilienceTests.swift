import XCTest
@testable import ObservabilityKit

final class O1ResilienceTests: XCTestCase {

    // MARK: - O1-RS-001

    func test_O1_RS_001_concurrent100Emit_keepsSchemaAndIdentity() async throws {
        let observability = Observability()
        let context = ObservabilityContext(traceID: "trace-o1-rs-001", spanID: "span-o1-rs-001")

        let lines = try await withThrowingTaskGroup(of: String?.self, returning: [String].self) { group in
            for index in 0..<100 {
                group.addTask {
                    let event = ObservabilityEvent(
                        name: "network.request.retry",
                        subsystem: "com.platform.network",
                        category: "RetryInterceptor",
                        attributes: [
                            "retry.attempt": .number(Double(index)),
                        ]
                    )
                    return try await observability.emit(event, context: context)
                }
            }

            var captured: [String] = []
            for try await line in group {
                if let line {
                    captured.append(line)
                }
            }
            return captured
        }

        XCTAssertEqual(lines.count, 100, "[O1-RS-001] all lines must be emitted")

        for line in lines {
            let json = try decodeJSONLine(line)
            XCTAssertEqual(json["kind"] as? String, "log")
            XCTAssertEqual(json["trace_id"] as? String, "trace-o1-rs-001")
            XCTAssertEqual(json["span_id"] as? String, "span-o1-rs-001")
            XCTAssertNotNil(json["v"])
            XCTAssertNotNil(json["ts"])
            XCTAssertNotNil(json["name"])
            XCTAssertNotNil(json["subsystem"])
            XCTAssertNotNil(json["category"])
        }
    }
}
