//
//  NetworkBookFeedRepository.swift
//  SampleApp
//
//  Created by 박민서 on 9/16/25.
//

import CoreDomain
import Foundation
import Network
import ObservabilityKit

struct NetworkBookFeedRepository: BookFeedRepository, BookDetailRepository {
    private let service: any NetworkServiceProtocol
    private let observability: Observability?

    init(
        service: any NetworkServiceProtocol,
        observability: Observability? = nil
    ) {
        self.service = service
        self.observability = observability
    }

    func fetchBookFeed() async throws -> [BookSummary] {
        guard let observability else {
            return try await performFetch()
        }

        let context = ObservabilityContext(
            traceID: UUID().uuidString,
            spanID: UUID().uuidString
        )

        return try await observability.withContext(context) {
            await emitFetchStart(using: observability)

            do {
                let books = try await performFetch()
                await emitFetchSuccess(using: observability, result: books.isEmpty ? "empty" : "success")
                return books
            } catch {
                await emitFetchFailure(using: observability, error: error)
                throw error
            }
        }
    }

    func fetchBookDetail(id: String) async throws -> BookDetail {
        let response = try await service.request(BookFeedTarget.detail(id: id), as: BookDetailResponse.self)
        return response.bookDetail
    }

    private func performFetch() async throws -> [BookSummary] {
        let responses = try await service.request(BookFeedTarget.feed, as: [BookFeedResponse].self)
        return responses.map(\.bookSummary)
    }

    private func emitFetchStart(using observability: Observability) async {
        _ = try? await observability.emit(
            ObservabilityEvent(
                name: "book_feed.fetch.start",
                subsystem: "com.platform.app",
                category: "NetworkBookFeedRepository",
                attributes: requestAttributes
            )
        )
    }

    private func emitFetchSuccess(
        using observability: Observability,
        result: String
    ) async {
        var attributes = requestAttributes
        attributes["result"] = .string(result)

        _ = try? await observability.emit(
            ObservabilityEvent(
                name: "book_feed.fetch.success",
                subsystem: "com.platform.app",
                category: "NetworkBookFeedRepository",
                attributes: attributes
            )
        )
    }

    private func emitFetchFailure(
        using observability: Observability,
        error: Error
    ) async {
        var attributes = requestAttributes
        attributes["error.kind"] = .string(error.observabilityKind)
        if let code = error.observabilityCode {
            attributes["error.code"] = .number(code)
        }

        _ = try? await observability.emit(
            ObservabilityEvent(
                name: "book_feed.fetch.failure",
                subsystem: "com.platform.app",
                category: "NetworkBookFeedRepository",
                level: .error,
                attributes: attributes
            )
        )
    }

    private var requestAttributes: [String: ObservabilityEvent.AttributeValue] {
        [
            "http.method": .string("GET"),
            "url.host": .string(BookFeedTarget.feed.baseURL.host() ?? ""),
            "url.path_template": .string(BookFeedTarget.feed.path),
        ]
    }
}

extension NetworkBookFeedRepository {
    static func stubbed(observability: Observability? = nil) -> NetworkBookFeedRepository {
        BookFeedURLProtocolStub.setRequestHandler { request in
            let target = try BookFeedTarget.target(for: request)
            let response = HTTPURLResponse(
                url: request.url ?? target.baseURL,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, BookFeedStubPayload.data(for: target))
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

        return NetworkBookFeedRepository(
            service: service,
            observability: observability
        )
    }
}

private extension Error {
    var observabilityKind: String {
        guard let networkError = self as? NetworkError else {
            return "unknown"
        }

        switch networkError {
        case .clientError:
            return "client_error"
        case .badRequest:
            return "bad_request"
        case .unauthorized:
            return "unauthorized"
        case .forbidden:
            return "forbidden"
        case .notFound:
            return "not_found"
        case .conflict:
            return "conflict"
        case .serverError:
            return "server_error"
        case .timeout:
            return "timeout"
        case .noInternet:
            return "no_internet"
        case .decodingError:
            return "decoding_error"
        case .encodingFailed:
            return "encoding_failed"
        case .unknown:
            return "unknown"
        }
    }

    var observabilityCode: Double? {
        guard let networkError = self as? NetworkError else {
            return nil
        }

        switch networkError {
        case .clientError(let statusCode, _):
            return Double(statusCode)
        case .badRequest:
            return 400
        case .unauthorized:
            return 401
        case .forbidden:
            return 403
        case .notFound:
            return 404
        case .conflict:
            return 409
        case .serverError(let statusCode, _):
            return Double(statusCode)
        case .unknown(let statusCode, _):
            return statusCode.map(Double.init)
        case .timeout, .noInternet, .decodingError, .encodingFailed:
            return nil
        }
    }
}

private enum BookFeedTarget: TargetType {
    case feed
    case detail(id: String)

    var baseURL: URL { URL(string: "https://sampleapp.platform-cases.dev")! }

    var path: String {
        switch self {
        case .feed:
            return "/books/feed"
        case .detail(let id):
            return "/books/\(id)"
        }
    }

    var method: HTTPMethod { .get }
    var task: RequestTask { .requestPlain }
    var headers: [String: String]? { nil }

