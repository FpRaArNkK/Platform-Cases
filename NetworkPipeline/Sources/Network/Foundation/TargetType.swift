import Foundation

/// 네트워크 요청을 정의하는 프로토콜
protocol TargetType {
    var baseURL: URL { get }
    var path: String { get }
    var method: HTTPMethod { get }
    var task: RequestTask { get }
    var headers: [String: String]? { get }
    var interceptors: [any Interceptor] { get }
}

extension TargetType {
    var headers: [String: String]? { nil }
    var interceptors: [any Interceptor] { [] }
}
