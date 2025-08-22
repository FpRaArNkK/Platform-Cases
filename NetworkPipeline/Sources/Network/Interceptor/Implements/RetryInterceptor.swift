import Foundation

/// 네트워크 요청 재시도 판정을 처리하는 인터셉터
/// 판정만 수행. 실행(delay/backoff)은 Scope 3 N5에서 통합.
package struct RetryInterceptor: Interceptor {
    package let priority: InterceptorPriority = .lowest
    package let maxRetryCount: Int?

    /// 재시도가 필요한 네트워크 오류 목록
    private let retryableErrors: Set<URLError.Code> = [
        .timedOut,
        .networkConnectionLost,
        .cannotFindHost,
        .cannotConnectToHost,
        .notConnectedToInternet
    ]

    /// 초기화
    /// - Parameter maxRetryCount: 최대 재시도 횟수 (기본값: 3)
    init(maxRetryCount: Int = 3) {
        self.maxRetryCount = maxRetryCount
    }

    package func retry(request: URLRequest, dueTo error: Error, attempt: Int) async throws -> Bool {
        guard let maxRetryCount else { return false }
        if attempt >= maxRetryCount { return false }
        guard let urlError = error as? URLError, retryableErrors.contains(urlError.code) else { return false }
        return true
    }
}
