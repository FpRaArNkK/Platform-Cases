import XCTest
@testable import Network

final class N3InterceptorTests: XCTestCase {

    // MARK: - N3-IT-001: Interceptor default 구현
    // I-1: adapt passthrough, validate no-op, retry false

    func test_N3_IT_001_interceptorDefaultImplementation() async throws {
        struct StubInterceptor: Interceptor {}
        let interceptor = StubInterceptor()

        let url = URL(string: "https://example.com")!
        let request = URLRequest(url: url)

        // adapt → passthrough
        let adapted = try await interceptor.adapt(request: request)
        XCTAssertEqual(adapted.url, request.url)

        // validate → no-op (should not throw)
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        try await interceptor.validate(response: response, data: Data())

        // retry → false
        let shouldRetry = try await interceptor.retry(request: request, dueTo: URLError(.timedOut), attempt: 0)
        XCTAssertFalse(shouldRetry)

        // default priority/maxRetryCount
        XCTAssertEqual(interceptor.priority, .normal)
        XCTAssertNil(interceptor.maxRetryCount)
    }

    // MARK: - N3-IT-002: InterceptorPriority 5단계 순서
    // I-2: highest < high < normal < low < lowest (rawValue 기준)

    func test_N3_IT_002_interceptorPriorityOrdering() {
        XCTAssertTrue(InterceptorPriority.highest < .high)
        XCTAssertTrue(InterceptorPriority.high < .normal)
        XCTAssertTrue(InterceptorPriority.normal < .low)
        XCTAssertTrue(InterceptorPriority.low < .lowest)

        XCTAssertEqual(InterceptorPriority.highest.rawValue, 1)
        XCTAssertEqual(InterceptorPriority.lowest.rawValue, 5)
    }

    // MARK: - N3-IT-003: AuthTokenInterceptor 토큰 주입
    // I-5: 토큰 존재 시 Authorization 헤더 추가

    func test_N3_IT_003_authTokenAddsHeader() async throws {
        let interceptor = AuthTokenInterceptor(tokenProvider: { "test-token-123" })
        let request = URLRequest(url: URL(string: "https://example.com")!)

        let adapted = try await interceptor.adapt(request: request)
        XCTAssertEqual(adapted.value(forHTTPHeaderField: "Authorization"), "SESSION-ID test-token-123")
    }

    func test_N3_IT_003_authTokenNilSkipsHeader() async throws {
        let interceptor = AuthTokenInterceptor(tokenProvider: { nil })
        let request = URLRequest(url: URL(string: "https://example.com")!)

        let adapted = try await interceptor.adapt(request: request)
        XCTAssertNil(adapted.value(forHTTPHeaderField: "Authorization"))
    }

    // MARK: - N3-IT-004: LoggingInterceptor 크래시 없음
    // I-6: adapt 호출 시 크래시 없이 원본 request 반환

    func test_N3_IT_004_loggingDoesNotCrash() async throws {
        let interceptor = LoggingInterceptor()
        let request = URLRequest(url: URL(string: "https://example.com")!)

        let adapted = try await interceptor.adapt(request: request)
        XCTAssertEqual(adapted.url, request.url)
    }

    // MARK: - N3-IT-005: ResponseValidatorInterceptor 상태코드 분류
    // I-7: 200 통과, 401 → unauthorized

    func test_N3_IT_005_responseValidator200Passes() async throws {
        let interceptor = ResponseValidatorInterceptor()
        let url = URL(string: "https://example.com")!
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!

        // 200은 예외 없이 통과
        try await interceptor.validate(response: response, data: Data())
    }

    func test_N3_IT_005_responseValidator401ThrowsUnauthorized() async throws {
        let interceptor = ResponseValidatorInterceptor()
        let url = URL(string: "https://example.com")!
        let response = HTTPURLResponse(url: url, statusCode: 401, httpVersion: nil, headerFields: nil)!
        let body = try JSONEncoder().encode(["message": "Invalid token"])

        do {
            try await interceptor.validate(response: response, data: body)
            XCTFail("401은 에러를 throw해야 합니다")
        } catch let error as NetworkError {
            if case .unauthorized(let message) = error {
                XCTAssertEqual(message, "Invalid token")
            } else {
                XCTFail("unauthorized case여야 합니다: \(error)")
            }
        }
    }

    // MARK: - N3-IT-006: CachingInterceptor GET 캐시 정책
    // I-9: GET → cachePolicy 설정

    func test_N3_IT_006_cachingAppliesToGETOnly() async throws {
        let interceptor = CachingInterceptor(shouldForceRefresh: false)

        // GET 요청 → cachePolicy 적용
        var getRequest = URLRequest(url: URL(string: "https://example.com")!)
        getRequest.httpMethod = "GET"
        let adaptedGet = try await interceptor.adapt(request: getRequest)
        XCTAssertEqual(adaptedGet.cachePolicy, .returnCacheDataElseLoad)

        // POST 요청 → cachePolicy 미적용
        var postRequest = URLRequest(url: URL(string: "https://example.com")!)
        postRequest.httpMethod = "POST"
        let adaptedPost = try await interceptor.adapt(request: postRequest)
        XCTAssertNotEqual(adaptedPost.cachePolicy, .returnCacheDataElseLoad)
    }

