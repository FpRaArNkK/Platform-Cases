//
//  NetworkBookFeedRepository.swift
//  SampleApp
//
//  Created by 박민서 on 9/16/25.
//

import CoreDomain
import Foundation
import Network

struct NetworkBookFeedRepository: BookFeedRepository {
    private let service: any NetworkServiceProtocol

    init(service: any NetworkServiceProtocol) {
        self.service = service
    }

    func fetchBookFeed() async throws -> [BookSummary] {
        let responses = try await service.request(BookFeedTarget.feed, as: [BookFeedResponse].self)
        return responses.map(\.bookSummary)
    }
}

extension NetworkBookFeedRepository {
    static func stubbed() -> NetworkBookFeedRepository {
        BookFeedURLProtocolStub.setRequestHandler { request in
            let response = HTTPURLResponse(
                url: request.url ?? BookFeedTarget.feed.baseURL,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, BookFeedStubPayload.successData)
        }

        let service = NetworkServiceFactory().make(
            configuration: .production(
                auth: .none,
                caching: .disabled,
                retry: .disabled,
                responseValidation: .enabled,
                sessionProvider: {
                    let configuration = URLSessionConfiguration.ephemeral
                    configuration.protocolClasses = [BookFeedURLProtocolStub.self]
                    return URLSession(configuration: configuration)
                }
            )
        )

        return NetworkBookFeedRepository(service: service)
    }
}

private struct BookFeedTarget: TargetType {
    static let feed = BookFeedTarget()

    var baseURL: URL { URL(string: "https://sampleapp.platform-cases.dev")! }
    var path: String { "/books/feed" }
    var method: HTTPMethod { .get }
    var task: RequestTask { .requestPlain }
    var headers: [String: String]? { nil }
}

private struct BookFeedResponse: Decodable {
    let id: String
    let title: String
    let subtitle: String
    let priceText: String

    var bookSummary: BookSummary {
        BookSummary(
            id: id,
            title: title,
            subtitle: subtitle,
            priceText: priceText
        )
    }
}

private enum BookFeedStubPayload {
    static let successData = Data(
        """
        [
          {
            "id": "book-1",
            "title": "Pragmatic Product Shell",
            "subtitle": "Proof-first SampleApp starter",
            "price_text": "$19.99"
          },
          {
            "id": "book-2",
            "title": "SwiftUI Boundaries",
            "subtitle": "AppMain, FeatureHome, CoreDomain",
            "price_text": "$23.00"
          },
          {
            "id": "book-3",
            "title": "Retry Design",
            "subtitle": "Loading and recovery flows",
            "price_text": "$17.50"
          }
        ]
        """.utf8
    )
}

private final class BookFeedURLProtocolStub: URLProtocol, @unchecked Sendable {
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
