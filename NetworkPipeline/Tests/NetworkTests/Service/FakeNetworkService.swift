import Foundation
@testable import Network

/// FakeNetworkService — Fake 패턴 테스트 더블
/// 상태 기록 + 설정 가능한 결과 반환
final class FakeNetworkService: NetworkServiceProtocol, @unchecked Sendable {
    // MARK: - 기록
    private(set) var requestCallCount = 0
    private(set) var lastTarget: (any TargetType)?

    // MARK: - 설정
    var stubbedResult: Result<Any, Error>?

    // MARK: - NetworkServiceProtocol
    func request<T: Decodable>(
        _ target: some TargetType,
        as type: T.Type
    ) async throws -> T {
        requestCallCount += 1
        lastTarget = target

        guard let stubbedOutcome = stubbedResult else {
            fatalError("FakeNetworkService: stubbedResult가 설정되지 않았습니다.")
        }

        switch stubbedOutcome {
        case .success(let value):
            guard let typedValue = value as? T else {
                fatalError("FakeNetworkService: stubbedResult 타입이 \(T.self)와 일치하지 않습니다.")
            }
            return typedValue

        case .failure(let error):
            throw error
        }
    }
}
