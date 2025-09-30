import Foundation
import XCTest
@testable import ObservabilityKit

func decodeEnvelopeLine(_ serializedLine: String) throws -> [String: Any] {
    let encodedData = Data(serializedLine.utf8)
    let rawPayload = try JSONSerialization.jsonObject(with: encodedData)
    guard let envelope = rawPayload as? [String: Any] else {
        throw NSError(domain: "ObservabilityKitTests", code: 1)
    }
    return envelope
}

func assertFractionalSecondTimestamp(
    _ value: String,
    file: StaticString = #filePath,
    line: UInt = #line
) {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    XCTAssertNotNil(formatter.date(from: value), file: file, line: line)
}

func XCTAssertThrowsErrorAsync<T>(
    _ expression: @autoclosure () async throws -> T,
    file: StaticString = #filePath,
    line: UInt = #line,
    _ errorHandler: ((Error) -> Void)? = nil
) async {
    do {
        _ = try await expression()
        XCTFail("Expected expression to throw", file: file, line: line)
    } catch {
        errorHandler?(error)
    }
}
