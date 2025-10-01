import XCTest
@testable import Network

final class NetworkIntegrationTests: XCTestCase {

    // MARK: - Encoding Failure

    func test_encodingFailuresCanBeWrappedAsNetworkErrors() throws {
        let url = URL(string: "https://example.com")!
        var request = URLRequest(url: url)
        request.url = nil

        let task = RequestTask.requestParameters(.queryItems(["key": "value"]))

        XCTAssertThrowsError(try task.configureURLRequest(request)) { error in
            guard case RequestParameters.ApplyError.invalidURL = error else {
                XCTFail("기대한 오류는 RequestParameters.ApplyError.invalidURL인데 \(error)가 반환됐습니다.")
                return
            }
        }

        do {
            _ = try task.configureURLRequest(request)
            XCTFail("잘못된 URL이면 configureURLRequest가 실패해야 한다.")
        } catch {
            let failure = EncodingFailure(message: error.localizedDescription)
            let networkError = NetworkError.encodingFailed(failure)
            XCTAssertNotNil(networkError.errorDescription)
            XCTAssertTrue(networkError.errorDescription?.contains("인코딩 실패") == true)
        }
    }

    // MARK: - Request Encoding

    func test_requestParametersRemainTheSingleEncodingEntryPoint() throws {
        let url = URL(string: "https://example.com/api")!
        let request = URLRequest(url: url)

        let queryTask = RequestTask.requestParameters(.queryItems(["q": "swift"]))
        let queryRequest = try queryTask.configureURLRequest(request)
        XCTAssertTrue(queryRequest.url?.absoluteString.contains("q=swift") == true)

        let body = Data("{\"name\":\"test\"}".utf8)
        let jsonTask = RequestTask.requestParameters(.jsonBody(body))
        let jsonRequest = try jsonTask.configureURLRequest(request)
        XCTAssertEqual(jsonRequest.httpBody, body)
        XCTAssertEqual(jsonRequest.value(forHTTPHeaderField: "Content-Type"), "application/json")

        let mirror = Mirror(reflecting: queryTask)
        let caseName = String(describing: mirror.children.first?.label ?? "")
        XCTAssertTrue(caseName.contains("requestParameters") || mirror.children.isEmpty)
    }

    // MARK: - Decoder Factory

    func test_decoderFactoryCanCrossSendableBoundary() async throws {
        let stubSession = StubURLSession()
        stubSession.stubbedData = Data("{\"value\":\"test\"}".utf8)
        stubSession.stubbedResponse = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!

        let pipeline = InterceptorPipeline(interceptors: [])

        let decoderFactory: @Sendable () -> JSONDecoder = {
            JSONDecoder(setting: .defaultSetting)
        }

        let service = NetworkService(
            session: stubSession,
            pipeline: pipeline,
            decoderFactory: decoderFactory
        )

        struct DecodedValueResponse: Decodable {
            let value: String
        }

        struct ServiceTarget: TargetType {
            var baseURL: URL { URL(string: "https://example.com")! }
            var path: String { "/test" }
            var method: HTTPMethod { .get }
            var task: RequestTask { .requestPlain }
            var headers: [String: String]? { nil }
        }

        let decodedResponse = try await Task {
            try await service.request(ServiceTarget(), as: DecodedValueResponse.self)
        }.value

        XCTAssertEqual(decodedResponse.value, "test")
    }
}
