import XCTest
@testable import Network

final class N9RetryPolicyTests: XCTestCase {

    // MARK: - Helpers

    private func makeRequest(method: HTTPMethod) -> URLRequest {
        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.httpMethod = method.rawValue
        return request
    }

    // MARK: - N9-RP-001

    func test_N9_RP_001_serverError503_get_shouldRetry() async throws {
        let interceptor = RetryInterceptor(maxRetryCount: 3)
        let request = makeRequest(method: .get)

        let shouldRetry = try await interceptor.retry(
            request: request,
            dueTo: NetworkError.serverError(statusCode: 503, message: nil),
            attempt: 0
        )

        XCTAssertTrue(shouldRetry, "[N9-RP-001] 503 + GET은 retry 대상이어야 함")
    }

    // MARK: - N9-RP-002 (Negative)

    func test_N9_RP_002_serverError503_post_shouldNotRetry() async throws {
        let interceptor = RetryInterceptor(maxRetryCount: 3)
        let request = makeRequest(method: .post)

        let shouldRetry = try await interceptor.retry(
            request: request,
            dueTo: NetworkError.serverError(statusCode: 503, message: nil),
            attempt: 0
        )

        XCTAssertFalse(shouldRetry, "[N9-RP-002] 503 + POST는 retry 대상이 아님")
    }

    // MARK: - N9-RP-003 (Negative)

    func test_N9_RP_003_serverError501_get_shouldNotRetry() async throws {
        let interceptor = RetryInterceptor(maxRetryCount: 3)
        let request = makeRequest(method: .get)

        let shouldRetry = try await interceptor.retry(
            request: request,
            dueTo: NetworkError.serverError(statusCode: 501, message: nil),
            attempt: 0
        )

        XCTAssertFalse(shouldRetry, "[N9-RP-003] 501 + GET은 retry 대상이 아님")
    }
}
