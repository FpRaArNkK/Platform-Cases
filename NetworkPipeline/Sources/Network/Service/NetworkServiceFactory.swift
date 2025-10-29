import Foundation
import ObservabilityKit

/// 외부 모듈에서 NetworkService를 생성하기 위한 Factory.
///
/// - Note:
///   - `Interceptor`/`InterceptorPipeline`/`URLSessionProtocol`은 `package` 경계를 유지한다.
///   - 외부 모듈은 `Configuration`으로만 네트워크 환경(로깅/인증/리트라이/캐싱/검증/디코더)을 조합한다.
public struct NetworkServiceFactory: Sendable {

    public init() {}

    /// Configuration 기반으로 `any NetworkServiceProtocol`을 생성한다.
    ///
    /// - Important: public signature에 `package` 타입이 누출되면 안 된다.
    public func make(configuration: Configuration = .init()) -> any NetworkServiceProtocol {
        let interceptors = buildInterceptors(configuration: configuration)
        let pipeline = InterceptorPipeline(interceptors: interceptors)
        return NetworkService(
            session: configuration.sessionProvider(),
            pipeline: pipeline,
            observability: configuration.observability,
            decoderFactory: configuration.decoderFactory
        )
    }
}

public extension NetworkServiceFactory {

    // MARK: - Configuration

    struct Configuration: Sendable {
        public var auth: Auth
        public var logging: Logging
        public var caching: Caching
        public var retry: Retry
        public var responseValidation: ResponseValidation
        public var observability: Observability?
        public var sessionProvider: @Sendable () -> URLSession
        public var decoderFactory: @Sendable () -> JSONDecoder

        public init(
            auth: Auth = .none,
            logging: Logging = .disabled,
            caching: Caching = .disabled,
            retry: Retry = .disabled,
            responseValidation: ResponseValidation = .enabled,
            observability: Observability? = nil,
            sessionProvider: @escaping @Sendable () -> URLSession = { URLSession.shared },
            decoderFactory: @escaping @Sendable () -> JSONDecoder = {
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .iso8601
                decoder.keyDecodingStrategy = .convertFromSnakeCase
                return decoder
            }
        ) {
            self.auth = auth
            self.logging = logging
            self.caching = caching
            self.retry = retry
            self.responseValidation = responseValidation
            self.observability = observability
            self.sessionProvider = sessionProvider
            self.decoderFactory = decoderFactory
        }

        public static func debug(
            auth: Auth = .none,
            caching: Caching = .disabled,
            retry: Retry = .enabled(maxRetryCount: 3),
            responseValidation: ResponseValidation = .enabled,
            observability: Observability? = nil,
            sessionProvider: @escaping @Sendable () -> URLSession = { URLSession.shared },
            decoderFactory: @escaping @Sendable () -> JSONDecoder = {
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .iso8601
                decoder.keyDecodingStrategy = .convertFromSnakeCase
                return decoder
            }
        ) -> Configuration {
            Configuration(
                auth: auth,
                logging: .enabled,
                caching: caching,
                retry: retry,
                responseValidation: responseValidation,
                observability: observability,
                sessionProvider: sessionProvider,
                decoderFactory: decoderFactory
            )
        }

        public static func production(
            auth: Auth = .none,
            caching: Caching = .disabled,
            retry: Retry = .enabled(maxRetryCount: 3),
            responseValidation: ResponseValidation = .enabled,
            observability: Observability? = nil,
            sessionProvider: @escaping @Sendable () -> URLSession = { URLSession.shared },
            decoderFactory: @escaping @Sendable () -> JSONDecoder = {
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .iso8601
                decoder.keyDecodingStrategy = .convertFromSnakeCase
                return decoder
            }
        ) -> Configuration {
            Configuration(
                auth: auth,
                logging: .disabled,
                caching: caching,
                retry: retry,
                responseValidation: responseValidation,
                observability: observability,
                sessionProvider: sessionProvider,
                decoderFactory: decoderFactory
            )
        }
    }

    enum Auth: Sendable {
        case none
        case header(field: String, scheme: String, tokenProvider: @Sendable () async throws -> String?)

        public static func sessionID(
            tokenProvider: @escaping @Sendable () async throws -> String?
        ) -> Auth {
            .header(field: "Authorization", scheme: "SESSION-ID", tokenProvider: tokenProvider)
        }
    }

    enum Logging: Sendable {
        case disabled
        case enabled
    }

    enum Caching: Sendable {
        case disabled
        case enabled(shouldForceRefresh: Bool)

        public static func enabled() -> Caching {
            .enabled(shouldForceRefresh: false)
        }
    }

    enum Retry: Sendable {
        case disabled
        case enabled(maxRetryCount: Int)
    }

    enum ResponseValidation: Sendable {
        case disabled
        case enabled
    }
}

// MARK: - Private Helpers

private extension NetworkServiceFactory {
    func buildInterceptors(configuration: Configuration) -> [any Interceptor] {
        var interceptors: [any Interceptor] = []

        switch configuration.auth {
        case .none:
            break
        case let .header(field, scheme, tokenProvider):
            interceptors.append(
                AuthTokenInterceptor(
                    headerField: field,
                    scheme: scheme,
                    tokenProvider: tokenProvider
                )
            )
        }

        if configuration.logging == .enabled {
            interceptors.append(LoggingInterceptor())
        }

        if configuration.responseValidation == .enabled {
            interceptors.append(ResponseValidatorInterceptor())
        }

        switch configuration.caching {
        case .disabled:
            break
        case let .enabled(shouldForceRefresh):
            interceptors.append(CachingInterceptor(shouldForceRefresh: shouldForceRefresh))
        }

        switch configuration.retry {
        case .disabled:
            break
        case let .enabled(maxRetryCount):
            interceptors.append(RetryInterceptor(maxRetryCount: maxRetryCount))
        }

        return interceptors
    }
}
