import Foundation

/// URLSession을 테스트 더블로 바꿔 끼우기 위한 최소 세션 추상화.
package protocol URLSessionProtocol: Sendable {
    /// 요청을 보내고 원본 데이터와 응답을 그대로 돌려준다.
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

extension URLSession: URLSessionProtocol {}
