import Foundation

/// 네트워크 요청/응답을 가로채는 인터셉터 프로토콜
package protocol Interceptor: Sendable {
    /// 인터셉터의 우선순위
    var priority: InterceptorPriority { get }
    /// 요청 재수행 최대값
    var maxRetryCount: Int? { get }
    /// 요청을 변환하는 메서드 (예: 헤더 추가, URL 변경 등)
    func adapt(request: URLRequest) async throws -> URLRequest
    /// 응답을 검증하는 메서드 (예: HTTP 상태 코드 확인)
    func validate(response: URLResponse, data: Data) async throws
    /// 재시도 여부를 결정하는 메서드
    func retry(request: URLRequest, dueTo error: Error, attempt: Int) async throws -> Bool
}

/// 기본 구현 제공 (옵션 메서드 역할)
extension Interceptor {
    package var priority: InterceptorPriority { .normal }
    package var maxRetryCount: Int? { nil }
    package func adapt(request: URLRequest) async throws -> URLRequest { request }
    package func validate(response: URLResponse, data: Data) async throws {}
    package func retry(request: URLRequest, dueTo error: Error, attempt: Int) async throws -> Bool { false }
}
