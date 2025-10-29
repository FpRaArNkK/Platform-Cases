import Foundation
import ObservabilityKit

/// TargetType 요청을 실행하고 응답을 디코딩하는 기본 서비스 구현체.
public final class NetworkService: NetworkServiceProtocol, Sendable {
    private let session: any URLSessionProtocol
    private let pipeline: InterceptorPipeline
    private let observability: Observability?
    private let decoderFactory: @Sendable () -> JSONDecoder

    /// 세션, 내부 파이프라인, 디코더 전략을 묶어 요청 경로를 조립한다.
    /// - Parameters:
    ///   - session: 실제 URLSession 또는 테스트용 세션 더블
    ///   - pipeline: 요청 전후 훅을 처리하는 내부 파이프라인
    ///   - observability: request lifecycle proof를 기록하는 optional owner-local emitter
    ///   - decoderFactory: 응답 디코딩에 사용할 JSONDecoder 생성기
    package init(
        session: any URLSessionProtocol = URLSession.shared,
        pipeline: InterceptorPipeline,
        observability: Observability? = nil,
        decoderFactory: @escaping @Sendable () -> JSONDecoder = { JSONDecoder(setting: .defaultSetting) }
    ) {
        self.session = session
        self.pipeline = pipeline
        self.observability = observability
        self.decoderFactory = decoderFactory
    }

    /// TargetType을 URLRequest로 바꿔 요청을 보내고, 성공 응답을 원하는 타입으로 디코딩한다.
    public func request<T: Decodable>(
        _ target: some TargetType,
        as type: T.Type
    ) async throws -> T {
        guard let observability else {
            return try await executeRequest(target, as: type)
        }

        let requestContext = ObservabilityContext(
            traceID: UUID().uuidString,
            spanID: UUID().uuidString
        )
        let startAttributes = requestLifecycleAttributes(for: target)

        await emitLifecycleEvent(
            using: observability,
            name: "network.request.start",
            attributes: startAttributes,
            context: requestContext
        )

        do {
            let decodedValue = try await executeRequest(target, as: type)
            var successAttributes = startAttributes
            successAttributes["result"] = .string("success")
            await emitLifecycleEvent(
                using: observability,
                name: "network.request.success",
                attributes: successAttributes,
                context: requestContext
            )
            return decodedValue
        } catch {
            await emitLifecycleEvent(
                using: observability,
                name: "network.request.failure",
                level: .error,
                attributes: failureLifecycleAttributes(for: target, error: error),
                context: requestContext
            )
            throw error
        }
    }

    private func executeRequest<T: Decodable>(
        _ target: some TargetType,
        as type: T.Type
    ) async throws -> T {
        let maximumRetryCount = pipeline.getMaxRetryCount() ?? 0
        var attempt = 0

        while true {
            try Task.checkCancellation()
            let request = try buildRequest(from: target)

            do {
                let adaptedRequest = try await pipeline.adapt(request)
                let (responseData, response) = try await session.data(for: adaptedRequest)
                try await pipeline.validate(response, data: responseData)

                do {
                    let decoder = decoderFactory()
                    let decodedValue = try decoder.decode(T.self, from: responseData)
                    return decodedValue
                } catch let decodingError as DecodingError {
                    throw NetworkError.decodingError(
                        message: decodingError.localizedDescription
                    )
                }

            } catch let urlError as URLError {
                let mappedError = NetworkError.from(urlError: urlError)
                try await retryIfNeededOrThrow(
                    request: request,
                    dueTo: mappedError,
                    attempt: &attempt,
                    maximumRetryCount: maximumRetryCount
                )
                continue
            } catch {
                try await retryIfNeededOrThrow(
                    request: request,
                    dueTo: error,
                    attempt: &attempt,
                    maximumRetryCount: maximumRetryCount
                )
                continue
            }
        }
    }

    // MARK: - Private Methods

