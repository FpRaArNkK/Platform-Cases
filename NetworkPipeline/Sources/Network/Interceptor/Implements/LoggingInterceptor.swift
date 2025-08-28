import Foundation
import os.log

/// 네트워크 요청/응답을 로깅하는 인터셉터
package struct LoggingInterceptor: Interceptor {
    package let priority: InterceptorPriority = .high
    private let logger = Logger(
        subsystem: "com.platform.network",
        category: "LoggingInterceptor"
    )

    package func adapt(request: URLRequest) async throws -> URLRequest {
        logger.log("""
        🔹 [REQUEST START]
        - Time: \(Date())
        - URL: \(request.url?.absoluteString ?? "Unknown URL")
        - Method: \(request.httpMethod ?? "Unknown Method")
        - Headers: \(request.allHTTPHeaderFields ?? [:])
        - Body: \(request.httpBody.flatMap { String(data: $0, encoding: .utf8) } ?? "No Body")
        """)
        return request
    }

    package func validate(response: URLResponse, data: Data) async throws {
        guard let httpResponse = response as? HTTPURLResponse else { return }
        logger.log("""
        ✅ [RESPONSE RECEIVED]
        - Time: \(Date())
        - URL: \(httpResponse.url?.absoluteString ?? "Unknown URL")
        - Status Code: \(httpResponse.statusCode)
        - Headers: \(httpResponse.allHeaderFields)
        - Body: \(String(data: data, encoding: .utf8) ?? "No Body")
        """)
    }

    package func retry(request: URLRequest, dueTo error: Error, attempt: Int) async throws -> Bool {
        logger.warning("""
        ⚠️ [RETRY ATTEMPT]
        - Attempt: \(attempt)
        - URL: \(request.url?.absoluteString ?? "Unknown URL")
        - Error: \(error.localizedDescription)
        """)
        return false
    }
}
