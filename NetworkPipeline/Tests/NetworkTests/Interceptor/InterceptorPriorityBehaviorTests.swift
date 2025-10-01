import XCTest
@testable import Network

final class InterceptorPriorityBehaviorTests: XCTestCase {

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

    // MARK: - Priority Policy

    func test_authInterceptorRunsBeforeLoggingInterceptor() async throws {
        let authInterceptor = AuthTokenInterceptor(tokenProvider: { "priority-check-token" })
        let loggingInterceptor = LoggingInterceptor()

        XCTAssertEqual(authInterceptor.priority, .highest)
        XCTAssertEqual(loggingInterceptor.priority, .high)
        XCTAssertTrue(
            authInterceptor.priority < loggingInterceptor.priority,
            "인증 인터셉터는 로깅 인터셉터보다 먼저 실행돼야 한다."
        )

        let pipeline = InterceptorPipeline(interceptors: [loggingInterceptor, authInterceptor])
        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.httpMethod = HTTPMethod.get.rawValue

        let adaptedRequest = try await pipeline.adapt(request)
        XCTAssertEqual(adaptedRequest.value(forHTTPHeaderField: "Authorization"), "SESSION-ID priority-check-token")
    }

    // MARK: - Logger Metadata

    func test_loggingInterceptorDeclaresExpectedLoggerMetadata() throws {
        let fileURL = sourceFileURL(relativeToSources: "Interceptor/Implements/LoggingInterceptor.swift")
        let sourceText = try String(contentsOf: fileURL, encoding: .utf8)

        XCTAssertTrue(sourceText.contains("Logger("))
        XCTAssertTrue(sourceText.contains("subsystem: \"com.platform.network\""))
        XCTAssertTrue(sourceText.contains("category: \"LoggingInterceptor\""))
        XCTAssertFalse(sourceText.contains("private let logger = Logger()"))
    }

    // MARK: - Negative Case

    func test_pipelineBehaviorRemainsStableAfterPriorityAdjustment() async throws {
        let authInterceptor = AuthTokenInterceptor(tokenProvider: { "stable-token" })
        let loggingInterceptor = LoggingInterceptor()
        let validatorInterceptor = ResponseValidatorInterceptor()
        let cachingInterceptor = CachingInterceptor(shouldForceRefresh: false)
        let retryInterceptor = RetryInterceptor(maxRetryCount: 3)

        let pipeline = InterceptorPipeline(
            interceptors: [
                authInterceptor,
                loggingInterceptor,
                validatorInterceptor,
                cachingInterceptor,
                retryInterceptor
            ]
        )
        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.httpMethod = HTTPMethod.get.rawValue

        let adaptedRequest = try await pipeline.adapt(request)
        XCTAssertEqual(adaptedRequest.value(forHTTPHeaderField: "Authorization"), "SESSION-ID stable-token")
        XCTAssertEqual(adaptedRequest.cachePolicy, .returnCacheDataElseLoad)

        let response = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!
        try await pipeline.validate(response, data: Data())
    }
}
