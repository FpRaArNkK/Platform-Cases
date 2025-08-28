import XCTest
@testable import Network

final class N10PolicyTests: XCTestCase {

    // MARK: - Helpers

    private func sourceFileURL(relativeToSources path: String) -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // Interceptor/
            .deletingLastPathComponent()   // NetworkTests/
            .deletingLastPathComponent()   // Tests/
            .deletingLastPathComponent()   // NetworkPipeline/
            .appendingPathComponent("Sources/Network")
            .appendingPathComponent(path)
    }

    // MARK: - N10-PP-001: SA-18

    func test_N10_PP_001_authPriority_isHigherThanLoggingPriority() async throws {
        let auth = AuthTokenInterceptor(tokenProvider: { "token-n10" })
        let logging = LoggingInterceptor()

        XCTAssertEqual(auth.priority, .highest)
        XCTAssertEqual(logging.priority, .high)
        XCTAssertTrue(auth.priority < logging.priority, "[N10-PP-001] Auth는 Logging보다 먼저 실행되어야 함")

        let pipeline = InterceptorPipeline(interceptors: [logging, auth])
        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.httpMethod = HTTPMethod.get.rawValue

        let adapted = try await pipeline.adapt(request)
        XCTAssertEqual(adapted.value(forHTTPHeaderField: "Authorization"), "SESSION-ID token-n10")
    }

    // MARK: - N10-PP-002: SA-19

    func test_N10_PP_002_loggingInterceptor_declaresLoggerSubsystemAndCategory() throws {
        let fileURL = sourceFileURL(relativeToSources: "Interceptor/Implements/LoggingInterceptor.swift")
        let source = try String(contentsOf: fileURL, encoding: .utf8)

        XCTAssertTrue(source.contains("Logger("))
        XCTAssertTrue(source.contains("subsystem: \"com.platform.network\""))
        XCTAssertTrue(source.contains("category: \"LoggingInterceptor\""))
        XCTAssertFalse(source.contains("private let logger = Logger()"))
    }

    // MARK: - N10-PP-NEG-001: SA-18 Negative

    func test_N10_PP_NEG_001_pipelineBehavior_isUnchangedAfterPriorityAdjustment() async throws {
        let auth = AuthTokenInterceptor(tokenProvider: { "stable-token" })
        let logging = LoggingInterceptor()
        let validator = ResponseValidatorInterceptor()
        let caching = CachingInterceptor(shouldForceRefresh: false)
        let retry = RetryInterceptor(maxRetryCount: 3)

        let pipeline = InterceptorPipeline(interceptors: [auth, logging, validator, caching, retry])
        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.httpMethod = HTTPMethod.get.rawValue

        let adapted = try await pipeline.adapt(request)
        XCTAssertEqual(adapted.value(forHTTPHeaderField: "Authorization"), "SESSION-ID stable-token")
        XCTAssertEqual(adapted.cachePolicy, .returnCacheDataElseLoad)

        let response = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!
        try await pipeline.validate(response, data: Data())
    }
}
