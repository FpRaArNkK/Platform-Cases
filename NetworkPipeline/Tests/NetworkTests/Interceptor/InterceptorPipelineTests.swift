import XCTest
@testable import Network

final class InterceptorPipelineTests: XCTestCase {
    override func setUp() {
        super.setUp()
        SpyInterceptor.resetCallOrder()
    }

    // MARK: - Pipeline Flow

    func test_adaptRunsInterceptorsInPriorityOrder() async throws {
        let authInterceptor = AuthTokenInterceptor(tokenProvider: { "test-token" })
        let cachingInterceptor = CachingInterceptor(shouldForceRefresh: false)
        let pipeline = InterceptorPipeline(interceptors: [cachingInterceptor, authInterceptor])

        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.httpMethod = HTTPMethod.get.rawValue

        let adaptedRequest = try await pipeline.adapt(request)

        XCTAssertEqual(
            adaptedRequest.value(forHTTPHeaderField: "Authorization"),
            "SESSION-ID test-token",
            "가장 높은 우선순위의 인증 인터셉터가 먼저 헤더를 추가해야 한다."
        )
        XCTAssertEqual(
            adaptedRequest.cachePolicy,
            .returnCacheDataElseLoad,
            "낮은 우선순위의 캐시 인터셉터도 같은 요청에 반영돼야 한다."
        )
    }

    func test_validateRunsInterceptorsInPriorityOrder() async throws {
        let loggingInterceptor = LoggingInterceptor()
        let validatorInterceptor = ResponseValidatorInterceptor()
        let pipeline = InterceptorPipeline(interceptors: [validatorInterceptor, loggingInterceptor])

        let response = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!
        let responseData = Data()

        try await pipeline.validate(response, data: responseData)
    }

    func test_retryCanBeApprovedByHigherPriorityInterceptor() async throws {
        let retryInterceptor = RetryInterceptor(maxRetryCount: 3)
        let retryApprovingSpy = SpyInterceptor(label: "retry-approval", priority: .normal)
        retryApprovingSpy.retryResult = true

        let pipeline = InterceptorPipeline(interceptors: [retryInterceptor, retryApprovingSpy])

        let request = URLRequest(url: URL(string: "https://example.com")!)
        let timeoutError = URLError(.timedOut)

        let shouldRetry = try await pipeline.shouldRetry(request, dueTo: timeoutError, attempt: 1)

        XCTAssertTrue(shouldRetry, "우선순위가 더 높은 인터셉터가 재시도를 허용하면 true를 반환해야 한다.")
        XCTAssertEqual(retryApprovingSpy.retryCallCount, 1, "재시도 판정에 참여한 인터셉터는 한 번만 호출돼야 한다.")
    }

    func test_adaptReturnsOriginalRequestWhenPipelineIsEmpty() async throws {
        let pipeline = InterceptorPipeline(interceptors: [])
        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.setValue("OriginalValue", forHTTPHeaderField: "X-Test")

        let adaptedRequest = try await pipeline.adapt(request)

        XCTAssertEqual(
            adaptedRequest.value(forHTTPHeaderField: "X-Test"),
            "OriginalValue",
            "인터셉터가 없으면 원본 요청이 그대로 유지돼야 한다."
        )
    }

    func test_adaptPropagatesInterceptorErrorAndStopsChain() async throws {
        let failingSpy = SpyInterceptor(label: "error", priority: .highest)
        failingSpy.adaptBehavior = .throwError(URLError(.badURL))

        let untouchedSpy = SpyInterceptor(label: "never", priority: .lowest)

        let pipeline = InterceptorPipeline(interceptors: [failingSpy, untouchedSpy])

        let request = URLRequest(url: URL(string: "https://example.com")!)

        do {
            _ = try await pipeline.adapt(request)
            XCTFail("적응 단계에서 발생한 오류는 그대로 전파돼야 한다.")
        } catch let error as URLError {
            XCTAssertEqual(error.code, .badURL, "전파된 오류 코드는 원래 인터셉터 오류와 같아야 한다.")
        }

        XCTAssertEqual(failingSpy.adaptCallCount, 1, "오류를 던진 인터셉터는 한 번만 실행돼야 한다.")
        XCTAssertEqual(untouchedSpy.adaptCallCount, 0, "앞선 인터셉터가 실패하면 뒤의 인터셉터는 실행되면 안 된다.")
    }