    // MARK: - N3-IT-007: RetryInterceptor 판정 정확성
    // I-10: timedOut → true, 알 수 없는 에러 → false

    func test_N3_IT_007_retryJudgement() async throws {
        let interceptor = RetryInterceptor(maxRetryCount: 3)
        let request = URLRequest(url: URL(string: "https://example.com")!)

        // timedOut → true
        let shouldRetryTimeout = try await interceptor.retry(
            request: request, dueTo: URLError(.timedOut), attempt: 0
        )
        XCTAssertTrue(shouldRetryTimeout)

        // 알 수 없는 에러 → false
        let shouldRetryUnknown = try await interceptor.retry(
            request: request, dueTo: NSError(domain: "test", code: -1), attempt: 0
        )
        XCTAssertFalse(shouldRetryUnknown)

        // maxRetryCount 초과 → false
        let shouldRetryExceeded = try await interceptor.retry(
            request: request, dueTo: URLError(.timedOut), attempt: 3
        )
        XCTAssertFalse(shouldRetryExceeded)
    }

    // MARK: - N3-IT-008: 동일 타입 dedup 확인
    // I-4: 같은 타입 Interceptor 2개 등록 → 1개만 유지

    func test_N3_IT_008_dedupRemovesSameType() async throws {
        let auth1 = AuthTokenInterceptor(tokenProvider: { "token-A" })
        let auth2 = AuthTokenInterceptor(tokenProvider: { "token-B" })
        let logging1 = LoggingInterceptor()
        let logging2 = LoggingInterceptor()

        let pipeline = InterceptorPipeline(interceptors: [auth1, auth2, logging1, logging2])
        let request = URLRequest(url: URL(string: "https://example.com")!)
        let adapted = try await pipeline.adapt(request)

        // AuthTokenInterceptor가 1개만 동작했으면 헤더 값은 첫 번째(token-A)
        XCTAssertEqual(adapted.value(forHTTPHeaderField: "Authorization"), "SESSION-ID token-A")
    }

    // MARK: - N3-IT-009: 서로 다른 타입은 보존
    // I-4: Auth + Retry → 둘 다 유지

    func test_N3_IT_009_dedupPreservesDifferentTypes() {
        let auth = AuthTokenInterceptor(tokenProvider: { "token" })
        let retry = RetryInterceptor(maxRetryCount: 3)
        let caching = CachingInterceptor(shouldForceRefresh: false)

        let pipeline = InterceptorPipeline(interceptors: [auth, retry, caching])
        // maxRetryCount가 존재하면 RetryInterceptor가 살아있다는 증거
        XCTAssertEqual(pipeline.getMaxRetryCount(), 3)
    }

    // MARK: - N3-IT-010: 순서 보존 (먼저 등록된 인스턴스 우선)
    // I-4: [Auth(A), Logging, Auth(B)] → Auth(A)가 유지

    func test_N3_IT_010_dedupKeepsFirstInstance() async throws {
        let authFirst = AuthTokenInterceptor(tokenProvider: { "FIRST" })
        let logging = LoggingInterceptor()
        let authSecond = AuthTokenInterceptor(tokenProvider: { "SECOND" })

        let pipeline = InterceptorPipeline(interceptors: [authFirst, logging, authSecond])
        let request = URLRequest(url: URL(string: "https://example.com")!)
        let adapted = try await pipeline.adapt(request)

        // 첫 번째 Auth(FIRST)가 유지되어야 함
        XCTAssertEqual(adapted.value(forHTTPHeaderField: "Authorization"), "SESSION-ID FIRST")
    }

    // MARK: - N3-IT-NEG-001: ProgressIndicatorInterceptor 미존재
    // I-8: 파일 미존재 + NotificationCenter.default.post 호출 없음

    func test_N3_IT_NEG_001_noProgressIndicatorInterceptor() throws {
        // Sources/Network/Interceptor/Implements/ 디렉토리에
        // ProgressIndicator 관련 파일이 없어야 한다

        let sourcesPath = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // Interceptor/
            .deletingLastPathComponent() // NetworkTests/
            .deletingLastPathComponent() // Tests/
            .appendingPathComponent("Sources/Network/Interceptor/Implements")

        if FileManager.default.fileExists(atPath: sourcesPath.path) {
            let files = try FileManager.default.contentsOfDirectory(atPath: sourcesPath.path)
            let progressFiles = files.filter { $0.lowercased().contains("progress") }
            XCTAssertTrue(progressFiles.isEmpty, "ProgressIndicator 관련 파일이 존재합니다: \(progressFiles)")
        }

        // 소스코드 내 NotificationCenter.default.post 호출이 없어야 한다
        let networkSourcePath = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/Network")

        if FileManager.default.fileExists(atPath: networkSourcePath.path) {
            let enumerator = FileManager.default.enumerator(atPath: networkSourcePath.path)
            while let file = enumerator?.nextObject() as? String {
                guard file.hasSuffix(".swift") else { continue }
                let filePath = networkSourcePath.appendingPathComponent(file)
                let content = try String(contentsOf: filePath, encoding: .utf8)
                XCTAssertFalse(
                    content.contains("NotificationCenter.default.post"),
                    "NotificationCenter.default.post 호출이 \(file)에서 발견됨"
                )
            }
        }
    }
}
