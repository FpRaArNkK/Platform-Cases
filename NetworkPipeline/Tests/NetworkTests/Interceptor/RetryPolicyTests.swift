import XCTest
@testable import Network

final class RetryPolicyTests: XCTestCase {

    // MARK: - Helpers

    private func makeRequest(method: HTTPMethod) -> URLRequest {
        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.httpMethod = method.rawValue
        return request
    }

    // MARK: - Retryable Cases

    func test_retryAllows503ForGetRequests() async throws {
        let retryInterceptor = RetryInterceptor(maxRetryCount: 3)
        let request = makeRequest(method: .get)

        let shouldRetry = try await retryInterceptor.retry(
            request: request,
            dueTo: NetworkError.serverError(statusCode: 503, message: nil),
            attempt: 0
        )

        XCTAssertTrue(shouldRetry, "503 응답과 GET 조합은 재시도 대상이어야 한다.")
    }

    // MARK: - Negative Cases

    func test_retryRejects503ForPostRequests() async throws {
        let retryInterceptor = RetryInterceptor(maxRetryCount: 3)
        let request = makeRequest(method: .post)

        let shouldRetry = try await retryInterceptor.retry(
            request: request,
            dueTo: NetworkError.serverError(statusCode: 503, message: nil),
            attempt: 0
        )

        XCTAssertFalse(shouldRetry, "503 응답이라도 POST 요청은 재시도 대상이 아니다.")
    }

    func test_retryRejectsNonRetryableServerStatus() async throws {
        let retryInterceptor = RetryInterceptor(maxRetryCount: 3)
        let request = makeRequest(method: .get)

        let shouldRetry = try await retryInterceptor.retry(
            request: request,
            dueTo: NetworkError.serverError(statusCode: 501, message: nil),
            attempt: 0
        )

        XCTAssertFalse(shouldRetry, "재시도 허용 목록에 없는 서버 오류는 거절해야 한다.")
    }
}
