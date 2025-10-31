import XCTest
@testable import Network

final class InterceptorBehaviorTests: XCTestCase {

    // MARK: - Default Behavior

    func test_defaultInterceptorImplementationPassesThroughRequest() async throws {
        struct StubInterceptor: Interceptor {}
        let interceptor = StubInterceptor()

        let url = URL(string: "https://example.com")!
        let request = URLRequest(url: url)

        let adaptedRequest = try await interceptor.adapt(request: request)
        XCTAssertEqual(adaptedRequest.url, request.url)

        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        try await interceptor.validate(response: response, data: Data())

        let shouldRetry = try await interceptor.retry(request: request, dueTo: URLError(.timedOut), attempt: 0)
        XCTAssertFalse(shouldRetry)

        XCTAssertEqual(interceptor.priority, .normal)
        XCTAssertNil(interceptor.maxRetryCount)
    }

    // MARK: - Priority

    func test_priorityValuesStayInExpectedOrder() {
        XCTAssertTrue(InterceptorPriority.highest < .high)
        XCTAssertTrue(InterceptorPriority.high < .normal)
        XCTAssertTrue(InterceptorPriority.normal < .low)
        XCTAssertTrue(InterceptorPriority.low < .lowest)

        XCTAssertEqual(InterceptorPriority.highest.rawValue, 1)
        XCTAssertEqual(InterceptorPriority.lowest.rawValue, 5)
    }

    // MARK: - Auth Token

    func test_authTokenInterceptorAddsAuthorizationHeader() async throws {
        let interceptor = AuthTokenInterceptor(tokenProvider: { "test-token-123" })
        let request = URLRequest(url: URL(string: "https://example.com")!)

        let adaptedRequest = try await interceptor.adapt(request: request)
        XCTAssertEqual(adaptedRequest.value(forHTTPHeaderField: "Authorization"), "SESSION-ID test-token-123")
    }

    func test_authTokenInterceptorSkipsHeaderWhenTokenIsMissing() async throws {
        let interceptor = AuthTokenInterceptor(tokenProvider: { nil })
        let request = URLRequest(url: URL(string: "https://example.com")!)

        let adaptedRequest = try await interceptor.adapt(request: request)
        XCTAssertNil(adaptedRequest.value(forHTTPHeaderField: "Authorization"))
    }

    // MARK: - Logging

    func test_loggingInterceptorReturnsOriginalRequestWithoutCrashing() async throws {
        let interceptor = LoggingInterceptor()
        let request = URLRequest(url: URL(string: "https://example.com")!)

        let adaptedRequest = try await interceptor.adapt(request: request)
        XCTAssertEqual(adaptedRequest.url, request.url)
    }

    // MARK: - Response Validation

    func test_responseValidatorAllows200Responses() async throws {
        let interceptor = ResponseValidatorInterceptor()
        let url = URL(string: "https://example.com")!
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!

        try await interceptor.validate(response: response, data: Data())
    }

    func test_responseValidatorMaps401ToUnauthorized() async throws {
        let interceptor = ResponseValidatorInterceptor()
        let url = URL(string: "https://example.com")!
        let response = HTTPURLResponse(url: url, statusCode: 401, httpVersion: nil, headerFields: nil)!
        let body = try JSONEncoder().encode(["message": "Invalid token"])

        do {
            try await interceptor.validate(response: response, data: body)
            XCTFail("401 응답은 unauthorized 오류를 던져야 한다.")
        } catch let error as NetworkError {
            if case .unauthorized(let message) = error {
                XCTAssertEqual(message, "Invalid token")
            } else {
                XCTFail("401 응답은 unauthorized case로 매핑돼야 한다: \(error)")
            }
        }
    }

