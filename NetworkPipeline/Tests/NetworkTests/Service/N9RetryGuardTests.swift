import XCTest
@testable import Network

final class N9RetryGuardTests: XCTestCase {

    struct MockTarget: TargetType {
        var baseURL: URL { URL(string: "https://api.example.com")! }
        var path: String { "/test" }
        var method: HTTPMethod { .get }
        var task: RequestTask { .requestPlain }
        var headers: [String: String]? { nil }
    }

    // MARK: - N9-RG-001

    func test_N9_RG_001_shouldNotCallRetryAfterCapReached() async throws {
        // Given: maxRetries = 1, always timeout
        let stubSession = StubURLSession()
        stubSession.stubbedError = URLError(.timedOut)

        let spy = SpyInterceptor(label: "n9-cap-guard", priority: .normal, maxRetryCount: 1)
        spy.retryResult = true

        let pipeline = InterceptorPipeline(interceptors: [spy])
        let service = NetworkService(
            session: stubSession,
            pipeline: pipeline,
            decoderFactory: { JSONDecoder() }
        )

        // When/Then: 최종 timeout throw
        do {
            _ = try await service.request(MockTarget(), as: String.self)
            XCTFail("[N9-RG-001] maxRetries 도달 후 timeout 에러를 throw해야 함")
        } catch let error as NetworkError {
            guard case .timeout = error else {
                XCTFail("[N9-RG-001] 기대값은 .timeout, 실제: \(error)")
                return
            }
        } catch {
            XCTFail("[N9-RG-001] 기대값은 NetworkError.timeout, 실제: \(error)")
        }

        // Then: attempt 0에서만 retry 판정 호출, attempt 1(cap)에서는 호출 금지
        XCTAssertEqual(stubSession.callCount, 2, "[N9-RG-001] 네트워크 호출은 2회여야 함")
        XCTAssertEqual(
            spy.retryCallCount,
            1,
            "[N9-RG-001] cap 도달 시 shouldRetry를 호출하면 안 됨"
        )
    }
}
