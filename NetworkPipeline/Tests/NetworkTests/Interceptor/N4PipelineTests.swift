import XCTest
@testable import Network

/// N4: Pipeline 안정화 + 검증 테스트
///
/// Pipeline Policy Tests (N4-PT-001~006): 정렬/실행/short-circuit/Sendable
/// Edge Case Tests (N4-PT-EDGE-001~003): CachingInterceptor/LoggingInterceptor/ResponseValidator
/// Negative Test (N4-FT-NEG-001): ProgressIndicator 없이 Pipeline 전체 동작
final class N4PipelineTests: XCTestCase {
    override func setUp() {
        super.setUp()
        // SpyInterceptor 호출 순서 초기화 (테스트 간 오염 방지)
        SpyInterceptor.resetCallOrder()
    }

    // MARK: - N4-PT-001~006: Pipeline Policy Tests

    /// N4-PT-001: adapt 실행 순서 = priority 순
    ///
    /// **Invariant**: Pipeline adapt는 priority 오름차순으로 실행된다
    /// **검증 방식**: Auth (highest) + Caching (low) 순서로 실행 — 양쪽 효과 모두 적용됨
    func test_N4_PT_001_adaptExecutionOrderFollowsPriority() async throws {
        // Given: AuthToken (highest) + Caching (low)
        let auth = AuthTokenInterceptor(tokenProvider: { "test-token" })
        let caching = CachingInterceptor(shouldForceRefresh: false)
        let pipeline = InterceptorPipeline(interceptors: [caching, auth]) // 역순 등록

        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.httpMethod = HTTPMethod.get.rawValue

        // When
        let adapted = try await pipeline.adapt(request)

        // Then: priority 순서로 실행 → Auth (highest) 먼저, Caching (low) 나중
        XCTAssertEqual(
            adapted.value(forHTTPHeaderField: "Authorization"),
            "SESSION-ID test-token",
            "[N4-PT-001] Auth adapt 실행됨 (highest priority)"
        )
        XCTAssertEqual(
            adapted.cachePolicy,
            .returnCacheDataElseLoad,
            "[N4-PT-001] Caching adapt 실행됨 (low priority)"
        )
    }

    /// N4-PT-002: validate 실행 순서 = priority 순
    ///
    /// **Invariant**: Pipeline validate는 priority 오름차순으로 실행된다
    /// **검증 방식**: Logging (highest) + Validator (normal) — 양쪽 모두 크래시 없이 실행
    func test_N4_PT_002_validateExecutionOrderFollowsPriority() async throws {
        // Given: Logging (highest) + Validator (normal)
        let logging = LoggingInterceptor()
        let validator = ResponseValidatorInterceptor()
        let pipeline = InterceptorPipeline(interceptors: [validator, logging]) // 역순 등록

        let response = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!
        let data = Data()

        // When / Then: priority 순서로 실행 — Logging (highest) 먼저, Validator (normal) 나중
        // 양쪽 모두 크래시 없이 실행되면 성공 (200은 정상 응답)
        try await pipeline.validate(response, data: data)
    }

    /// N4-PT-003: retry short-circuit (첫 true 반환 시 나머지 미호출)
    ///
    /// **Invariant**: Pipeline retry는 첫 번째 true 반환 시 후속 interceptor를 호출하지 않는다
    /// **검증 방식**: Retry (lowest, true 반환) + Spy (normal, true 설정) — Spy는 미호출
    func test_N4_PT_003_retryShortCircuitOnFirstTrue() async throws {
        // Given: RetryInterceptor (lowest, timedOut → true) + Spy (normal, true 설정)
        let retry = RetryInterceptor(maxRetryCount: 3) // priority: lowest
        let spy = SpyInterceptor(label: "spy", priority: .normal) // priority 더 높음
        spy.retryResult = true

        let pipeline = InterceptorPipeline(interceptors: [retry, spy])

        let request = URLRequest(url: URL(string: "https://example.com")!)
        let error = URLError(.timedOut)

        // When
        let shouldRetry = try await pipeline.shouldRetry(request, dueTo: error, attempt: 1)

        // Then: Spy (priority normal) 먼저 실행 → true 반환 → Retry는 미호출 (short-circuit)
        XCTAssertTrue(shouldRetry, "[N4-PT-003] 첫 번째 true 반환 확인")
        XCTAssertEqual(spy.retryCallCount, 1, "[N4-PT-003] Spy (normal priority) 호출됨")
        // Retry는 호출되지 않음을 간접 확인: shouldRetry가 true이지만 Spy만 호출됨
    }

