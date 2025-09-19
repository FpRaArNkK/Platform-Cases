//
//  NetworkBookFeedRepositoryTests.swift
//  SampleApp
//
//  Created by 박민서 on 9/18/25.
//

import CoreDomain
import Foundation
import Network
import XCTest
@testable import AppMain

final class NetworkBookFeedRepositoryTests: XCTestCase {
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
                    priceText: "$21.00"
                ),
                BookSummary(
                    id: "book-2",
                    title: "Network Factory Seams",
                    subtitle: "Session provider driven verification",
                    priceText: "$25.00"
                )
            ]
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
}

private enum StubBookFeedPayload {
    static let success = Data(
        """
        [
          {
            "id": "book-1",
            "title": "Swift Testing for Product Apps",
            "subtitle": "AppMain adapter proof",
            "price_text": "$21.00"
          },
          {
            "id": "book-2",
            "title": "Network Factory Seams",
            "subtitle": "Session provider driven verification",
            "price_text": "$25.00"
          }
        ]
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
