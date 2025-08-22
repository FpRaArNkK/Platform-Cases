import Foundation

/// 여러 Interceptor를 관리하는 파이프라인
package struct InterceptorPipeline: Sendable {
    private let interceptors: [any Interceptor]

    /// InterceptorPipeline 초기화 (중복 제거 후 우선순위 정렬)
    init(interceptors: [any Interceptor]) {
        let unique = InterceptorPipeline.removeDuplicates(of: interceptors)
        self.interceptors = InterceptorPipeline.sortedByPriority(of: unique)
    }

    /// 요청을 변환 — 정렬 순서로 순차 체이닝
    func adapt(_ request: URLRequest) async throws -> URLRequest {
        var adapted = request
        for interceptor in interceptors {
            adapted = try await interceptor.adapt(request: adapted)
        }
        return adapted
    }

    /// 응답을 검증 — 정렬 순서로 순차 실행
    func validate(_ response: URLResponse, data: Data) async throws {
        for interceptor in interceptors {
            try await interceptor.validate(response: response, data: data)
        }
    }

    /// 재시도 여부 판정 — 첫 번째 true 시 short-circuit
    func shouldRetry(_ request: URLRequest, dueTo error: Error, attempt: Int) async throws -> Bool {
        for interceptor in interceptors where try await interceptor.retry(request: request, dueTo: error, attempt: attempt) {
            return true
        }
        return false
    }

    /// 전체 interceptor 중 최대 재시도 횟수
    func getMaxRetryCount() -> Int? {
        interceptors.compactMap { $0.maxRetryCount }.max()
    }
}

// MARK: - Private Helpers

private extension InterceptorPipeline {
    /// 중복 제거 — 타입 기반 (동일 타입은 먼저 등록된 인스턴스 유지)
    static func removeDuplicates(of interceptors: [any Interceptor]) -> [any Interceptor] {
        var seen = Set<String>()
        return interceptors.filter { interceptor in
            seen.insert(String(describing: type(of: interceptor))).inserted
        }
    }

    /// 우선순위 정렬 — priority 오름차순, 동일 시 타입명 사전순
    static func sortedByPriority(of interceptors: [any Interceptor]) -> [any Interceptor] {
        interceptors.sorted {
            $0.priority == $1.priority
            ? String(describing: type(of: $0)) < String(describing: type(of: $1))
            : $0.priority < $1.priority
        }
    }
}