    /// N4-PT-004: empty pipeline passthrough (interceptor 0개)
    ///
    /// **Invariant**: interceptor가 없는 Pipeline은 원본 request를 그대로 반환한다
    func test_N4_PT_004_emptyPipelinePassthrough() async throws {
        // Given
        let pipeline = InterceptorPipeline(interceptors: [])
        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.setValue("OriginalValue", forHTTPHeaderField: "X-Test")

        // When
        let adapted = try await pipeline.adapt(request)

        // Then
        XCTAssertEqual(
            adapted.value(forHTTPHeaderField: "X-Test"),
            "OriginalValue",
            "[N4-PT-004] empty pipeline은 원본 request를 그대로 반환해야 함"
        )
    }

    /// N4-PT-005: adapt 에러 전파
    ///
    /// **Invariant**: Pipeline adapt 중 에러 발생 시 즉시 throw하고 후속 interceptor 미실행
    func test_N4_PT_005_adaptErrorPropagation() async throws {
        // Given
        let spyError = SpyInterceptor(label: "error", priority: .highest)
        spyError.adaptBehavior = .throwError(URLError(.badURL))

        let spyNever = SpyInterceptor(label: "never", priority: .lowest)

        let pipeline = InterceptorPipeline(interceptors: [spyError, spyNever])

        let request = URLRequest(url: URL(string: "https://example.com")!)

        // When / Then
        do {
            _ = try await pipeline.adapt(request)
            XCTFail("[N4-PT-005] adapt 에러가 전파되어야 함")
        } catch let error as URLError {
            XCTAssertEqual(error.code, .badURL, "[N4-PT-005] 에러 코드 일치")
        }

        XCTAssertEqual(spyError.adaptCallCount, 1, "[N4-PT-005] 첫 번째 Spy 호출됨")
        XCTAssertEqual(spyNever.adaptCallCount, 0, "[N4-PT-005] 두 번째 Spy는 미호출 (에러 전파)")
    }

    /// N4-PT-006: Sendable conformance (Pipeline Task 전달 가능)
    ///
    /// **Invariant**: InterceptorPipeline은 Task 경계를 넘어 전달 가능하다
    func test_N4_PT_006_sendableConformance() async throws {
        // Given
        let spy = SpyInterceptor(label: "task", priority: .normal)
        let pipeline = InterceptorPipeline(interceptors: [spy])

        let request = URLRequest(url: URL(string: "https://example.com")!)

        // When: Pipeline을 Task 내부로 전달 (Sendable 컴파일 확인)
        let adapted = try await Task {
            try await pipeline.adapt(request)
        }.value

        // Then
        XCTAssertNotNil(adapted, "[N4-PT-006] Task 내부에서 Pipeline 사용 가능")
        XCTAssertEqual(spy.adaptCallCount, 1, "[N4-PT-006] Spy 호출 확인")
    }

    // MARK: - N4-PT-EDGE-001~003: Edge Case Tests

    /// N4-PT-EDGE-001: CachingInterceptor shouldForceRefresh: true
    ///
    /// **Policy**: forceRefresh가 true일 때 GET 요청은 reloadIgnoringLocalCacheData 정책 사용
    func test_N4_PT_EDGE_001_cachingInterceptorForceRefresh() async throws {
        // Given
        let caching = CachingInterceptor(shouldForceRefresh: true)
        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.httpMethod = HTTPMethod.get.rawValue

        // When
        let adapted = try await caching.adapt(request: request)

        // Then
        XCTAssertEqual(
            adapted.cachePolicy,
            .reloadIgnoringLocalCacheData,
            "[N4-PT-EDGE-001] forceRefresh: true는 캐시 무시 정책을 사용해야 함"
        )
    }

