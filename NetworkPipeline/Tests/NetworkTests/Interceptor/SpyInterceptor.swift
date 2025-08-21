import Foundation
@testable import Network

/// Pipeline 실행 정책 관찰을 위한 Spy 패턴 테스트 더블
///
/// `@unchecked Sendable` 사용 근거:
/// - Interceptor: Sendable 계약 준수 필요
/// - class의 mutable `var` 프로퍼티는 컴파일러 검증 불가
/// - 테스트 전용으로 단일 스레드 접근 보장 (XCTest 런타임)
final class SpyInterceptor: Interceptor, @unchecked Sendable {
    // MARK: - Interceptor Protocol Properties

    let priority: InterceptorPriority
    let maxRetryCount: Int?

    // MARK: - Recording Properties

    private(set) var adaptCallCount = 0
    private(set) var validateCallCount = 0
    private(set) var retryCallCount = 0

    // MARK: - Call Order Tracking

    /// 여러 Spy 인스턴스 간 adapt 호출 순서 추적
    static var callOrder: [String] = []

    /// 인스턴스 식별 레이블
    let label: String

    /// 전역 호출 순서 초기화 (매 테스트 setUp에서 호출)
    static func resetCallOrder() {
        callOrder = []
    }

    // MARK: - Configuration Properties

    /// adapt 동작 설정
    var adaptBehavior: AdaptBehavior = .passthrough

    /// retry 반환값 설정
    var retryResult: Bool = false

    enum AdaptBehavior {
        case passthrough
        case throwError(Error)
    }

    // MARK: - Initialization

    init(
        label: String,
        priority: InterceptorPriority = .normal,
        maxRetryCount: Int? = nil
    ) {
        self.label = label
        self.priority = priority
        self.maxRetryCount = maxRetryCount
    }

    // MARK: - Interceptor Protocol Methods

    func adapt(request: URLRequest) async throws -> URLRequest {
        adaptCallCount += 1
        Self.callOrder.append(label)

        switch adaptBehavior {
        case .passthrough:
            return request
        case .throwError(let error):
            throw error
        }
    }

    func validate(response: URLResponse, data: Data) async throws {
        validateCallCount += 1
    }

    func retry(request: URLRequest, dueTo error: Error, attempt: Int) async throws -> Bool {
        retryCallCount += 1
        return retryResult
    }
}