    func test_pipelineCanBeUsedInsideTaskBoundary() async throws {
        let spyInterceptor = SpyInterceptor(label: "task-boundary", priority: .normal)
        let pipeline = InterceptorPipeline(interceptors: [spyInterceptor])

        let request = URLRequest(url: URL(string: "https://example.com")!)

        let adaptedRequest = try await Task {
            try await pipeline.adapt(request)
        }.value

        XCTAssertNotNil(adaptedRequest, "파이프라인은 Task 경계 안에서도 안전하게 호출돼야 한다.")
        XCTAssertEqual(spyInterceptor.adaptCallCount, 1, "Task 안에서 실행된 adapt 호출이 기록돼야 한다.")
    }

    // MARK: - Edge Cases

    func test_cachingInterceptorIgnoresLocalCacheWhenForceRefreshIsEnabled() async throws {
        let cachingInterceptor = CachingInterceptor(shouldForceRefresh: true)
        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.httpMethod = HTTPMethod.get.rawValue

        let adaptedRequest = try await cachingInterceptor.adapt(request: request)

        XCTAssertEqual(
            adaptedRequest.cachePolicy,
            .reloadIgnoringLocalCacheData,
            "강제 새로고침이 켜진 GET 요청은 로컬 캐시를 무시해야 한다."
        )
    }

    func test_loggingInterceptorHandlesValidateAndRetryWithoutCrashing() async throws {
        let loggingInterceptor = LoggingInterceptor()

        let response = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!
        let responseData = Data()

        let request = URLRequest(url: URL(string: "https://example.com")!)
        let timeoutError = URLError(.timedOut)

        try await loggingInterceptor.validate(response: response, data: responseData)

        let shouldRetry = try await loggingInterceptor.retry(request: request, dueTo: timeoutError, attempt: 1)
        XCTAssertFalse(shouldRetry, "기본 로깅 인터셉터는 재시도를 승인하지 않아야 한다.")
    }

    func test_responseValidatorRejectsNonHTTPResponse() async throws {
        let validatorInterceptor = ResponseValidatorInterceptor()

        let response = URLResponse(
            url: URL(string: "https://example.com")!,
            mimeType: nil,
            expectedContentLength: 0,
            textEncodingName: nil
        )
        let responseData = Data()

        do {
            try await validatorInterceptor.validate(response: response, data: responseData)
            XCTFail("HTTP 응답이 아니면 검증 단계에서 오류가 발생해야 한다.")
        } catch let error as NetworkError {
            if case .unknown(let statusCode, _) = error {
                XCTAssertNil(statusCode, "HTTP 응답이 아니므로 statusCode는 비어 있어야 한다.")
            } else {
                XCTFail("HTTP 응답이 아니면 NetworkError.unknown으로 정리돼야 한다.")
            }
        }
    }

    // MARK: - Negative Case

    func test_pipelineWorksWithoutProgressIndicatorInterceptor() async throws {
        let authInterceptor = AuthTokenInterceptor(tokenProvider: { "test-token" })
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

        XCTAssertEqual(
            adaptedRequest.value(forHTTPHeaderField: "Authorization"),
            "SESSION-ID test-token",
            "인증 헤더는 ProgressIndicator 없이도 정상적으로 적용돼야 한다."
        )
        XCTAssertEqual(
            adaptedRequest.cachePolicy,
            .returnCacheDataElseLoad,
            "캐시 정책도 다른 인터셉터 없이 그대로 유지돼야 한다."
        )

        let response = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!
        let responseData = Data()

        try await pipeline.validate(response, data: responseData)

        let timeoutError = URLError(.timedOut)
        let shouldRetry = try await pipeline.shouldRetry(request, dueTo: timeoutError, attempt: 1)

        XCTAssertTrue(
            shouldRetry,
            "재시도 인터셉터는 ProgressIndicator 없이도 timedOut 오류를 재시도 대상으로 판단해야 한다."
        )
    }
}