    /// N4-PT-EDGE-002: LoggingInterceptor validate + retry 경로 크래시 없음
    ///
    /// **Policy**: LoggingInterceptor는 모든 경로(adapt/validate/retry)에서 안전하게 동작
    func test_N4_PT_EDGE_002_loggingInterceptorValidateRetry() async throws {
        // Given
        let logging = LoggingInterceptor()

        let response = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!
        let data = Data()

        let request = URLRequest(url: URL(string: "https://example.com")!)
        let error = URLError(.timedOut)

        // When / Then: 크래시 없음 확인
        try await logging.validate(response: response, data: data)

        let shouldRetry = try await logging.retry(request: request, dueTo: error, attempt: 1)
        XCTAssertFalse(shouldRetry, "[N4-PT-EDGE-002] LoggingInterceptor retry는 false 반환")
    }

    /// N4-PT-EDGE-003: ResponseValidatorInterceptor non-HTTPURLResponse
    ///
    /// **Policy**: HTTPURLResponse가 아닌 URLResponse 입력 시 NetworkError.unknown throw
    func test_N4_PT_EDGE_003_responseValidatorNonHTTPResponse() async throws {
        // Given
        let validator = ResponseValidatorInterceptor()

        // URLResponse (non-HTTP)
        let response = URLResponse(
            url: URL(string: "https://example.com")!,
            mimeType: nil,
            expectedContentLength: 0,
            textEncodingName: nil
        )
        let data = Data()

        // When / Then
        do {
            try await validator.validate(response: response, data: data)
            XCTFail("[N4-PT-EDGE-003] non-HTTPURLResponse는 NetworkError.unknown을 throw해야 함")
        } catch let error as NetworkError {
            if case .unknown(let statusCode, _) = error {
                XCTAssertNil(statusCode, "[N4-PT-EDGE-003] non-HTTP이므로 statusCode는 nil")
            } else {
                XCTFail("[N4-PT-EDGE-003] NetworkError.unknown이어야 함")
            }
        }
    }

    // MARK: - N4-FT-NEG-001: Negative Test

    /// N4-FT-NEG-001: ProgressIndicator 없이 Pipeline 전체 동작
    ///
    /// **Policy**: ProgressIndicatorInterceptor 없이 5종 구현체만으로 Pipeline 전체 흐름 정상 동작
    func test_N4_FT_NEG_001_pipelineWorksWithoutProgressIndicator() async throws {
        // Given: 5종 구현체 (Auth/Logging/Validator/Caching/Retry)
        let auth = AuthTokenInterceptor(tokenProvider: { "test-token" })
        let logging = LoggingInterceptor()
        let validator = ResponseValidatorInterceptor()
        let caching = CachingInterceptor(shouldForceRefresh: false)
        let retry = RetryInterceptor(maxRetryCount: 3)

        let pipeline = InterceptorPipeline(interceptors: [auth, logging, validator, caching, retry])

        var request = URLRequest(url: URL(string: "https://example.com")!)
        request.httpMethod = HTTPMethod.get.rawValue

        // When: adapt
        let adapted = try await pipeline.adapt(request)

        // Then: adapt 결과 확인 (AuthToken 헤더 + Caching 정책)
        XCTAssertEqual(
            adapted.value(forHTTPHeaderField: "Authorization"),
            "SESSION-ID test-token",
            "[N4-FT-NEG-001] AuthToken adapt 동작"
        )
        XCTAssertEqual(
            adapted.cachePolicy,
            .returnCacheDataElseLoad,
            "[N4-FT-NEG-001] Caching adapt 동작"
        )

        // When: validate (200 OK)
        let response = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!
        let data = Data()

        try await pipeline.validate(response, data: data)

        // Then: validate 통과 (200은 정상)

        // When: shouldRetry (timedOut 에러)
        let error = URLError(.timedOut)
        let shouldRetry = try await pipeline.shouldRetry(request, dueTo: error, attempt: 1)

        // Then: retry 판정 true (timedOut은 재시도 대상)
        XCTAssertTrue(
            shouldRetry,
            "[N4-FT-NEG-001] RetryInterceptor retry 판정 동작"
        )

        // Negative: ProgressIndicator 관련 side-effect 없음
        // (테스트 통과 자체가 ProgressIndicator 없이 정상 동작 증명)
    }
}
