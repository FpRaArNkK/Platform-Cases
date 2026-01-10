//
//  NetworkBookFeedRepositoryTests.swift
//  SampleApp
//
//  Created by 박민서 on 9/18/25.
//

import CoreDomain
import Foundation
import Network
import ObservabilityKit
import XCTest
@testable import AppMain

final class NetworkBookFeedRepositoryTests: XCTestCase {
    func testBootstrapEmitsAppBootstrapEvent() async throws {
        let recorder = ObservabilityLineRecorder()
        let observability = makeObservability(recorder: recorder)

        await SampleAppBootstrap.emit(using: observability)

        let events = try await recorder.decodedEvents()

        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events[0].name, "app.bootstrap")
        XCTAssertEqual(events[0].subsystem, "com.platform.app")
        XCTAssertEqual(events[0].category, "AppMain")
        XCTAssertEqual(events[0].attrs?["result"], .string("success"))
        XCTAssertFalse((events[0].traceID ?? "").isEmpty)
        XCTAssertFalse((events[0].spanID ?? "").isEmpty)
    }

    func testFetchBookFeedMapsBooksWhenNetworkServiceReturnsSuccessPayload() async throws {
        BookFeedRepositoryURLProtocolStub.setRequestHandler { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.url?.host, "sampleapp.platform-cases.dev")
            XCTAssertEqual(request.url?.path, "/books/feed")

            let response = HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!

            return (response, StubBookFeedPayload.success)
        }

        let repository = NetworkBookFeedRepository(service: makeService())

        let books = try await repository.fetchBookFeed()

        XCTAssertEqual(
            books,
            [
                BookSummary(
                    id: "book-1",
                    title: "Swift Testing for Product Apps",
                    subtitle: "AppMain adapter proof",
                    priceText: "$21.00",
                    coverURL: URL(string: "https://example.com/book-1.png")
                ),
                BookSummary(
                    id: "book-2",
                    title: "Network Factory Seams",
                    subtitle: "Session provider driven verification",
                    priceText: "$25.00",
                    coverURL: URL(string: "https://example.com/book-2.png")
                )
            ]
        )
    }

    func testFetchBookDetailMapsBookDetailWhenNetworkServiceReturnsSuccessPayload() async throws {
        BookFeedRepositoryURLProtocolStub.setRequestHandler { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.url?.host, "sampleapp.platform-cases.dev")
            XCTAssertEqual(request.url?.path, "/books/book-1")

            let response = HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!

            return (response, StubBookFeedPayload.detail)
        }

        let repository = NetworkBookFeedRepository(service: makeService())

        let detail = try await repository.fetchBookDetail(id: "book-1")

        XCTAssertEqual(
            detail,
            BookDetail(
                id: "book-1",
                title: "Swift Testing for Product Apps",
                subtitle: "Detail flow proof",
                authors: "박민서",
                publisher: "Platform Cases Press",
                publicationYear: "2026",
                priceText: "$21.00",
                descriptionText: "Detail fetch should keep loading and retry scoped to the detail surface.",
                coverURL: URL(string: "https://example.com/book-1-detail.png")
            )
        )
    }

    func testFetchBookFeedThrowsNetworkErrorWhenResponseValidationFails() async {
        BookFeedRepositoryURLProtocolStub.setRequestHandler { request in
            let response = HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: 404,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!

            return (response, StubBookFeedPayload.notFound)
        }

        let repository = NetworkBookFeedRepository(service: makeService())

        do {
            _ = try await repository.fetchBookFeed()
            XCTFail("Expected fetchBookFeed to throw")
        } catch let error as NetworkError {
            guard case let .notFound(message) = error else {
                XCTFail("Expected notFound, got \(error)")
                return
            }

            XCTAssertEqual(message, "Book feed not found.")
        } catch {
            XCTFail("Expected NetworkError, got \(error)")
        }
    }

    func testFetchBookFeedSucceedsOnSecondCallAfterFailure() async throws {
        let responder = StubSequenceResponder(
            responses: [
                .failure(statusCode: 503, data: StubBookFeedPayload.serverError),
                .success(statusCode: 200, data: StubBookFeedPayload.success)
            ]
        )

        BookFeedRepositoryURLProtocolStub.setRequestHandler { request in
            try responder.response(for: request)
        }

        let repository = NetworkBookFeedRepository(service: makeService())

        do {
            _ = try await repository.fetchBookFeed()
            XCTFail("Expected first fetch to fail")
        } catch let error as NetworkError {
            guard case let .serverError(statusCode, message) = error else {
                XCTFail("Expected serverError, got \(error)")
                return
            }

            XCTAssertEqual(statusCode, 503)
            XCTAssertEqual(message, "Temporary outage.")
        }

        let books = try await repository.fetchBookFeed()

        XCTAssertEqual(books.count, 2)
        XCTAssertEqual(books.map(\.id), ["book-1", "book-2"])
    }

    func testFetchBookFeedEmitsStartAndSuccessEventsWithSharedTrace() async throws {
        BookFeedRepositoryURLProtocolStub.setRequestHandler { request in
            let response = HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!

            return (response, StubBookFeedPayload.success)
        }

        let recorder = ObservabilityLineRecorder()
        let repository = NetworkBookFeedRepository(
            service: makeService(),
            observability: makeObservability(recorder: recorder)
        )

        _ = try await repository.fetchBookFeed()

        let events = try await recorder.decodedEvents()

        XCTAssertEqual(events.map(\.name), ["book_feed.fetch.start", "book_feed.fetch.success"])
        XCTAssertEqual(events[0].traceID, events[1].traceID)
        XCTAssertEqual(events[0].spanID, events[1].spanID)
        XCTAssertEqual(events[0].attrs?["http.method"], .string("GET"))
        XCTAssertEqual(events[0].attrs?["url.host"], .string("sampleapp.platform-cases.dev"))
        XCTAssertEqual(events[0].attrs?["url.path_template"], .string("/books/feed"))
        XCTAssertEqual(events[1].attrs?["result"], .string("success"))
    }

    func testFetchBookFeedEmitsFailureEventWithAllowedErrorMetadata() async {
        BookFeedRepositoryURLProtocolStub.setRequestHandler { request in
            let response = HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: 404,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!

            return (response, StubBookFeedPayload.notFound)
        }

        let recorder = ObservabilityLineRecorder()
        let repository = NetworkBookFeedRepository(
            service: makeService(),
            observability: makeObservability(recorder: recorder)
        )

        do {
            _ = try await repository.fetchBookFeed()
            XCTFail("Expected fetchBookFeed to throw")
        } catch {
            let events = try? await recorder.decodedEvents()
            XCTAssertEqual(events?.map(\.name), ["book_feed.fetch.start", "book_feed.fetch.failure"])
            XCTAssertEqual(events?[1].attrs?["error.kind"], .string("not_found"))
            XCTAssertEqual(events?[1].attrs?["error.code"], .number(404))
            XCTAssertNil(events?[1].attrs?["message"])
        }
    }

    private func makeService() -> any NetworkServiceProtocol {
        NetworkServiceFactory().make(
            configuration: .production(
                auth: .none,
                caching: .disabled,
                retry: .disabled,
                responseValidation: .enabled,
                sessionProvider: {
                    let configuration = URLSessionConfiguration.ephemeral
                    configuration.protocolClasses = [BookFeedRepositoryURLProtocolStub.self]
                    return URLSession(configuration: configuration)
                }
            )
        )
    }

    private func makeObservability(recorder: ObservabilityLineRecorder) -> Observability {
        Observability(configuration: .o1Baseline) { line in
            await recorder.record(line)
        }
    }
}

