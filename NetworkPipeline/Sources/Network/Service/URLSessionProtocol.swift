import Foundation

/// URLSession 추상화 프로토콜 (테스트 DI용)
package protocol URLSessionProtocol: Sendable {
    /// 네트워크 요청을 수행하여 데이터와 응답을 반환
    /// - Parameter request: URLRequest
    /// - Returns: (Data, URLResponse) 튜플
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

/// URLSession이 URLSessionProtocol을 자동 충족하도록 extension
extension URLSession: URLSessionProtocol {}
