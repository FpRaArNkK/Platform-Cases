import Foundation

/// 네트워크 요청 캐싱을 처리하는 인터셉터
package struct CachingInterceptor: Interceptor {
    package let priority: InterceptorPriority = .low
    let shouldForceRefresh: Bool

    /// 초기화
    /// - Parameter shouldForceRefresh: `true`이면 캐싱을 무시하고 강제 로드
    init(shouldForceRefresh: Bool = false) {
        self.shouldForceRefresh = shouldForceRefresh
    }

    package func adapt(request: URLRequest) async throws -> URLRequest {
        var request = request

        // GET 요청에 대해서만 캐싱 정책을 적용
        guard request.httpMethod == HTTPMethod.get.rawValue else {
            return request
        }

        request.cachePolicy = shouldForceRefresh ? .reloadIgnoringLocalCacheData : .returnCacheDataElseLoad
        return request
    }
}