private enum StubBookFeedPayload {
    static let success = Data(
        """
        [
          {
            "id": "book-1",
            "title": "Swift Testing for Product Apps",
            "subtitle": "AppMain adapter proof",
            "price_text": "$21.00",
            "cover_url": "https://example.com/book-1.png"
          },
          {
            "id": "book-2",
            "title": "Network Factory Seams",
            "subtitle": "Session provider driven verification",
            "price_text": "$25.00",
            "cover_url": "https://example.com/book-2.png"
          }
        ]
        """.utf8
    )

    static let detail = Data(
        """
        {
          "id": "book-1",
          "title": "Swift Testing for Product Apps",
          "subtitle": "Detail flow proof",
          "authors": "박민서",
          "publisher": "Platform Cases Press",
          "publication_year": "2026",
          "price_text": "$21.00",
          "description_text": "Detail fetch should keep loading and retry scoped to the detail surface.",
          "cover_url": "https://example.com/book-1-detail.png"
        }
        """.utf8
    )

    static let notFound = Data(
        """
        {
          "message": "Book feed not found."
        }
        """.utf8
    )

    static let serverError = Data(
        """
        {
          "message": "Temporary outage."
        }
        """.utf8
    )
}

private final class StubSequenceResponder: @unchecked Sendable {
    private let lock = NSLock()
    private var responses: [StubResponse]

