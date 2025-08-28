import XCTest
@testable import Network

final class N10EdgeCaseTests: XCTestCase {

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

    // MARK: - N10-EC-001: TG-3

    func test_N10_EC_001_applyErrorInvalidURL_containsExpectedMessage() {
        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.url = nil

        XCTAssertThrowsError(try RequestParameters.queryItems(["k": "v"]).apply(to: request)) { error in
            guard case RequestParameters.ApplyError.invalidURL(let message) = error else {
                XCTFail("[N10-EC-001] 기대값은 ApplyError.invalidURL, 실제: \(error)")
                return
            }
            XCTAssertEqual(message, "Invalid URL")
        }
    }

    // MARK: - N10-EC-002: TG-4

    func test_N10_EC_002_multipartBody_hasBoundaryAndPartStructure() throws {
        let request = URLRequest(url: URL(string: "https://example.com/upload")!)
        let json = MultipartJSON(jsonName: "payload", data: Data("{\"id\":1}".utf8))
        let file = MultipartFile(
            fieldName: "file",
            fileName: "sample.txt",
            mimeType: "text/plain",
            data: Data("hello".utf8)
        )

        let task = RequestTask.uploadMultipart(
            jsons: [json],
            files: [file],
            additionalFields: ["meta": "ok"]
        )

        let configured = try task.configureURLRequest(request)
        let contentType = configured.value(forHTTPHeaderField: "Content-Type") ?? ""
        XCTAssertTrue(contentType.contains("boundary="), "[N10-EC-002] Content-Type에 boundary가 포함되어야 함")

        guard let boundary = contentType.components(separatedBy: "boundary=").last else {
            XCTFail("[N10-EC-002] boundary 추출 실패")
            return
        }
        guard let body = String(data: configured.httpBody ?? Data(), encoding: .utf8) else {
            XCTFail("[N10-EC-002] multipart body를 문자열로 변환할 수 없음")
            return
        }

        let startToken = "--\(boundary)\r\n"
        let endToken = "--\(boundary)--\r\n"
        let boundaryStartCount = body.components(separatedBy: startToken).count - 1
        let dispositionCount = body.components(separatedBy: "Content-Disposition: form-data").count - 1

        XCTAssertEqual(boundaryStartCount, 3, "[N10-EC-002] 파트 시작 경계는 3회여야 함")
        XCTAssertEqual(dispositionCount, 3, "[N10-EC-002] Content-Disposition은 3회여야 함")
        XCTAssertTrue(body.hasSuffix(endToken), "[N10-EC-002] 종료 경계로 끝나야 함")
    }

    // MARK: - N10-PP-003: N10-A06

    func test_N10_PP_003_targetTypeHeadersDefault_isPublicExtension() throws {
        let fileURL = sourceFileURL(relativeToSources: "Foundation/TargetType.swift")
        let source = try String(contentsOf: fileURL, encoding: .utf8)
        XCTAssertTrue(source.contains("public extension TargetType"))
    }
}
