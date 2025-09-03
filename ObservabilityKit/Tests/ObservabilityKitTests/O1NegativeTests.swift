import XCTest
@testable import ObservabilityKit

final class O1NegativeTests: XCTestCase {

    // MARK: - O1-NEG-001

    func test_O1_NEG_001_denylistedAttribute_throwsFailure() async throws {
        let observability = Observability()

        let event = ObservabilityEvent(
            name: "network.request.retry",
            subsystem: "com.platform.network",
            category: "RetryInterceptor",
            attributes: [
                "authorization": .string("SESSION-ID secret"),
                "http.method": .string("GET"),
            ]
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(event)) { error in
            guard case .piiViolation(let key) = error as? Observability.Failure else {
                return XCTFail("[O1-NEG-001] expected piiViolation, got: \(error)")
            }
            XCTAssertEqual(key, "authorization")
        }
    }

    // MARK: - O1-NEG-002

    func test_O1_NEG_002_contextWithMissingIdentity_throwsFailure() async throws {
        let observability = Observability()
        let invalidContext = ObservabilityContext(traceID: "", spanID: "span-o1-neg-002")

        let event = ObservabilityEvent(
            name: "network.request.start",
            subsystem: "com.platform.network",
            category: "AuthTokenInterceptor"
        )

        await XCTAssertThrowsErrorAsync(try await observability.emit(event, context: invalidContext)) { error in
            guard case .missingIdentity = error as? Observability.Failure else {
                return XCTFail("[O1-NEG-002] expected missingIdentity, got: \(error)")
            }
        }
    }
}
