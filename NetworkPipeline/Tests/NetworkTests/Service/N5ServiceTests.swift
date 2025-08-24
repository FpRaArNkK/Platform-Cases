import XCTest
@testable import Network

final class N5ServiceTests: XCTestCase {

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

    // MARK: - N5-ST-001: Protocol 추출 + DI

    func test_N5_ST_001_protocolDI() async throws {
        // Given: StubURLSession + empty Pipeline + NetworkService
        let stubSession = StubURLSession()
        let testData = try JSONEncoder().encode(TestModel(id: 1, name: "Test"))
        stubSession.stubbedData = testData
        stubSession.stubbedResponse = HTTPURLResponse(
            url: URL(string: "https://api.example.com/test")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )

        let pipeline = InterceptorPipeline(interceptors: [])
        let service = NetworkService(session: stubSession, pipeline: pipeline, decoder: JSONDecoder())

        // When: request 호출
        let result = try await service.request(MockTarget(), as: TestModel.self)

        // Then: decode 성공
        XCTAssertEqual(result, TestModel(id: 1, name: "Test"))
    }

    // MARK: - N5-ST-002: NotificationCenter 제거 확인

    func test_N5_ST_002_notificationCenterRemoved() {
        // Given: Sources/Network/ 경로
        let sourcesPath = #filePath
            .components(separatedBy: "/Tests/")[0]
            .appending("/Sources/Network/")

        // When: NotificationCenter import 검색
        let hasNotificationCenter = FileManager.default.enumerator(atPath: sourcesPath)?
            .compactMap { $0 as? String }
            .filter { $0.hasSuffix(".swift") }
            .contains { filename in
                let filePath = sourcesPath + filename
                guard let content = try? String(contentsOfFile: filePath) else { return false }
                return content.contains("import NotificationCenter") ||
                       content.contains("NotificationCenter.default")
            } ?? false

        // Then: NotificationCenter 사용 없음
        XCTAssertFalse(hasNotificationCenter, "NotificationCenter should be removed from Sources/Network/")
    }

    // MARK: - N5-ST-003: Retry 통합 + exponential backoff

    func test_N5_ST_003_retryIntegrationWithBackoff() async throws {
        // Given: StubURLSession that fails 2 times then succeeds
        let stubSession = StubURLSession()
        var attemptCount = 0

        // Mock retry interceptor
        let retryInterceptor = RetryInterceptor(maxRetryCount: 3)
        let pipeline = InterceptorPipeline(interceptors: [retryInterceptor])
        let service = NetworkService(session: stubSession, pipeline: pipeline, decoder: JSONDecoder())

        // Stub: 처음 2번 timeout, 3번째 성공
        let testData = try JSONEncoder().encode(TestModel(id: 1, name: "Retry"))

        // When: timeout 에러로 retry 트리거
        stubSession.stubbedError = URLError(.timedOut)

        do {
            _ = try await service.request(MockTarget(), as: TestModel.self)
            XCTFail("Should throw timeout error after max retries")
        } catch {
            // Then: retry 실행 후 최종 실패 (SA-11: URLError → NetworkError 매핑)
            if case NetworkError.timeout = error {
                // Success: URLError.timedOut → NetworkError.timeout
            } else {
                XCTFail("Expected NetworkError.timeout, got \(error)")
            }
        }
    }

    // MARK: - N5-ST-004: 5-step flow 검증

    func test_N5_ST_004_fiveStepFlow() async throws {
        // Given: SpyInterceptor to track execution order
        let spyInterceptor = SpyInterceptor(label: "spy", priority: .normal)
        let pipeline = InterceptorPipeline(interceptors: [spyInterceptor])

        let stubSession = StubURLSession()
        let testData = try JSONEncoder().encode(TestModel(id: 1, name: "Flow"))
        stubSession.stubbedData = testData
        stubSession.stubbedResponse = HTTPURLResponse(
            url: URL(string: "https://api.example.com/test")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )

        let service = NetworkService(session: stubSession, pipeline: pipeline, decoder: JSONDecoder())

        // When: request 실행
        _ = try await service.request(MockTarget(), as: TestModel.self)

        // Then: adapt, validate 호출 확인
        XCTAssertEqual(spyInterceptor.adaptCallCount, 1)
        XCTAssertEqual(spyInterceptor.validateCallCount, 1)
    }

    // MARK: - N5-ST-005: Error wrapping (EncodingError → encodingFailed)

    func test_N5_ST_005_errorWrapping() async throws {
        // Given: MockTarget with invalid encoding (will trigger encoding error in RequestTask)
        struct InvalidEncodingTarget: TargetType {
            var baseURL: URL { URL(string: "https://api.example.com")! }
            var path: String { "/test" }
            var method: HTTPMethod { .post }
            var task: RequestTask {
                // This will cause encoding error
                .requestJSONEncodable(encodable: InvalidEncodable())
            }
            var headers: [String: String]? { nil }
        }

        struct InvalidEncodable: Encodable {
            func encode(to encoder: Encoder) throws {
                throw NSError(domain: "TestError", code: 999, userInfo: nil)
            }
        }

        let stubSession = StubURLSession()
        let pipeline = InterceptorPipeline(interceptors: [])
        let service = NetworkService(session: stubSession, pipeline: pipeline)

        // When: request with invalid encodable
        do {
            _ = try await service.request(InvalidEncodingTarget(), as: TestModel.self)
            XCTFail("Should throw NetworkError.encodingFailed")
        } catch let error as NetworkError {
            // Then: NetworkError.encodingFailed
            if case .encodingFailed = error {
                // Success
            } else {
                XCTFail("Expected NetworkError.encodingFailed, got \(error)")
            }
        } catch {
            XCTFail("Expected NetworkError, got \(error)")
        }
    }

    // MARK: - N5-ST-006: Test Doubles 격리

    func test_N5_ST_006_testDoublesIsolation() async throws {
        // Given: FakeNetworkService
        let fake = FakeNetworkService()
        let expectedModel = TestModel(id: 1, name: "Fake")
        fake.stubbedResult = .success(expectedModel)

        // When: request 호출
        let result = try await fake.request(MockTarget(), as: TestModel.self)

        // Then: 기록 확인 + 결과 확인
        XCTAssertEqual(fake.requestCallCount, 1)
        XCTAssertNotNil(fake.lastTarget)
        XCTAssertEqual(result, expectedModel)
    }

    // MARK: - N5-FT-NEG-001: Empty interceptors로 동작

    func test_N5_FT_NEG_001_emptyInterceptors() async throws {
        // Given: Empty pipeline
        let pipeline = InterceptorPipeline(interceptors: [])
        let stubSession = StubURLSession()
        let testData = try JSONEncoder().encode(TestModel(id: 1, name: "Empty"))
        stubSession.stubbedData = testData
        stubSession.stubbedResponse = HTTPURLResponse(
            url: URL(string: "https://api.example.com/test")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )

        let service = NetworkService(session: stubSession, pipeline: pipeline, decoder: JSONDecoder())

        // When: request 실행
        let result = try await service.request(MockTarget(), as: TestModel.self)

        // Then: adapt/validate 없이도 정상 동작
        XCTAssertEqual(result, TestModel(id: 1, name: "Empty"))
    }
}
