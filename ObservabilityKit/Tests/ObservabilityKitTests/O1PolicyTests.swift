import XCTest
@testable import ObservabilityKit

final class O1PolicyTests: XCTestCase {

    // MARK: - O1-PP-001

    func test_O1_PP_001_nonAllowlistedAttributes_areDropped() async throws {
        let observability = Observability()

        let event = ObservabilityEvent(
            name: "network.request.finish",
            subsystem: "com.platform.network",
            category: "ResponseValidatorInterceptor",
            attributes: [
                "http.status_code": .number(200),
                "debug.message": .string("must-be-dropped"),
            ]
        )

        let line = try await observability.emit(event)
        guard let line else {
            return XCTFail("[O1-PP-001] line should exist")
        }

        let json = try decodeJSONLine(line)
        let attrs = json["attrs"] as? [String: Any]

        XCTAssertNotNil(attrs?["http.status_code"], "[O1-PP-001] allowlisted key must remain")
        XCTAssertNil(attrs?["debug.message"], "[O1-PP-001] non-allowlisted key must be dropped")
    }
}
