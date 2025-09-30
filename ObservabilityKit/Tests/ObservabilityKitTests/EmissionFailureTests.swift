import XCTest
@testable import ObservabilityKit

final class EmissionFailureTests: XCTestCase {

    func testFailsBeforeEncodingWhenAttributeIsDenylisted() async throws {
        let observability = Observability()

        let retryLogWithPII = ObservabilityEvent(
            name: "network.request.retry",
            subsystem: "com.platform.network",
            category: "RetryInterceptor",
            attributes: [
                "authorization": .string("SESSION-ID secret"),
                "http.method": .string("GET"),
            ]
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(retryLogWithPII)) { error in
            guard case .piiViolation(let key) = error as? Observability.Failure else {
                return XCTFail("denylisted attributes should fail with piiViolation, got: \(error)")
            }
            XCTAssertEqual(key, "authorization")
        }
    }

    func testRejectsExplicitContextWhenTraceIdentityIsMissing() async throws {
        let observability = Observability()
        let contextMissingTraceID = ObservabilityContext(traceID: "", spanID: "span-missing-trace")

        let requestStartLog = ObservabilityEvent(
            name: "network.request.start",
            subsystem: "com.platform.network",
            category: "AuthTokenInterceptor"
        )

        await XCTAssertThrowsErrorAsync(
            try await observability.emit(requestStartLog, context: contextMissingTraceID)
        ) { error in
            guard case .missingIdentity = error as? Observability.Failure else {
                return XCTFail("explicit context without full identity should fail with missingIdentity, got: \(error)")
            }
        }
    }
}