    static func target(for request: URLRequest) throws -> BookFeedTarget {
        guard let url = request.url else {
            throw StubRequestError.missingURL
        }

        if url.path == BookFeedTarget.feed.path {
            return .feed
        }

        let prefix = "/books/"
        if url.path.hasPrefix(prefix) {
            return .detail(id: String(url.path.dropFirst(prefix.count)))
        }

        throw StubRequestError.unsupportedPath(url.path)
    }

    private enum StubRequestError: Error {
        case missingURL
        case unsupportedPath(String)
    }
}

private struct BookFeedResponse: Decodable {
    let id: String
    let title: String
    let subtitle: String
    let priceText: String
    let coverUrl: URL?

    private enum CodingKeys: String, CodingKey {
        case id
        case title
        case subtitle
        case priceText
        case priceTextSnake = "price_text"
        case coverUrl
        case coverURL
        case coverURLSnake = "cover_url"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        subtitle = try container.decode(String.self, forKey: .subtitle)
        priceText =
            try container.decodeIfPresent(String.self, forKey: .priceText)
            ?? container.decode(String.self, forKey: .priceTextSnake)
        coverUrl = container.decodeURLIfPresent(
            primaryKey: .coverUrl,
            fallbackKey: .coverURLSnake
        )
    }

    var bookSummary: BookSummary {
        BookSummary(
            id: id,
            title: title,
            subtitle: subtitle,
            priceText: priceText,
            coverURL: coverUrl
        )
    }
}

private enum BookFeedStubPayload {
    static func data(for target: BookFeedTarget) -> Data {
        switch target {
        case .feed:
            return successData
        case .detail(let id):
            return detailData(for: id)
        }
    }

    private static let successData = Data(
        """
        [
          {
            "id": "book-1",
            "title": "Pragmatic Product Shell",
            "subtitle": "Proof-first SampleApp starter",
            "price_text": "$19.99",
            "cover_url": "https://picsum.photos/seed/sampleapp-book-1/120/180"
          },
          {
            "id": "book-2",
            "title": "SwiftUI Boundaries",
            "subtitle": "AppMain, FeatureHome, CoreDomain",
            "price_text": "$23.00",
            "cover_url": "https://picsum.photos/seed/sampleapp-book-2/120/180"
          },
          {
            "id": "book-3",
            "title": "Retry Design",
            "subtitle": "Loading and recovery flows",
            "price_text": "$17.50",
            "cover_url": "https://picsum.photos/seed/sampleapp-book-3/120/180"
          }
        ]
        """.utf8
    )

    private static func detailData(for id: String) -> Data {
        Data(
            """
            {
              "id": "\(id)",
              "title": "Pragmatic Product Shell",
              "subtitle": "Proof-first SampleApp starter",
              "authors": "Platform Cases Team",
              "publisher": "SampleApp Press",
              "publication_year": "2026",
              "price_text": "$19.99",
              "description_text": "This detail flow proves that Home and Detail can own separate loading, retry, and cover-image pressure without breaking consumer boundaries.",
              "cover_url": "https://picsum.photos/seed/\(id)-detail/240/360"
            }
            """.utf8
        )
    }
}

private struct BookDetailResponse: Decodable {
    let id: String
    let title: String
    let subtitle: String
    let authors: String
    let publisher: String
    let publicationYear: String
    let priceText: String
    let descriptionText: String
    let coverUrl: URL?

    private enum CodingKeys: String, CodingKey {
        case id
        case title
        case subtitle
        case authors
        case publisher
        case publicationYear
        case publicationYearSnake = "publication_year"
        case priceText
        case priceTextSnake = "price_text"
        case descriptionText
        case descriptionTextSnake = "description_text"
        case coverUrl
        case coverURL
        case coverURLSnake = "cover_url"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        subtitle = try container.decode(String.self, forKey: .subtitle)
        authors = try container.decode(String.self, forKey: .authors)
        publisher = try container.decode(String.self, forKey: .publisher)
        publicationYear =
            try container.decodeIfPresent(String.self, forKey: .publicationYear)
            ?? container.decode(String.self, forKey: .publicationYearSnake)
        priceText =
            try container.decodeIfPresent(String.self, forKey: .priceText)
            ?? container.decode(String.self, forKey: .priceTextSnake)
        descriptionText =
            try container.decodeIfPresent(String.self, forKey: .descriptionText)
            ?? container.decode(String.self, forKey: .descriptionTextSnake)
        coverUrl = container.decodeURLIfPresent(
            primaryKey: .coverUrl,
            fallbackKey: .coverURLSnake
        )
    }

    var bookDetail: BookDetail {
        BookDetail(
            id: id,
            title: title,
            subtitle: subtitle,
            authors: authors,
            publisher: publisher,
            publicationYear: publicationYear,
            priceText: priceText,
            descriptionText: descriptionText,
            coverURL: coverUrl
        )
    }
}

private extension KeyedDecodingContainer {
    func decodeURLIfPresent(
        primaryKey: Key,
        fallbackKey: Key
    ) -> URL? {
        if let decodedURL = try? decodeIfPresent(URL.self, forKey: primaryKey) {
            return decodedURL
        }

        if let decodedURL = try? decodeIfPresent(URL.self, forKey: fallbackKey) {
            return decodedURL
        }

        if let rawValue = try? decodeIfPresent(String.self, forKey: primaryKey) {
            return URL(string: rawValue)
        }

        if let rawValue = try? decodeIfPresent(String.self, forKey: fallbackKey) {
            return URL(string: rawValue)
        }

        return nil
    }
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
