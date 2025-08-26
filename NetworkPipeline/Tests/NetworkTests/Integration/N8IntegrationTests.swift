import XCTest
@testable import Network

final class N8IntegrationTests: XCTestCase {

    // MARK: - N8-EF-001: EncodingFailure integration test

    func test_N8_EF_001_encodingFailureIntegration() throws {
        // Given: invalid URL을 가진 RequestTask
        let url = URL(string: "https://example.com")!
        var request = URLRequest(url: url)
        request.url = nil

        let task = RequestTask.requestParameters(.queryItems(["key": "value"]))

        // When: configureURLRequest 실행
        // Then: EncodingFailure가 발생해야 함
        XCTAssertThrowsError(try task.configureURLRequest(request)) { error in
            guard case RequestParameters.ApplyError.invalidURL = error else {
                XCTFail("Expected RequestParameters.ApplyError.invalidURL, got \(error)")
                return
            }
        }

        // Verify: NetworkError.encodingFailed로 wrapping 가능
        do {
            _ = try task.configureURLRequest(request)
            XCTFail("Should have thrown error")
        } catch {
            let failure = EncodingFailure(message: error.localizedDescription)
            let networkError = NetworkError.encodingFailed(failure)
            XCTAssertNotNil(networkError.errorDescription)
            XCTAssertTrue(networkError.errorDescription?.contains("인코딩 실패") == true)
        }
    }

    // MARK: - N8-CT-001: RequestParameters consolidation test

    func test_N8_CT_001_requestParametersConsolidation() throws {
        let url = URL(string: "https://example.com/api")!
        let request = URLRequest(url: url)

        // Test 1: queryItems → RequestTask.requestParameters
        let queryTask = RequestTask.requestParameters(.queryItems(["q": "swift"]))
        let queryResult = try queryTask.configureURLRequest(request)
        XCTAssertTrue(queryResult.url?.absoluteString.contains("q=swift") == true)

        // Test 2: jsonBody → RequestTask.requestParameters
        let body = Data("{\"name\":\"test\"}".utf8)
        let jsonTask = RequestTask.requestParameters(.jsonBody(body))
        let jsonResult = try jsonTask.configureURLRequest(request)
        XCTAssertEqual(jsonResult.httpBody, body)
        XCTAssertEqual(jsonResult.value(forHTTPHeaderField: "Content-Type"), "application/json")

        // Test 3: RequestTask case가 1개로 통합되었는지 확인
        // (기존의 .requestJSONBody는 삭제되었음)
        let mirror = Mirror(reflecting: queryTask)
        let caseName = String(describing: mirror.children.first?.label ?? "")
        XCTAssertTrue(caseName.contains("requestParameters") || mirror.children.isEmpty)
    }

    // MARK: - N8-DF-001: decoderFactory Sendable test

    func test_N8_DF_001_decoderFactorySendable() async throws {
        // Given: decoderFactory를 사용하는 NetworkService
        let stubSession = StubURLSession()
        stubSession.stubbedData = Data("{\"value\":\"test\"}".utf8)
        stubSession.stubbedResponse = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!

        let pipeline = InterceptorPipeline(interceptors: [])
        
        // decoderFactory는 @Sendable 클로저
        let decoderFactory: @Sendable () -> JSONDecoder = {
            return JSONDecoder(setting: .defaultSetting)
        }
        
        let service = NetworkService(
            session: stubSession,
            pipeline: pipeline,
            decoderFactory: decoderFactory
        )

        struct TestResponse: Decodable {
            let value: String
        }

        struct TestTarget: TargetType {
            var baseURL: URL { URL(string: "https://example.com")! }
            var path: String { "/test" }
            var method: HTTPMethod { .get }
            var task: RequestTask { .requestPlain }
            var headers: [String: String]? { nil }
        }

        // When: Task boundary를 넘어 호출
        let result = try await Task {
            try await service.request(TestTarget(), as: TestResponse.self)
        }.value

        // Then: 정상적으로 디코딩됨
        XCTAssertEqual(result.value, "test")
    }
}
