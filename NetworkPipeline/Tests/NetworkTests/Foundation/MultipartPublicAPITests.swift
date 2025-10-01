import Foundation
import XCTest
import Network

final class MultipartPublicAPITests: XCTestCase {

    // MARK: - Construction

    func test_multipartTypesAreConstructibleFromPublicAPI() {
        let textFile = MultipartFile(
            fieldName: "file",
            fileName: "sample.txt",
            mimeType: "text/plain",
            data: Data("hello".utf8)
        )
        let jsonPart = MultipartJSON(
            jsonName: "payload",
            data: Data("{\"key\":\"value\"}".utf8)
        )

        XCTAssertEqual(textFile.fieldName, "file")
        XCTAssertEqual(textFile.fileName, "sample.txt")
        XCTAssertEqual(textFile.mimeType, "text/plain")
        XCTAssertEqual(textFile.data, Data("hello".utf8))

        XCTAssertEqual(jsonPart.jsonName, "payload")
        XCTAssertEqual(jsonPart.data, Data("{\"key\":\"value\"}".utf8))
    }
}