    func test_responseValidatorFallsBackToNestedErrorDetail() async throws {
        let interceptor = ResponseValidatorInterceptor()
        let url = URL(string: "https://example.com")!
        let response = HTTPURLResponse(url: url, statusCode: 403, httpVersion: nil, headerFields: nil)!
        let body = Data(#"{"error":{"code":"FORBIDDEN","detail":"Access denied"}}"#.utf8)

        do {
            try await interceptor.validate(response: response, data: body)
            XCTFail("403 응답은 forbidden 오류를 던져야 한다.")
        } catch let error as NetworkError {
            if case .forbidden(let message) = error {
                XCTAssertEqual(message, "Access denied")
            } else {
                XCTFail("403 응답은 forbidden case로 매핑돼야 한다: \(error)")
            }
        }
    }

    func test_responseValidatorFallsBackToRawBodyForMalformedJSON() async throws {
        let interceptor = ResponseValidatorInterceptor()
        let url = URL(string: "https://example.com")!
        let response = HTTPURLResponse(url: url, statusCode: 500, httpVersion: nil, headerFields: nil)!
        let body = Data("temporary outage".utf8)

        do {
            try await interceptor.validate(response: response, data: body)
            XCTFail("500 응답은 serverError를 던져야 한다.")
        } catch let error as NetworkError {
            if case .serverError(let statusCode, let message) = error {
                XCTAssertEqual(statusCode, 500)
                XCTAssertEqual(message, "temporary outage")
            } else {
                XCTFail("500 응답은 serverError case로 매핑돼야 한다: \(error)")
            }
        }
    }

    func test_responseValidatorUsesDeterministicFallbackWhenBodyIsEmpty() async throws {
        let interceptor = ResponseValidatorInterceptor()
        let url = URL(string: "https://example.com")!
        let response = HTTPURLResponse(url: url, statusCode: 422, httpVersion: nil, headerFields: nil)!

        do {
            try await interceptor.validate(response: response, data: Data())
            XCTFail("422 응답은 clientError를 던져야 한다.")
        } catch let error as NetworkError {
            if case .clientError(let statusCode, let message) = error {
                XCTAssertEqual(statusCode, 422)
                XCTAssertEqual(message, "HTTP 422 Error")
            } else {
                XCTFail("422 응답은 clientError case로 매핑돼야 한다: \(error)")
            }
        }
    }

    // MARK: - Caching

    func test_cachingInterceptorOnlyChangesGetRequests() async throws {
        let interceptor = CachingInterceptor(shouldForceRefresh: false)

        var getRequest = URLRequest(url: URL(string: "https://example.com")!)
        getRequest.httpMethod = "GET"
        let adaptedGetRequest = try await interceptor.adapt(request: getRequest)
        XCTAssertEqual(adaptedGetRequest.cachePolicy, .returnCacheDataElseLoad)

        var postRequest = URLRequest(url: URL(string: "https://example.com")!)
        postRequest.httpMethod = "POST"
        let adaptedPostRequest = try await interceptor.adapt(request: postRequest)
        XCTAssertNotEqual(adaptedPostRequest.cachePolicy, .returnCacheDataElseLoad)
    }

    // MARK: - Retry

    func test_retryInterceptorRetriesTimeoutButNotUnknownErrors() async throws {
        let interceptor = RetryInterceptor(maxRetryCount: 3)
        let request = URLRequest(url: URL(string: "https://example.com")!)

        let shouldRetryTimeout = try await interceptor.retry(
            request: request, dueTo: URLError(.timedOut), attempt: 0
        )
        XCTAssertTrue(shouldRetryTimeout)

        let shouldRetryUnknown = try await interceptor.retry(
            request: request, dueTo: NSError(domain: "test", code: -1), attempt: 0
        )
        XCTAssertFalse(shouldRetryUnknown)
    }

    // MARK: - Deduplication

    func test_pipelineDeduplicatesSameInterceptorType() async throws {
        let firstAuthInterceptor = AuthTokenInterceptor(tokenProvider: { "token-A" })
        let secondAuthInterceptor = AuthTokenInterceptor(tokenProvider: { "token-B" })
        let firstLoggingInterceptor = LoggingInterceptor()
        let secondLoggingInterceptor = LoggingInterceptor()

        let pipeline = InterceptorPipeline(
            interceptors: [
                firstAuthInterceptor,
                secondAuthInterceptor,
                firstLoggingInterceptor,
                secondLoggingInterceptor
            ]
        )
        let request = URLRequest(url: URL(string: "https://example.com")!)
        let adaptedRequest = try await pipeline.adapt(request)

        XCTAssertEqual(adaptedRequest.value(forHTTPHeaderField: "Authorization"), "SESSION-ID token-A")
    }

    func test_pipelineKeepsDifferentInterceptorTypes() {
        let authInterceptor = AuthTokenInterceptor(tokenProvider: { "token" })
        let retryInterceptor = RetryInterceptor(maxRetryCount: 3)
        let cachingInterceptor = CachingInterceptor(shouldForceRefresh: false)

        let pipeline = InterceptorPipeline(interceptors: [authInterceptor, retryInterceptor, cachingInterceptor])
        XCTAssertEqual(pipeline.getMaxRetryCount(), 3)
    }

    func test_pipelineKeepsFirstInstanceWhenTypesRepeat() async throws {
        let authFirst = AuthTokenInterceptor(tokenProvider: { "FIRST" })
        let loggingInterceptor = LoggingInterceptor()
        let authSecond = AuthTokenInterceptor(tokenProvider: { "SECOND" })

        let pipeline = InterceptorPipeline(interceptors: [authFirst, loggingInterceptor, authSecond])
        let request = URLRequest(url: URL(string: "https://example.com")!)
        let adaptedRequest = try await pipeline.adapt(request)

        XCTAssertEqual(adaptedRequest.value(forHTTPHeaderField: "Authorization"), "SESSION-ID FIRST")
    }

    // MARK: - Negative Case

    func test_networkSourcesDoNotContainProgressIndicatorArtifacts() throws {
        let interceptorSourcesDirectory = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // Interceptor/
            .deletingLastPathComponent() // NetworkTests/
            .deletingLastPathComponent() // Tests/
            .appendingPathComponent("Sources/Network/Interceptor/Implements")

        if FileManager.default.fileExists(atPath: interceptorSourcesDirectory.path) {
            let sourceFiles = try FileManager.default.contentsOfDirectory(atPath: interceptorSourcesDirectory.path)
            let progressFiles = sourceFiles.filter { $0.lowercased().contains("progress") }
            XCTAssertTrue(progressFiles.isEmpty, "ProgressIndicator 관련 파일이 존재합니다: \(progressFiles)")
        }

        let networkSourceDirectory = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/Network")

        if FileManager.default.fileExists(atPath: networkSourceDirectory.path) {
            let sourceFiles = (FileManager.default.enumerator(atPath: networkSourceDirectory.path)?
                .compactMap { $0 as? String }) ?? []
            for sourceFile in sourceFiles {
                guard sourceFile.hasSuffix(".swift") else { continue }
                let filePath = networkSourceDirectory.appendingPathComponent(sourceFile)
                let sourceText = try String(contentsOf: filePath, encoding: .utf8)
                XCTAssertFalse(
                    sourceText.contains("NotificationCenter.default.post"),
                    "NotificationCenter.default.post 호출이 \(sourceFile)에서 발견됐습니다."
                )
            }
        }
    }
}
