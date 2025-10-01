import XCTest
@testable import Network

final class RetryGuardTests: XCTestCase {

    struct ServiceTarget: TargetType {
        var baseURL: URL { URL(string: "https://api.example.com")! }
        var path: String { "/test" }
        var method: HTTPMethod { .get }
        var task: RequestTask { .requestPlain }
        var headers: [String: String]? { nil }
    }

    // MARK: - Retry Limit Guard

    func test_retryIsNotConsultedAfterRetryLimitIsReached() async throws {
        let stubSession = StubURLSession()
        stubSession.stubbedError = URLError(.timedOut)

        let retrySpy = SpyInterceptor(label: "retry-cap-guard", priority: .normal, maxRetryCount: 1)
        retrySpy.retryResult = true

        let pipeline = InterceptorPipeline(interceptors: [retrySpy])
        let service = NetworkService(
            session: stubSession,
            pipeline: pipeline,
            decoderFactory: { JSONDecoder() }
        )

        do {
            _ = try await service.request(ServiceTarget(), as: String.self)
            XCTFail("재시도 상한에 도달하면 timeout 오류를 던져야 한다.")
        } catch let error as NetworkError {
            guard case .timeout = error else {
                XCTFail("기대한 오류는 .timeout인데 \(error)가 반환됐습니다.")
                return
            }
        } catch {
            XCTFail("기대한 오류는 NetworkError.timeout인데 \(error)가 반환됐습니다.")
        }

        XCTAssertEqual(stubSession.callCount, 2, "재시도 상한이 1이면 네트워크 호출은 두 번이어야 한다.")
        XCTAssertEqual(
            retrySpy.retryCallCount,
            1,
            "재시도 상한에 도달한 뒤에는 shouldRetry를 다시 호출하면 안 된다."
        )
    }
}
