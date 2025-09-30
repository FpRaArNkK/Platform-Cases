import XCTest
@testable import ObservabilityKit

final class AttributeFilteringPolicyTests: XCTestCase {

    func testDropsNonAllowlistedAttributesWhenEncodingEnvelope() async throws {
        let observability = Observability()

        let responseFinishLog = ObservabilityEvent(
            name: "network.request.finish",
            subsystem: "com.platform.network",
            category: "ResponseValidatorInterceptor",
            attributes: [
                "http.status_code": .number(200),
                "debug.message": .string("must-be-dropped"),
            ]
        )

        let emittedLine = try await observability.emit(responseFinishLog)
        guard let emittedLine else {
            return XCTFail("policy-compliant log should still be emitted")
        }

        let envelope = try decodeEnvelopeLine(emittedLine)
        let serializedAttributes = envelope["attrs"] as? [String: Any]

        XCTAssertNotNil(serializedAttributes?["http.status_code"], "allowlisted key must remain")
        XCTAssertNil(serializedAttributes?["debug.message"], "non-allowlisted key must be dropped")
    }
}
