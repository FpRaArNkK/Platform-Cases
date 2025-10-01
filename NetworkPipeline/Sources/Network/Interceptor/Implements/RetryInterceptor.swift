import Foundation

/// 요청을 다시 보낼지 판정하고, 실제 재시도 실행은 서비스가 맡긴다.
package struct RetryInterceptor: Interceptor {
    package let priority: InterceptorPriority = .lowest
    package let maxRetryCount: Int?

    private let retryableURLErrorCodes: Set<URLError.Code> = [
        .timedOut,
        .networkConnectionLost,
        .cannotFindHost,
        .cannotConnectToHost,
        .notConnectedToInternet
    ]
    private let retryableServerStatusCodes: Set<Int> = [500, 502, 503, 504]
    private let retryableRequestMethods: Set<String> = [
        HTTPMethod.get.rawValue,
        "HEAD",
        HTTPMethod.delete.rawValue
    ]

    /// 최대 재시도 횟수를 정한다. 기본값은 3회다.
    init(maxRetryCount: Int = 3) {
        self.maxRetryCount = maxRetryCount
    }

    package func retry(request: URLRequest, dueTo error: Error, attempt _: Int) async throws -> Bool {
        guard maxRetryCount != nil else { return false }

        if let urlError = error as? URLError, retryableURLErrorCodes.contains(urlError.code) {
            return true
        }

        if let networkError = error as? NetworkError {
            switch networkError {
            case .timeout, .noInternet:
                return true
            case .serverError(let statusCode, _):
                let requestMethod = request.httpMethod?.uppercased() ?? ""
                return retryableServerStatusCodes.contains(statusCode)
                    && retryableRequestMethods.contains(requestMethod)
            default:
                return false
            }
        }

        return false
    }
}
