import Foundation
@testable import Network

/// StubURLSession — Stub 패턴 테스트 더블
/// 시나리오 고정 (미리 정해진 응답 반환)
final class StubURLSession: URLSessionProtocol, @unchecked Sendable {
    // MARK: - 설정
    var stubbedData: Data?
    var stubbedResponse: URLResponse?
    var stubbedError: Error?

    // MARK: - URLSessionProtocol
    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        if let error = stubbedError {
            throw error
        }

        let data = stubbedData ?? Data()
        let response = stubbedResponse ?? URLResponse()

        return (data, response)
    }
}
