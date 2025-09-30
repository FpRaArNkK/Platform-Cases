import XCTest
@testable import ObservabilityKit

final class ConcurrentEmissionResilienceTests: XCTestCase {

    func testPreservesSchemaAndIdentityWhenEmittingConcurrently() async throws {
        let observability = Observability()
        let context = ObservabilityContext(
            traceID: "trace-concurrent-emission",
            spanID: "span-concurrent-emission"
        )

        let emittedLines = try await withThrowingTaskGroup(of: String?.self, returning: [String].self) { group in
            for attemptIndex in 0..<100 {
                group.addTask {
                    let retryLog = ObservabilityEvent(
                        name: "network.request.retry",
                        subsystem: "com.platform.network",
                        category: "RetryInterceptor",
                        attributes: [
                            "retry.attempt": .number(Double(attemptIndex)),
                        ]
                    )
                    return try await observability.emit(retryLog, context: context)
                }
            }

            var capturedLines: [String] = []
            for try await emittedLine in group {
                if let emittedLine {
                    capturedLines.append(emittedLine)
                }
            }
            return capturedLines
        }

        XCTAssertEqual(emittedLines.count, 100, "all concurrent emissions should produce a line")

        for emittedLine in emittedLines {
            let envelope = try decodeEnvelopeLine(emittedLine)
            XCTAssertEqual(envelope["kind"] as? String, "log")
            XCTAssertEqual(envelope["trace_id"] as? String, "trace-concurrent-emission")
            XCTAssertEqual(envelope["span_id"] as? String, "span-concurrent-emission")
            XCTAssertNotNil(envelope["v"])
            XCTAssertNotNil(envelope["ts"])
            XCTAssertNotNil(envelope["name"])
            XCTAssertNotNil(envelope["subsystem"])
            XCTAssertNotNil(envelope["category"])
        }
    }
}
