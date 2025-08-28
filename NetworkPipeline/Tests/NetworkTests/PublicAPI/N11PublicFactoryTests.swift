import XCTest
import Network

final class N11PublicFactoryTests: XCTestCase {

    // MARK: - N11-PUB-001: public-only import으로 Service 생성 가능

    func test_N11_PUB_001_factoryBuildsService_withoutTestableImport() {
        // Given: public factory + debug configuration
        let factory = NetworkServiceFactory()
        let config = NetworkServiceFactory.Configuration.debug(
            auth: .sessionID(tokenProvider: { "token" }),
            caching: .enabled(shouldForceRefresh: true),
            retry: .enabled(maxRetryCount: 2),
            responseValidation: .enabled,
            decoderFactory: {
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .iso8601
                decoder.keyDecodingStrategy = .convertFromSnakeCase
                return decoder
            }
        )

        // When: build service via public-only API
        let service: any NetworkServiceProtocol = factory.make(configuration: config)

        // Then: concrete type is NetworkService (생성 경로 존재 자체가 핵심)
        XCTAssertTrue(service is NetworkService)
    }
}
