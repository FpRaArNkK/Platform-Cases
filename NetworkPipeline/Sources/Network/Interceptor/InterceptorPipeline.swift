import Foundation

/// 요청/응답/retry 훅을 우선순위에 따라 연결하는 내부 파이프라인.
package struct InterceptorPipeline: Sendable {
    private let interceptors: [any Interceptor]

    /// 중복 타입을 정리한 뒤 우선순위 순서로 실행 목록을 고정한다.
    init(interceptors: [any Interceptor]) {
        let uniqueInterceptors = Self.removeDuplicates(of: interceptors)
        self.interceptors = Self.sortedByPriority(of: uniqueInterceptors)
    }

    /// 요청을 우선순위 순서로 순차 변환한다.
    func adapt(_ request: URLRequest) async throws -> URLRequest {
        var adaptedRequest = request
        for interceptor in interceptors {
            adaptedRequest = try await interceptor.adapt(request: adaptedRequest)
        }
        return adaptedRequest
    }

    /// 응답 검증 훅을 우선순위 순서로 실행한다.
    func validate(_ response: URLResponse, data responseData: Data) async throws {
        for interceptor in interceptors {
            try await interceptor.validate(response: response, data: responseData)
        }
    }

    /// 재시도를 허용한 첫 인터셉터가 나오면 즉시 true를 반환한다.
    func shouldRetry(_ request: URLRequest, dueTo error: Error, attempt: Int) async throws -> Bool {
        for interceptor in interceptors where try await interceptor.retry(request: request, dueTo: error, attempt: attempt) {
            return true
        }
        return false
    }

    /// 등록된 인터셉터가 요구하는 최대 재시도 횟수를 반환한다.
    func getMaxRetryCount() -> Int? {
        interceptors.compactMap { $0.maxRetryCount }.max()
    }
}

// MARK: - Private Helpers

private extension InterceptorPipeline {
    /// 같은 타입의 인터셉터가 여러 개 들어오면 먼저 등록된 인스턴스를 유지한다.
    static func removeDuplicates(of interceptors: [any Interceptor]) -> [any Interceptor] {
        var seen = Set<String>()
        return interceptors.filter { interceptor in
            seen.insert(String(describing: type(of: interceptor))).inserted
        }
    }

    /// 우선순위가 같으면 타입명으로 정렬해 실행 순서를 고정한다.
    static func sortedByPriority(of interceptors: [any Interceptor]) -> [any Interceptor] {
        interceptors.sorted {
            $0.priority == $1.priority
            ? String(describing: type(of: $0)) < String(describing: type(of: $1))
            : $0.priority < $1.priority
        }
    }
}
