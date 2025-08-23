import Foundation

/// 네트워크 서비스 프로토콜 (Protocol-based DI)
public protocol NetworkServiceProtocol: Sendable {
    /// 네트워크 요청을 수행하고 결과를 디코딩하여 반환
    /// - Parameters:
    ///   - target: API endpoint 정의
    ///   - type: 디코딩할 타입
    /// - Returns: 디코딩된 결과
    func request<T: Decodable>(
        _ target: some TargetType,
        as type: T.Type
    ) async throws -> T
}
