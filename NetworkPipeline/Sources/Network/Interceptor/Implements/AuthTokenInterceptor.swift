import Foundation

/// 네트워크 요청에 인증 정보를 추가하는 인터셉터
package struct AuthTokenInterceptor: Interceptor {
    package let priority: InterceptorPriority = .highest
    private let tokenProvider: @Sendable () async throws -> String?

    /// 초기화
    /// - Parameter tokenProvider: 세션 토큰을 제공하는 클로저
    init(tokenProvider: @escaping @Sendable () async throws -> String?) {
        self.tokenProvider = tokenProvider
    }

    package func adapt(request: URLRequest) async throws -> URLRequest {
        var request = request
        guard let sessionId = try await tokenProvider() else {
            return request
        }
        request.setValue("SESSION-ID \(sessionId)", forHTTPHeaderField: "Authorization")
        return request
    }
}
