import XCTest
import Network

final class PublicFactoryTests: XCTestCase {

    override func setUp() {
        super.setUp()
        PublicFactoryURLProtocolStub.reset()
    }

    override func tearDown() {
        PublicFactoryURLProtocolStub.reset()
        super.tearDown()
    }

    private struct PublicFactoryTarget: TargetType {
        let baseURL: URL
        let path: String
        var method: HTTPMethod { .get }
        var task: RequestTask { .requestPlain }
        var headers: [String: String]? { nil }
    }

    private struct PublicFactoryResponse: Codable, Equatable {
        let id: Int
        let name: String
    }

    private static func makeStubbedSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [PublicFactoryURLProtocolStub.self]
        return URLSession(configuration: configuration)
    }

    // MARK: - Public Construction

    func test_factoryBuildsServiceUsingOnlyPublicAPI() {
        let factory = NetworkServiceFactory()
        let debugConfiguration = NetworkServiceFactory.Configuration.debug(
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

        let service: any NetworkServiceProtocol = factory.make(configuration: debugConfiguration)

        XCTAssertTrue(service is NetworkService)
    }

    // MARK: - Deterministic Request Path

    func test_factoryBuiltServiceExecutesDeterministicRequestUsingOnlyPublicAPI() async throws {
        let expectedURL = URL(string: "https://api.example.com/books")!
        let expectedResponse = PublicFactoryResponse(id: 7, name: "Network")
        let responseData = try XCTUnwrap(
            """
            {
              "id": 7,
              "name": "Network"
            }
            """.data(using: .utf8)
        )

        PublicFactoryURLProtocolStub.setRequestHandler { request in
            let response = HTTPURLResponse(
                url: expectedURL,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, responseData)
        }

        let factory = NetworkServiceFactory()
        let configuration = NetworkServiceFactory.Configuration.debug(
            auth: .none,
            caching: .disabled,
            retry: .disabled,
            responseValidation: .enabled,
            sessionProvider: { Self.makeStubbedSession() },
            decoderFactory: { JSONDecoder() }
        )
        let service = factory.make(configuration: configuration)
        let target = PublicFactoryTarget(
            baseURL: URL(string: "https://api.example.com")!,
            path: "/books"
        )

        let decodedResponse = try await service.request(target, as: PublicFactoryResponse.self)

        XCTAssertEqual(decodedResponse, expectedResponse)
        XCTAssertEqual(PublicFactoryURLProtocolStub.capturedRequest()?.url, expectedURL)
    }
}

private final class PublicFactoryURLProtocolStub: URLProtocol, @unchecked Sendable {
    private enum StubError: Error {
        case missingHandler
    }

    private static let lock = NSLock()
    private static var requestHandler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?
    private static var lastRequest: URLRequest?

    static func setRequestHandler(
        _ handler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)
    ) {
        lock.lock()
        defer { lock.unlock() }
        requestHandler = handler
        lastRequest = nil
    }

    static func reset() {
        lock.lock()
        defer { lock.unlock() }
        requestHandler = nil
        lastRequest = nil
    }

    static func capturedRequest() -> URLRequest? {
        lock.lock()
        defer { lock.unlock() }
        return lastRequest
    }

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        do {
            let (response, data) = try Self.consume(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    private static func consume(_ request: URLRequest) throws -> (HTTPURLResponse, Data) {
        lock.lock()
        defer { lock.unlock() }
        lastRequest = request
        guard let requestHandler else {
            throw StubError.missingHandler
        }
        return try requestHandler(request)
    }
}
