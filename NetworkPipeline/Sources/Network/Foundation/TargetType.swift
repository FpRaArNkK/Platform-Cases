import Foundation

/// 네트워크 요청을 정의하는 프로토콜
public protocol TargetType: Sendable {
    var baseURL: URL { get }
    var path: String { get }
    var method: HTTPMethod { get }
    var task: RequestTask { get }
    var headers: [String: String]? { get }
}

public extension TargetType {
    var headers: [String: String]? { nil }
}
