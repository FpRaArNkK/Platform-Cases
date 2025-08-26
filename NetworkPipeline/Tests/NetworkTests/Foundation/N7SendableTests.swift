import XCTest
@testable import Network

final class N7SendableTests: XCTestCase {

    // MARK: - N7-SS-001: RequestParameters.queryItems apply 정상 동작

    func test_N7_SS_001_urlEncodingWithQueryItems() throws {
        let url = URL(string: "https://example.com/api")!
        let request = URLRequest(url: url)
        let parameters = RequestParameters.queryItems(["key": "value"])

        let result = try parameters.apply(to: request)

        XCTAssertTrue(result.url?.absoluteString.contains("key=value") == true)
    }

    // MARK: - N7-SS-002: RequestParameters.jsonBody apply 정상 동작

    func test_N7_SS_002_jsonEncodingWithDataBody() throws {
        let url = URL(string: "https://example.com/api")!
        let request = URLRequest(url: url)
        let body = Data("{\"name\":\"test\"}".utf8)
        let parameters = RequestParameters.jsonBody(body)

        let result = try parameters.apply(to: request)

        XCTAssertEqual(result.httpBody, body)
        XCTAssertEqual(result.value(forHTTPHeaderField: "Content-Type"), "application/json")
    }

    // MARK: - N7-SS-003: RequestTask.requestParameters configureURLRequest 정상

    func test_N7_SS_003_requestParametersDelegatesEncoding() throws {
        let url = URL(string: "https://example.com/api")!
        let request = URLRequest(url: url)
        let task = RequestTask.requestParameters(.queryItems(["q": "swift"]))

        let result = try task.configureURLRequest(request)

        XCTAssertTrue(result.url?.absoluteString.contains("q=swift") == true)
    }

    // MARK: - N7-SS-004: RequestTask.requestParameters jsonBody configureURLRequest 정상

    func test_N7_SS_004_requestJSONBodySetsBodyAndContentType() throws {
        let url = URL(string: "https://example.com/api")!
        let request = URLRequest(url: url)
        let body = Data("{\"id\":1}".utf8)
        let task = RequestTask.requestParameters(.jsonBody(body))

        let result = try task.configureURLRequest(request)

        XCTAssertEqual(result.httpBody, body)
        XCTAssertEqual(result.value(forHTTPHeaderField: "Content-Type"), "application/json")
    }

    // MARK: - N7-SS-005: MultipartJSON(data:) multipart body 구성 정상

    func test_N7_SS_005_multipartContainsJsonPart() throws {
        let url = URL(string: "https://example.com/upload")!
        let request = URLRequest(url: url)

        let jsonItem = MultipartJSON(jsonName: "payload", data: Data("{\"id\":1}".utf8))
        let file = MultipartFile(
            fieldName: "file",
            fileName: "a.txt",
            mimeType: "text/plain",
            data: Data("hello".utf8)
        )

        let task = RequestTask.uploadMultipart(
            jsons: [jsonItem],
            files: [file],
            additionalFields: ["meta": "ok"]
        )

        let result = try task.configureURLRequest(request)
        let contentType = result.value(forHTTPHeaderField: "Content-Type") ?? ""
        let bodyString = String(data: result.httpBody ?? Data(), encoding: .utf8) ?? ""

        XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary="))
        XCTAssertTrue(bodyString.contains("name=\"payload\""))
        XCTAssertTrue(bodyString.contains("{\"id\":1}"))
    }

    // MARK: - N7-SS-006: TargetType Sendable 경계 전달

    func test_N7_SS_006_targetTypeCrossesTaskBoundary() async {
        struct SendableTarget: TargetType {
            var baseURL: URL { URL(string: "https://example.com")! }
            var path: String { "/sendable" }
            var method: HTTPMethod { .get }
            var task: RequestTask { .requestPlain }
            var headers: [String: String]? { nil }
        }

        let target = SendableTarget()
        let path = await Task { target.path }.value

        XCTAssertEqual(path, "/sendable")
    }

    // MARK: - N7-SS-NEG-001: invalid URL 시 RequestParameters.ApplyError.invalidURL throw

    func test_N7_SS_NEG_001_urlEncodingThrowsOnInvalidURL() {
        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.url = nil

        XCTAssertThrowsError(try RequestParameters.queryItems(["k": "v"]).apply(to: request)) { error in
            guard case RequestParameters.ApplyError.invalidURL = error else {
                XCTFail("Expected RequestParameters.ApplyError.invalidURL, got \(error)")
                return
            }
        }
    }
}
