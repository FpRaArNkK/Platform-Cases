//
//  OfflineBookDetailRepositoryTests.swift
//  SampleApp
//
//  Created by 박민서 on 2/5/26.
//

import CoreDomain
import XCTest
@testable import AppMain

final class OfflineBookDetailRepositoryTests: XCTestCase {
    func testFetchBookDetailReturnsLiveAndCachesOnSuccess() async throws {
        let detail = Self.bookDetail(id: "book-1", title: "Live Detail")
        let store = InMemoryBookDetailCacheStore()
        let repository = OfflineBookDetailRepository(
            liveRepository: ImmediateBookDetailRepository(result: .success(detail)),
            cacheStore: store
        )

        let result = try await repository.fetchBookDetail(id: detail.id)
        let cached = await store.loadBookDetail(id: detail.id)

        XCTAssertEqual(result, detail)
        XCTAssertEqual(cached, detail)
    }

    func testFetchBookDetailReturnsCachedDetailWhenUpstreamFailsAfterSuccess() async throws {
        let detail = Self.bookDetail(id: "book-2", title: "Cached Detail")
        let liveRepository = SequencedBookDetailRepository(
            results: [
                .success(detail),
                .failure(TestDetailError.offline)
            ]
        )
        let repository = OfflineBookDetailRepository(
            liveRepository: liveRepository,
            cacheStore: InMemoryBookDetailCacheStore()
        )

        let liveResult = try await repository.fetchBookDetail(id: detail.id)
        let cachedResult = try await repository.fetchBookDetail(id: detail.id)

        XCTAssertEqual(liveResult, detail)
        XCTAssertEqual(cachedResult, detail)
    }

    func testFetchBookDetailThrowsWhenUpstreamFailsBeforeAnySuccess() async {
        let repository = OfflineBookDetailRepository(
            liveRepository: ImmediateBookDetailRepository(result: .failure(TestDetailError.offline)),
            cacheStore: InMemoryBookDetailCacheStore()
        )

        do {
            _ = try await repository.fetchBookDetail(id: "missing")
            XCTFail("Expected fetchBookDetail to throw")
        } catch {
            XCTAssertEqual(
                (error as NSError).localizedDescription,
                TestDetailError.offline.errorDescription
            )
        }
    }

    private static func bookDetail(
        id: String,
        title: String
    ) -> BookDetail {
        BookDetail(
            id: id,
            title: title,
            subtitle: "Detail cache proof",
            authors: "Platform Cases Team",
            publisher: "SampleApp Press",
            publicationYear: "2026",
            priceText: "$19.99",
            descriptionText: "Offline cached detail should keep the second consumer read-only.",
            coverURL: URL(string: "https://example.com/\(id).png")
        )
    }
}

private actor InMemoryBookDetailCacheStore: BookDetailCacheStore {
    private var storage: [String: BookDetail] = [:]

    func loadBookDetail(id: String) async -> BookDetail? {
        storage[id]
    }

    func saveBookDetail(_ detail: BookDetail) async {
        storage[detail.id] = detail
    }
}

private struct ImmediateBookDetailRepository: BookDetailRepository {
    let result: Result<BookDetail, Error>

    func fetchBookDetail(id: String) async throws -> BookDetail {
        try result.get()
    }
}

private actor SequencedBookDetailRepository: BookDetailRepository {
    private var results: [Result<BookDetail, Error>]

    init(results: [Result<BookDetail, Error>]) {
        self.results = results
    }

    func fetchBookDetail(id: String) async throws -> BookDetail {
        let nextResult = results.removeFirst()
        return try nextResult.get()
    }
}

private enum TestDetailError: LocalizedError {
    case offline

    var errorDescription: String? {
        switch self {
        case .offline:
            return "Offline detail mode for testing."
        }
    }
}
