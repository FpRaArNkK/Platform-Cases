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
    private let retryableServerStatusCodes: Set<Int> = [500, 502, 503, 504]
    private let retryableMethods: Set<String> = [
        HTTPMethod.get.rawValue,
        "HEAD",
        HTTPMethod.delete.rawValue
    ]

    /// 초기화
    /// - Parameter maxRetryCount: 최대 재시도 횟수 (기본값: 3)
    init(maxRetryCount: Int = 3) {
        self.maxRetryCount = maxRetryCount
    }

    package func retry(request: URLRequest, dueTo error: Error, attempt _: Int) async throws -> Bool {
        guard maxRetryCount != nil else { return false }

        // URLError 직접 매칭
        if let urlError = error as? URLError, retryableErrors.contains(urlError.code) {
            return true
        }

        // SA-11: NetworkError 매핑 후 전달되는 경우
        if let networkError = error as? NetworkError {
            switch networkError {
            case .timeout, .noInternet:
                return true
            case .serverError(let statusCode, _):
                let method = request.httpMethod?.uppercased() ?? ""
                return retryableServerStatusCodes.contains(statusCode)
                    && retryableMethods.contains(method)
            default:
                return false
            }
        }

        return false
    }
}
