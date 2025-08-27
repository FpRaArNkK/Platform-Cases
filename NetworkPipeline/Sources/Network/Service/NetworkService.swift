import Foundation

/// 네트워크 서비스 구현 (Protocol-based DI)
public final class NetworkService: NetworkServiceProtocol, Sendable {
    private let session: any URLSessionProtocol
    private let pipeline: InterceptorPipeline
    private let decoderFactory: @Sendable () -> JSONDecoder

    /// 초기화
    /// - Parameters:
    ///   - session: URLSession 또는 테스트용 Stub (기본값: URLSession.shared)
    ///   - pipeline: Interceptor 파이프라인 (필수 주입)
    ///   - decoderFactory: JSON 디코더 팩토리 (기본값: 기본 설정 디코더)
    package init(
        session: any URLSessionProtocol = URLSession.shared,
        pipeline: InterceptorPipeline,
        decoderFactory: @escaping @Sendable () -> JSONDecoder = { JSONDecoder(setting: .defaultSetting) }
    ) {
        self.session = session
        self.pipeline = pipeline
        self.decoderFactory = decoderFactory
    }

    /// 네트워크 요청 수행 (5-step flow + retry 통합)
    public func request<T: Decodable>(
        _ target: some TargetType,
        as type: T.Type
    ) async throws -> T {
        let maxRetries = pipeline.getMaxRetryCount() ?? 0
        var attempt = 0

        while true {
            // SA-13: Cancellation check
            try Task.checkCancellation()

            // SA-14: buildRequest 1회 (loop 상단, catch에서 재활용)
            let request = try buildRequest(from: target)

            do {
                // Step 2: Adapt via Pipeline
                let adaptedRequest = try await pipeline.adapt(request)

                // Step 3: Execute Network Call
                let (data, response) = try await session.data(for: adaptedRequest)

                // Step 4: Validate via Pipeline
                try await pipeline.validate(response, data: data)

                // Step 5: Decode — SA-10: DecodingError 래핑
                do {
                    let decoder = decoderFactory()
                    let decoded = try decoder.decode(T.self, from: data)
                    return decoded
                } catch let decodingError as DecodingError {
                    throw NetworkError.decodingError(
                        message: decodingError.localizedDescription
                    )
                }

            } catch let urlError as URLError {
                // SA-11: URLError → NetworkError 매핑
                let networkError = NetworkError.from(urlError: urlError)

                // SA-20: retry cap은 Service 단일 책임
                if attempt >= maxRetries {
                    throw networkError
                }

                // SA-12: shouldRetry 에러 전파
                let shouldRetry: Bool
                do {
                    shouldRetry = try await pipeline.shouldRetry(request, dueTo: networkError, attempt: attempt)
                } catch {
                    throw error
                }

                if shouldRetry {
                    let delayNanoseconds = retryDelay(for: attempt)
                    try await Task.sleep(nanoseconds: delayNanoseconds)
                    attempt += 1
                    continue
                } else {
                    throw networkError
                }

            } catch {
                // SA-20: retry cap은 Service 단일 책임
                if attempt >= maxRetries {
                    throw error
                }

                // SA-12: shouldRetry 에러 전파 (non-URLError)
                let shouldRetry: Bool
                do {
                    shouldRetry = try await pipeline.shouldRetry(request, dueTo: error, attempt: attempt)
                } catch {
                    throw error
                }

                if shouldRetry {
                    let delayNanoseconds = retryDelay(for: attempt)
                    try await Task.sleep(nanoseconds: delayNanoseconds)
                    attempt += 1
                    continue
                } else {
                    throw error
                }
            }
        }
    }

    // MARK: - Private Methods

    /// URLRequest 생성 + Error Wrapping (SA-4)
    private func buildRequest(from target: some TargetType) throws -> URLRequest {
        // URL 구성
        let url = target.baseURL.appendingPathComponent(target.path)
        var request = URLRequest(url: url)
        request.httpMethod = target.method.rawValue

        // Headers 설정
        target.headers?.forEach { key, value in
            request.setValue(value, forHTTPHeaderField: key)
        }

        // RequestTask 적용 (EncodingError → NetworkError.encodingFailed 래핑)
        do {
            return try target.task.configureURLRequest(request)
        } catch {
            let failure = EncodingFailure(message: error.localizedDescription)
            throw NetworkError.encodingFailed(failure)
        }
    }

    /// Exponential backoff delay 계산 (2^attempt * 100ms)
    private func retryDelay(for attempt: Int) -> UInt64 {
        let milliseconds = UInt64(100 * (1 << attempt))  // 100 * 2^attempt
        return milliseconds * 1_000_000  // nanoseconds 변환
    }
}
