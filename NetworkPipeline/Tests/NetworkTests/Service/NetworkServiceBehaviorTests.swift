import XCTest
@testable import Network

final class NetworkServiceBehaviorTests: XCTestCase {

    // MARK: - Test Helpers

    struct ServiceTarget: TargetType {
        var baseURL: URL { URL(string: "https://api.example.com")! }
        var path: String { "/test" }
        var method: HTTPMethod { .get }
        var task: RequestTask { .requestPlain }
        var headers: [String: String]? { nil }
    }

    struct UserResponse: Codable, Equatable {
        let id: Int
        let name: String
    }

    // MARK: - Request Flow

    func test_requestUsesInjectedSessionAndPipeline() async throws {
        let stubSession = StubURLSession()
        let responseData = try JSONEncoder().encode(UserResponse(id: 1, name: "Test"))
        stubSession.stubbedData = responseData
        stubSession.stubbedResponse = HTTPURLResponse(
            url: URL(string: "https://api.example.com/test")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )

        let pipeline = InterceptorPipeline(interceptors: [])
        let service = NetworkService(session: stubSession, pipeline: pipeline, decoderFactory: { JSONDecoder() })

        let decodedUser = try await service.request(ServiceTarget(), as: UserResponse.self)

        XCTAssertEqual(decodedUser, UserResponse(id: 1, name: "Test"))
    }

    func test_networkSourcesDoNotReferenceNotificationCenter() {
        let networkSourcesPath = #filePath
            .components(separatedBy: "/Tests/")[0]
            .appending("/Sources/Network/")

        let hasNotificationCenterReference = FileManager.default.enumerator(atPath: networkSourcesPath)?
            .compactMap { $0 as? String }
            .filter { $0.hasSuffix(".swift") }
            .contains { filename in
                let filePath = networkSourcesPath + filename
                guard let content = try? String(contentsOfFile: filePath) else { return false }
                return content.contains("import NotificationCenter") ||
                       content.contains("NotificationCenter.default")
            } ?? false

        XCTAssertFalse(hasNotificationCenterReference, "Sources/Network/에는 NotificationCenter 참조가 없어야 한다.")
    }

    // MARK: - Retry

    func test_requestReturnsTimeoutAfterRetryLimit() async throws {
        let stubSession = StubURLSession()

        let retryInterceptor = RetryInterceptor(maxRetryCount: 3)
        let pipeline = InterceptorPipeline(interceptors: [retryInterceptor])
        let service = NetworkService(session: stubSession, pipeline: pipeline, decoderFactory: { JSONDecoder() })

        stubSession.stubbedError = URLError(.timedOut)

        do {
            _ = try await service.request(ServiceTarget(), as: UserResponse.self)
            XCTFail("재시도 상한에 도달하면 timeout 오류를 반환해야 한다.")
        } catch {
            if case NetworkError.timeout = error {
            } else {
                XCTFail("기대한 오류는 NetworkError.timeout인데 \(error)가 반환됐습니다.")
            }
        }
    }

    // MARK: - Pipeline Interaction

    func test_requestRunsAdaptAndValidateAroundSessionCall() async throws {
        let spyInterceptor = SpyInterceptor(label: "spy", priority: .normal)
        let pipeline = InterceptorPipeline(interceptors: [spyInterceptor])

        let stubSession = StubURLSession()
        let responseData = try JSONEncoder().encode(UserResponse(id: 1, name: "Flow"))
        stubSession.stubbedData = responseData
        stubSession.stubbedResponse = HTTPURLResponse(
            url: URL(string: "https://api.example.com/test")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )

        let service = NetworkService(session: stubSession, pipeline: pipeline, decoderFactory: { JSONDecoder() })

        _ = try await service.request(ServiceTarget(), as: UserResponse.self)

        XCTAssertEqual(spyInterceptor.adaptCallCount, 1)
        XCTAssertEqual(spyInterceptor.validateCallCount, 1)
    }

    // MARK: - Error Handling

    func test_requestWrapsDecodingFailures() async throws {
        let stubSession = StubURLSession()
        stubSession.stubbedData = Data("{\"id\":\"not-int\",\"name\":\"Test\"}".utf8)
        stubSession.stubbedResponse = HTTPURLResponse(
            url: URL(string: "https://api.example.com/test")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )

        let pipeline = InterceptorPipeline(interceptors: [])
        let service = NetworkService(session: stubSession, pipeline: pipeline)

        do {
            _ = try await service.request(ServiceTarget(), as: UserResponse.self)
            XCTFail("디코딩 실패는 NetworkError.decodingError로 래핑돼야 한다.")
        } catch let error as NetworkError {
            if case .decodingError = error {
            } else {
                XCTFail("기대한 오류는 NetworkError.decodingError인데 \(error)가 반환됐습니다.")
            }
        } catch {
            XCTFail("NetworkError가 필요하지만 \(error)가 반환됐습니다.")
        }
    }

    // MARK: - Doubles

    func test_fakeServiceRecordsRequestAndReturnsStubbedValue() async throws {
        let fakeService = FakeNetworkService()
        let expectedUser = UserResponse(id: 1, name: "Fake")
        fakeService.stubbedResult = .success(expectedUser)

        let decodedUser = try await fakeService.request(ServiceTarget(), as: UserResponse.self)

        XCTAssertEqual(fakeService.requestCallCount, 1)
        XCTAssertNotNil(fakeService.lastTarget)
        XCTAssertEqual(decodedUser, expectedUser)
    }

    // MARK: - Negative Case

    func test_requestWorksWithoutInterceptors() async throws {
        let pipeline = InterceptorPipeline(interceptors: [])
        let stubSession = StubURLSession()
        let responseData = try JSONEncoder().encode(UserResponse(id: 1, name: "Empty"))
        stubSession.stubbedData = responseData
        stubSession.stubbedResponse = HTTPURLResponse(
            url: URL(string: "https://api.example.com/test")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )

        let service = NetworkService(session: stubSession, pipeline: pipeline, decoderFactory: { JSONDecoder() })

        let decodedUser = try await service.request(ServiceTarget(), as: UserResponse.self)

        XCTAssertEqual(decodedUser, UserResponse(id: 1, name: "Empty"))
    }
}
