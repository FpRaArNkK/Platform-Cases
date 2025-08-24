import Foundation
@testable import Network

/// StubURLSession — Stub 패턴 테스트 더블
/// 시나리오 고정 (미리 정해진 응답 반환)
final class StubURLSession: URLSessionProtocol, @unchecked Sendable {
    // MARK: - 설정 (기본)
    var stubbedData: Data?
    var stubbedResponse: URLResponse?
    var stubbedError: Error?

    // MARK: - 설정 (호출별 응답 분기 — TG-1)
    private(set) var callCount: Int = 0
    var responsesPerCall: [(data: Data?, response: URLResponse?, error: Error?)] = []

    // MARK: - URLSessionProtocol
    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let currentCall = callCount
        callCount += 1

        // 호출별 응답이 설정된 경우
        if currentCall < responsesPerCall.count {
            let entry = responsesPerCall[currentCall]
            if let error = entry.error { throw error }
            return (entry.data ?? Data(), entry.response ?? URLResponse())
        }

        // 기본 동작 (하위 호환)
        if let error = stubbedError {
            throw error
        }

        let data = stubbedData ?? Data()
        let response = stubbedResponse ?? URLResponse()

        return (data, response)
    }
}
