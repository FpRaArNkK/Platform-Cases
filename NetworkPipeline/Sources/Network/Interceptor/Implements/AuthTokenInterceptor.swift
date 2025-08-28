import Foundation

/// 네트워크 요청에 인증 정보를 추가하는 인터셉터
package struct AuthTokenInterceptor: Interceptor {
    package let priority: InterceptorPriority = .highest
    private let headerField: String
    private let scheme: String
    private let tokenProvider: @Sendable () async throws -> String?

    /// 초기화
    /// - Parameters:
    ///   - headerField: 토큰을 주입할 헤더 필드 (기본값: `"Authorization"`)
    ///   - scheme: Authorization scheme (기본값: `"SESSION-ID"`)
    ///   - tokenProvider: 세션 토큰을 제공하는 클로저
    init(
        headerField: String = "Authorization",
        scheme: String = "SESSION-ID",
        tokenProvider: @escaping @Sendable () async throws -> String?
    ) {
        self.headerField = headerField
        self.scheme = scheme
        self.tokenProvider = tokenProvider
    }

    package func adapt(request: URLRequest) async throws -> URLRequest {
        var request = request
        guard let token = try await tokenProvider() else {
            return request
        }
        request.setValue("\(scheme) \(token)", forHTTPHeaderField: headerField)
        return request
    }
}
