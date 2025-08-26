import XCTest
@testable import Network

/// N6 Senior Audit 보강 테스트 (SA-10~14, SA-16, TG-1, TG-5)
final class N6AuditTests: XCTestCase {

    // MARK: - Test Helpers

    struct MockTarget: TargetType {
        var baseURL: URL { URL(string: "https://api.example.com")! }
        var path: String { "/test" }
        var method: HTTPMethod { .get }
        var task: RequestTask { .requestPlain }
        var headers: [String: String]? { nil }
    }

    struct TestModel: Codable, Equatable {
        let id: Int
        let name: String
    }

    private func makeHTTP200() -> HTTPURLResponse {
        HTTPURLResponse(
            url: URL(string: "https://api.example.com/test")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!
    }

    // MARK: - N6-ST-001: Retry 성공 시나리오 (TG-1)

    func test_N6_ST_001_retrySuccess() async throws {
        // Given: 1번째 timeout, 2번째 성공
        let stubSession = StubURLSession()
        let testModel = TestModel(id: 1, name: "Retry")
        let validJSON = try JSONEncoder().encode(testModel)
        let http200 = makeHTTP200()

        stubSession.responsesPerCall = [
            (data: nil, response: nil, error: URLError(.timedOut)),
            (data: validJSON, response: http200, error: nil)
        ]

        let retryInterceptor = RetryInterceptor(maxRetryCount: 3)
        let pipeline = InterceptorPipeline(interceptors: [retryInterceptor])
        let service = NetworkService(session: stubSession, pipeline: pipeline, decoderFactory: { JSONDecoder() })

        // When: request 호출
        let result = try await service.request(MockTarget(), as: TestModel.self)

        // Then: 성공 + 2회 호출
        XCTAssertEqual(result, testModel)
        XCTAssertEqual(stubSession.callCount, 2)
    }

    // MARK: - N6-ST-002: DecodingError 래핑 (TG-5)

    func test_N6_ST_002_decodingErrorWrapping() async throws {
        // Given: 200 + invalid JSON
        let stubSession = StubURLSession()
        stubSession.stubbedData = Data("not json".utf8)
        stubSession.stubbedResponse = makeHTTP200()

        let pipeline = InterceptorPipeline(interceptors: [])
        let service = NetworkService(session: stubSession, pipeline: pipeline, decoderFactory: { JSONDecoder() })

        // When/Then: DecodingError → NetworkError.decodingError
        do {
            _ = try await service.request(MockTarget(), as: TestModel.self)
            XCTFail("Should throw NetworkError.decodingError")
        } catch let error as NetworkError {
            if case .decodingError(let message) = error {
                XCTAssertNotNil(message)
            } else {
                XCTFail("Expected .decodingError, got \(error)")
            }
        } catch {
            XCTFail("Expected NetworkError, got \(error)")
        }
    }

    // MARK: - N6-FT-NEG-001: URLError 매핑 (SA-11)

    func test_N6_FT_NEG_001_urlErrorMapping() async throws {
        // Given: URLError.timedOut
        let stubSession = StubURLSession()
        stubSession.stubbedError = URLError(.timedOut)

        let pipeline = InterceptorPipeline(interceptors: [])
        let service = NetworkService(session: stubSession, pipeline: pipeline, decoderFactory: { JSONDecoder() })

        // When/Then: URLError.timedOut → NetworkError.timeout
        do {
            _ = try await service.request(MockTarget(), as: TestModel.self)
            XCTFail("Should throw NetworkError.timeout")
        } catch let error as NetworkError {
            if case .timeout = error {
                // Success: URLError.timedOut → NetworkError.timeout
            } else {
                XCTFail("Expected .timeout, got \(error)")
            }
        } catch {
            XCTFail("Expected NetworkError, got \(error)")
        }
    }
}
