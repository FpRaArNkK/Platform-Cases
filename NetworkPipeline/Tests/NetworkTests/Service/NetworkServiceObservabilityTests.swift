//
//  NetworkServiceObservabilityTests.swift
//  NetworkTests
//
//  Created by 박민서 on 10/30/25.
//

import Foundation
import ObservabilityKit
import XCTest
@testable import Network

final class NetworkServiceObservabilityTests: XCTestCase {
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

    actor CapturedLines {
        private var lines: [String] = []

        func append(_ line: String) {
            lines.append(line)
        }

        func snapshot() -> [String] {
            lines
        }
    }

    private func makeSuccessResponse() -> HTTPURLResponse {
        HTTPURLResponse(
            url: URL(string: "https://api.example.com/test")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!
    }

    private func makeObservability(
        collector: CapturedLines,
        configuration: Observability.Configuration = .o1Baseline
    ) -> Observability {
        Observability(configuration: configuration) { line in
            await collector.append(line)
        }
    }

    private func makeService(
        session: StubURLSession,
        observability: Observability? = nil
    ) -> NetworkService {
        NetworkService(
            session: session,
            pipeline: InterceptorPipeline(interceptors: []),
            observability: observability,
            decoderFactory: { JSONDecoder() }
        )
    }

    private func parseLine(_ line: String) throws -> [String: Any] {
        let lineData = try XCTUnwrap(line.data(using: .utf8))
        return try XCTUnwrap(JSONSerialization.jsonObject(with: lineData) as? [String: Any])
    }

    private func eventName(from line: String) throws -> String {
        try XCTUnwrap(try parseLine(line)["name"] as? String)
    }

    private func eventAttributes(from line: String) throws -> [String: Any] {
        (try parseLine(line)["attrs"] as? [String: Any]) ?? [:]
    }

    func test_requestEmitsStartThenSuccessWithAllowlistedAttributes() async throws {
        let collector = CapturedLines()
        let observability = makeObservability(collector: collector)
        let stubSession = StubURLSession()
        let expectedUser = UserResponse(id: 1, name: "Observed")

        stubSession.stubbedData = try JSONEncoder().encode(expectedUser)
        stubSession.stubbedResponse = makeSuccessResponse()

        let service = makeService(session: stubSession, observability: observability)
        let decodedUser = try await service.request(ServiceTarget(), as: UserResponse.self)

        XCTAssertEqual(decodedUser, expectedUser)

        let capturedLines = await collector.snapshot()
        XCTAssertEqual(capturedLines.count, 2)
        XCTAssertEqual(try eventName(from: capturedLines[0]), "network.request.start")
        XCTAssertEqual(try eventName(from: capturedLines[1]), "network.request.success")

        let startAttributes = try eventAttributes(from: capturedLines[0])
        XCTAssertEqual(startAttributes["http.method"] as? String, "GET")
        XCTAssertEqual(startAttributes["url.host"] as? String, "api.example.com")
        XCTAssertEqual(startAttributes["url.path_template"] as? String, "/test")

        let successAttributes = try eventAttributes(from: capturedLines[1])
        XCTAssertEqual(successAttributes["result"] as? String, "success")
    }

    func test_requestEmitsStartThenFailureWhenNetworkErrorOccurs() async throws {
        let collector = CapturedLines()
        let observability = makeObservability(collector: collector)
        let stubSession = StubURLSession()
        stubSession.stubbedError = URLError(.timedOut)

        let service = makeService(session: stubSession, observability: observability)

        do {
            _ = try await service.request(ServiceTarget(), as: UserResponse.self)
            XCTFail("시간 초과는 NetworkError.timeout으로 유지돼야 한다.")
        } catch let error as NetworkError {
            guard case .timeout = error else {
                return XCTFail("기대한 오류는 NetworkError.timeout인데 \(error)가 반환됐습니다.")
            }
        }

        let capturedLines = await collector.snapshot()
        XCTAssertEqual(capturedLines.count, 2)
        XCTAssertEqual(try eventName(from: capturedLines[0]), "network.request.start")
        XCTAssertEqual(try eventName(from: capturedLines[1]), "network.request.failure")

        let failureAttributes = try eventAttributes(from: capturedLines[1])
        XCTAssertEqual(failureAttributes["error.kind"] as? String, "timeout")
    }

    func test_requestReturnsDecodedValueWhenObservabilityEmissionFails() async throws {
        let collector = CapturedLines()
        var failureProneConfiguration = Observability.Configuration.o1Baseline
        failureProneConfiguration.denylistPatterns = ["url"]
        let observability = makeObservability(
            collector: collector,
            configuration: failureProneConfiguration
        )

        let stubSession = StubURLSession()
        let expectedUser = UserResponse(id: 2, name: "Recovered")
        stubSession.stubbedData = try JSONEncoder().encode(expectedUser)
        stubSession.stubbedResponse = makeSuccessResponse()

        let service = makeService(session: stubSession, observability: observability)
        let decodedUser = try await service.request(ServiceTarget(), as: UserResponse.self)

        XCTAssertEqual(decodedUser, expectedUser)
        let capturedLines = await collector.snapshot()
        XCTAssertTrue(capturedLines.isEmpty)
    }

    func test_requestKeepsOriginalFailureWhenObservabilityEmissionFails() async throws {
        let collector = CapturedLines()
        var failureProneConfiguration = Observability.Configuration.o1Baseline
        failureProneConfiguration.denylistPatterns = ["url"]
        let observability = makeObservability(
            collector: collector,
            configuration: failureProneConfiguration
        )

        let stubSession = StubURLSession()
        stubSession.stubbedError = URLError(.timedOut)

        let service = makeService(session: stubSession, observability: observability)

        do {
            _ = try await service.request(ServiceTarget(), as: UserResponse.self)
            XCTFail("observability emit이 실패해도 timeout 오류는 그대로 유지돼야 한다.")
        } catch let error as NetworkError {
            guard case .timeout = error else {
                return XCTFail("기대한 오류는 NetworkError.timeout인데 \(error)가 반환됐습니다.")
            }
        }

        let capturedLines = await collector.snapshot()
        XCTAssertTrue(capturedLines.isEmpty)
    }
}
