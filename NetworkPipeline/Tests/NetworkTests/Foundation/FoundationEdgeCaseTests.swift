import XCTest
@testable import Network

final class FoundationEdgeCaseTests: XCTestCase {

    // MARK: - Helpers

    private func sourceFileURL(relativeToSources path: String) -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // Foundation/
            .deletingLastPathComponent()   // NetworkTests/
            .deletingLastPathComponent()   // Tests/
            .deletingLastPathComponent()   // NetworkPipeline/
            .appendingPathComponent("Sources/Network")
            .appendingPathComponent(path)
    }

    // MARK: - RequestParameters

    func test_queryItemsApplyReportsInvalidURLMessage() {
        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.url = nil

        XCTAssertThrowsError(try RequestParameters.queryItems(["k": "v"]).apply(to: request)) { error in
            guard case RequestParameters.ApplyError.invalidURL(let message) = error else {
                XCTFail("기대한 오류는 ApplyError.invalidURL인데 \(error)가 반환됐습니다.")
                return
            }
            XCTAssertEqual(message, "Invalid URL")
        }
    }

    // MARK: - Multipart

    func test_multipartBodyIncludesBoundaryAndExpectedParts() throws {
        let request = URLRequest(url: URL(string: "https://example.com/upload")!)
        let jsonPart = MultipartJSON(jsonName: "payload", data: Data("{\"id\":1}".utf8))
        let textFile = MultipartFile(
            fieldName: "file",
            fileName: "sample.txt",
            mimeType: "text/plain",
            data: Data("hello".utf8)
        )

        let task = RequestTask.uploadMultipart(
            jsons: [jsonPart],
            files: [textFile],
            additionalFields: ["meta": "ok"]
        )

        let configuredRequest = try task.configureURLRequest(request)
        let contentType = configuredRequest.value(forHTTPHeaderField: "Content-Type") ?? ""
        XCTAssertTrue(contentType.contains("boundary="), "Content-Type에는 boundary 정보가 포함돼야 한다.")

        guard let boundary = contentType.components(separatedBy: "boundary=").last else {
            XCTFail("Content-Type에서 boundary를 추출할 수 있어야 한다.")
            return
        }
        guard let bodyText = String(data: configuredRequest.httpBody ?? Data(), encoding: .utf8) else {
            XCTFail("multipart body를 문자열로 변환할 수 있어야 한다.")
            return
        }

        let startToken = "--\(boundary)\r\n"
        let endToken = "--\(boundary)--\r\n"
        let boundaryStartCount = bodyText.components(separatedBy: startToken).count - 1
        let dispositionCount = bodyText.components(separatedBy: "Content-Disposition: form-data").count - 1

        XCTAssertEqual(boundaryStartCount, 3, "multipart body는 세 개의 파트 시작 경계를 가져야 한다.")
        XCTAssertEqual(dispositionCount, 3, "multipart body는 세 번의 Content-Disposition 헤더를 포함해야 한다.")
        XCTAssertTrue(bodyText.hasSuffix(endToken), "multipart body는 종료 경계로 끝나야 한다.")
    }

    // MARK: - Public API

    func test_targetTypeDefaultHeadersRemainPublic() throws {
        let fileURL = sourceFileURL(relativeToSources: "Foundation/TargetType.swift")
        let sourceText = try String(contentsOf: fileURL, encoding: .utf8)
        XCTAssertTrue(sourceText.contains("public extension TargetType"))
    }
}