    private func emitLifecycleEvent(
        using observability: Observability,
        name: String,
        level: ObservabilityEvent.Level = .info,
        attributes: [String: ObservabilityEvent.AttributeValue],
        context: ObservabilityContext
    ) async {
        _ = try? await observability.emit(
            ObservabilityEvent(
                name: name,
                subsystem: "com.platform.network",
                category: "NetworkService",
                level: level,
                attributes: attributes
            ),
            context: context
        )
    }

    private func requestLifecycleAttributes(
        for target: some TargetType
    ) -> [String: ObservabilityEvent.AttributeValue] {
        [
            "http.method": .string(target.method.rawValue),
            "url.host": .string(target.baseURL.host() ?? ""),
            "url.path_template": .string(target.path),
        ]
    }

    private func failureLifecycleAttributes(
        for target: some TargetType,
        error: Error
    ) -> [String: ObservabilityEvent.AttributeValue] {
        var attributes = requestLifecycleAttributes(for: target)
        attributes["error.kind"] = .string(observabilityErrorKind(for: error))

        if let errorCode = observabilityErrorCode(for: error) {
            attributes["error.code"] = .number(errorCode)
        }

        return attributes
    }

    private func observabilityErrorKind(for error: Error) -> String {
        guard let networkError = error as? NetworkError else {
            return "unknown"
        }

        switch networkError {
        case .clientError:
            return "client_error"
        case .badRequest:
            return "bad_request"
        case .unauthorized:
            return "unauthorized"
        case .forbidden:
            return "forbidden"
        case .notFound:
            return "not_found"
        case .conflict:
            return "conflict"
        case .serverError:
            return "server_error"
        case .timeout:
            return "timeout"
        case .noInternet:
            return "no_internet"
        case .decodingError:
            return "decoding_error"
        case .encodingFailed:
            return "encoding_failed"
        case .unknown:
            return "unknown"
        }
    }

    private func observabilityErrorCode(for error: Error) -> Double? {
        guard let networkError = error as? NetworkError else {
            return nil
        }

        switch networkError {
        case .clientError(let statusCode, _):
            return Double(statusCode)
        case .badRequest:
            return 400
        case .unauthorized:
            return 401
        case .forbidden:
            return 403
        case .notFound:
            return 404
        case .conflict:
            return 409
        case .serverError(let statusCode, _):
            return Double(statusCode)
        case .unknown(let statusCode, _):
            return statusCode.map(Double.init)
        case .timeout, .noInternet, .decodingError, .encodingFailed:
            return nil
        }
    }

    /// TargetType을 URLRequest로 만들고 인코딩 실패를 NetworkError로 통일한다.
    private func buildRequest(from target: some TargetType) throws -> URLRequest {
        let requestURL = target.baseURL.appendingPathComponent(target.path)
        var request = URLRequest(url: requestURL)
        request.httpMethod = target.method.rawValue

        target.headers?.forEach { key, value in
            request.setValue(value, forHTTPHeaderField: key)
        }

        do {
            return try target.task.configureURLRequest(request)
        } catch {
            let failure = EncodingFailure(message: error.localizedDescription)
            throw NetworkError.encodingFailed(failure)
        }
    }

    /// 재시도 회차에 따라 지수 백오프 지연을 계산한다.
    private func retryDelay(for attempt: Int) -> UInt64 {
        let milliseconds = UInt64(100 * (1 << attempt))
        return milliseconds * 1_000_000
    }

    /// 재시도 가능 여부와 상한을 한 곳에서 처리한다.
    private func retryIfNeededOrThrow(
        request: URLRequest,
        dueTo error: Error,
        attempt: inout Int,
        maximumRetryCount: Int
    ) async throws {
        if attempt >= maximumRetryCount {
            throw error
        }

        let shouldRetry = try await pipeline.shouldRetry(request, dueTo: error, attempt: attempt)
        if shouldRetry {
            let delayNanoseconds = retryDelay(for: attempt)
            try await Task.sleep(nanoseconds: delayNanoseconds)
            attempt += 1
        } else {
            throw error
        }
    }
}
