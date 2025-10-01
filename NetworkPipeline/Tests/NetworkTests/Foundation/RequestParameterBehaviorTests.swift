import XCTest
@testable import Network

final class RequestParameterBehaviorTests: XCTestCase {

    // MARK: - RequestParameters

    func test_queryItemsApplyToURLRequest() throws {
        let url = URL(string: "https://example.com/api")!
        let request = URLRequest(url: url)
        let parameters = RequestParameters.queryItems(["key": "value"])

        let configuredRequest = try parameters.apply(to: request)

        XCTAssertTrue(configuredRequest.url?.absoluteString.contains("key=value") == true)
    }

    func test_jsonBodyApplySetsBodyAndContentType() throws {
        let url = URL(string: "https://example.com/api")!
        let request = URLRequest(url: url)
        let body = Data("{\"name\":\"test\"}".utf8)
        let parameters = RequestParameters.jsonBody(body)

        let configuredRequest = try parameters.apply(to: request)

        XCTAssertEqual(configuredRequest.httpBody, body)
        XCTAssertEqual(configuredRequest.value(forHTTPHeaderField: "Content-Type"), "application/json")
    }

    // MARK: - RequestTask

    func test_requestTaskDelegatesQueryEncodingToRequestParameters() throws {
        let url = URL(string: "https://example.com/api")!
        let request = URLRequest(url: url)
        let task = RequestTask.requestParameters(.queryItems(["q": "swift"]))

        let configuredRequest = try task.configureURLRequest(request)

        XCTAssertTrue(configuredRequest.url?.absoluteString.contains("q=swift") == true)
    }

    func test_requestTaskDelegatesJSONBodyToRequestParameters() throws {
        let url = URL(string: "https://example.com/api")!
        let request = URLRequest(url: url)
        let body = Data("{\"id\":1}".utf8)
        let task = RequestTask.requestParameters(.jsonBody(body))

        let configuredRequest = try task.configureURLRequest(request)

        XCTAssertEqual(configuredRequest.httpBody, body)
        XCTAssertEqual(configuredRequest.value(forHTTPHeaderField: "Content-Type"), "application/json")
    }

    // MARK: - Multipart

    func test_multipartUploadIncludesJSONPart() throws {
        let url = URL(string: "https://example.com/upload")!
        let request = URLRequest(url: url)

        let jsonItem = MultipartJSON(jsonName: "payload", data: Data("{\"id\":1}".utf8))
        let textFile = MultipartFile(
            fieldName: "file",
            fileName: "a.txt",
            mimeType: "text/plain",
            data: Data("hello".utf8)
        )

        let task = RequestTask.uploadMultipart(
            jsons: [jsonItem],
            files: [textFile],
            additionalFields: ["meta": "ok"]
        )

        let configuredRequest = try task.configureURLRequest(request)
        let contentType = configuredRequest.value(forHTTPHeaderField: "Content-Type") ?? ""
        let bodyText = String(data: configuredRequest.httpBody ?? Data(), encoding: .utf8) ?? ""

        XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary="))
        XCTAssertTrue(bodyText.contains("name=\"payload\""))
        XCTAssertTrue(bodyText.contains("{\"id\":1}"))
    }

    // MARK: - Sendable Boundary

    func test_targetTypeCanCrossTaskBoundary() async {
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

    // MARK: - Negative Case

    func test_queryItemsThrowInvalidURLWhenRequestURLIsMissing() {
        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.url = nil

        XCTAssertThrowsError(try RequestParameters.queryItems(["k": "v"]).apply(to: request)) { error in
            guard case RequestParameters.ApplyError.invalidURL = error else {
                XCTFail("기대한 오류는 RequestParameters.ApplyError.invalidURL인데 \(error)가 반환됐습니다.")
                return
            }
        }
    }
}
