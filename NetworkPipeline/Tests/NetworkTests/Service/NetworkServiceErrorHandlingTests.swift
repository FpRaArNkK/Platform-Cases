import XCTest
@testable import Network

final class NetworkServiceErrorHandlingTests: XCTestCase {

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

    private func makeOKResponse() -> HTTPURLResponse {
        HTTPURLResponse(
            url: URL(string: "https://api.example.com/test")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!
    }

    // MARK: - Retry

    func test_requestRetriesAndReturnsDecodedValue() async throws {
        let stubSession = StubURLSession()
        let expectedUser = UserResponse(id: 1, name: "Retry")
        let successfulResponseData = try JSONEncoder().encode(expectedUser)
        let okResponse = makeOKResponse()

        stubSession.responsesPerCall = [
            (data: nil, response: nil, error: URLError(.timedOut)),
            (data: successfulResponseData, response: okResponse, error: nil)
        ]

        let retryInterceptor = RetryInterceptor(maxRetryCount: 3)
        let pipeline = InterceptorPipeline(interceptors: [retryInterceptor])
        let service = NetworkService(session: stubSession, pipeline: pipeline, decoderFactory: { JSONDecoder() })

        let decodedUser = try await service.request(ServiceTarget(), as: UserResponse.self)

        XCTAssertEqual(decodedUser, expectedUser)
        XCTAssertEqual(stubSession.callCount, 2)
    }

    // MARK: - Mapping

    func test_requestWrapsDecodingErrorAsNetworkError() async throws {
        let stubSession = StubURLSession()
        stubSession.stubbedData = Data("not json".utf8)
        stubSession.stubbedResponse = makeOKResponse()

        let pipeline = InterceptorPipeline(interceptors: [])
        let service = NetworkService(session: stubSession, pipeline: pipeline, decoderFactory: { JSONDecoder() })

        do {
            _ = try await service.request(ServiceTarget(), as: UserResponse.self)
            XCTFail("디코딩 실패는 NetworkError.decodingError로 감싸져야 한다.")
        } catch let error as NetworkError {
            if case .decodingError(let message) = error {
                XCTAssertNotNil(message)
            } else {
                XCTFail("기대한 오류는 .decodingError인데 \(error)가 반환됐습니다.")
            }
        } catch {
            XCTFail("NetworkError가 필요하지만 \(error)가 반환됐습니다.")
        }
    }

    func test_requestMapsTimedOutURLErrorToTimeout() async throws {
        let stubSession = StubURLSession()
        stubSession.stubbedError = URLError(.timedOut)

        let pipeline = InterceptorPipeline(interceptors: [])
        let service = NetworkService(session: stubSession, pipeline: pipeline, decoderFactory: { JSONDecoder() })

        do {
            _ = try await service.request(ServiceTarget(), as: UserResponse.self)
            XCTFail("URLError.timedOut는 NetworkError.timeout으로 변환돼야 한다.")
        } catch let error as NetworkError {
            if case .timeout = error {
            } else {
                XCTFail("기대한 오류는 .timeout인데 \(error)가 반환됐습니다.")
            }
        } catch {
            XCTFail("NetworkError가 필요하지만 \(error)가 반환됐습니다.")
        }
    }
}
