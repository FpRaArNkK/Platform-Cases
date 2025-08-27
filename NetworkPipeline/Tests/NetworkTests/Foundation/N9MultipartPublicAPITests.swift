import Foundation
import XCTest
import Network

final class N9MultipartPublicAPITests: XCTestCase {

    // MARK: - N9-MP-001

    func test_N9_MP_001_multipartTypes_areConstructibleFromPublicAPI() {
        let file = MultipartFile(
            fieldName: "file",
            fileName: "sample.txt",
            mimeType: "text/plain",
            data: Data("hello".utf8)
        )
        let json = MultipartJSON(
            jsonName: "payload",
            data: Data("{\"key\":\"value\"}".utf8)
        )

        XCTAssertEqual(file.fieldName, "file")
        XCTAssertEqual(file.fileName, "sample.txt")
        XCTAssertEqual(file.mimeType, "text/plain")
        XCTAssertEqual(file.data, Data("hello".utf8))

        XCTAssertEqual(json.jsonName, "payload")
        XCTAssertEqual(json.data, Data("{\"key\":\"value\"}".utf8))
    }
}