    init(responses: [StubResponse]) {
        self.responses = responses
    }

    func response(for request: URLRequest) throws -> (HTTPURLResponse, Data) {
        lock.lock()
        defer { lock.unlock() }

        let nextResponse = try XCTUnwrap(responses.first)
        responses.removeFirst()

        let response = HTTPURLResponse(
            url: try XCTUnwrap(request.url),
            statusCode: nextResponse.statusCode,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!

        return (response, nextResponse.data)
    }
}

private struct StubResponse: Sendable {
    let statusCode: Int
    let data: Data

    static func success(statusCode: Int, data: Data) -> StubResponse {
        StubResponse(statusCode: statusCode, data: data)
    }

    static func failure(statusCode: Int, data: Data) -> StubResponse {
        StubResponse(statusCode: statusCode, data: data)
    }
}

private final class BookFeedRepositoryURLProtocolStub: URLProtocol, @unchecked Sendable {
    private enum StubError: Error {
        case missingHandler
    }

    private static let lock = NSLock()
    private static var requestHandler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?

    static func setRequestHandler(
        _ handler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)
    ) {
        lock.lock()
        defer { lock.unlock() }
        requestHandler = handler
    }

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        do {
            let (response, data) = try Self.response(for: request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    private static func response(for request: URLRequest) throws -> (HTTPURLResponse, Data) {
        lock.lock()
        defer { lock.unlock() }

        guard let requestHandler else {
            throw StubError.missingHandler
        }

        return try requestHandler(request)
    }
}

private actor ObservabilityLineRecorder {
    private var lines: [String] = []

    func record(_ line: String) {
        lines.append(line)
    }

    func decodedEvents() throws -> [CapturedObservabilityEvent] {
        try lines.map(CapturedObservabilityEvent.decode)
    }
}

private struct CapturedObservabilityEvent: Decodable, Equatable {
    let name: String
    let subsystem: String
    let category: String
    let traceID: String?
    let spanID: String?
    let attrs: [String: CapturedObservabilityValue]?

    enum CodingKeys: String, CodingKey {
        case name
        case subsystem
        case category
        case traceID = "trace_id"
        case spanID = "span_id"
        case attrs
    }

    static func decode(_ line: String) throws -> CapturedObservabilityEvent {
        try JSONDecoder().decode(
            CapturedObservabilityEvent.self,
            from: Data(line.utf8)
        )
    }
}

private enum CapturedObservabilityValue: Decodable, Equatable {
    case string(String)
    case number(Double)
    case bool(Bool)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        if let string = try? container.decode(String.self) {
            self = .string(string)
            return
        }

        if let number = try? container.decode(Double.self) {
            self = .number(number)
            return
        }

        if let bool = try? container.decode(Bool.self) {
            self = .bool(bool)
            return
        }

        throw DecodingError.typeMismatch(
            CapturedObservabilityValue.self,
            DecodingError.Context(
                codingPath: decoder.codingPath,
                debugDescription: "Unsupported observability attribute value"
            )
        )
    }
}
