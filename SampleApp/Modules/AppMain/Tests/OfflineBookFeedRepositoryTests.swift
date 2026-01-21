//
//  OfflineBookFeedRepositoryTests.swift
//  SampleApp
//
//  Created by 박민서 on 1/21/26.
//

import CoreDomain
import XCTest
@testable import AppMain

final class OfflineBookFeedRepositoryTests: XCTestCase {
    func testFetchBookFeedReadReturnsLiveSourceWhenUpstreamSucceeds() async throws {
        let repository = OfflineBookFeedRepository(
            liveRepository: ImmediateBookFeedRepository(
                result: .success(Self.liveBooks)
            ),
            snapshotBooks: Self.snapshotBooks
        )

        let feed = try await repository.fetchBookFeedRead()

        XCTAssertEqual(feed, BookFeed(books: Self.liveBooks, source: .live))
    }

    func testFetchBookFeedReadReturnsSnapshotWhenUpstreamFailsBeforeAnySuccess() async throws {
        let repository = OfflineBookFeedRepository(
            liveRepository: ImmediateBookFeedRepository(
                result: .failure(TestReadError.offline)
            ),
            snapshotBooks: Self.snapshotBooks
        )

        let feed = try await repository.fetchBookFeedRead()

        XCTAssertEqual(feed, BookFeed(books: Self.snapshotBooks, source: .snapshot))
    }

    func testFetchBookFeedReadReturnsHistoryWhenUpstreamFailsAfterSuccess() async throws {
        let liveRepository = SequencedBookFeedRepository(
            results: [
                .success(Self.liveBooks),
                .failure(TestReadError.offline)
            ]
        )
        let repository = OfflineBookFeedRepository(
            liveRepository: liveRepository,
            snapshotBooks: Self.snapshotBooks
        )

        let liveFeed = try await repository.fetchBookFeedRead()
        let historyFeed = try await repository.fetchBookFeedRead()

        XCTAssertEqual(liveFeed, BookFeed(books: Self.liveBooks, source: .live))
        XCTAssertEqual(historyFeed, BookFeed(books: Self.liveBooks, source: .history))
    }

    private static let liveBooks = [
        BookSummary(
            id: "book-1",
            title: "Live Recovery",
            subtitle: "Fresh data",
            priceText: "$22.00"
        )
    ]

    private static let snapshotBooks = [
        BookSummary(
            id: "snapshot-book-1",
            title: "Snapshot Recovery",
            subtitle: "Saved fallback data",
            priceText: "$18.00"
        )
    ]
}

private struct ImmediateBookFeedRepository: BookFeedRepository {
    let result: Result<[BookSummary], Error>

    func fetchBookFeed() async throws -> [BookSummary] {
        try result.get()
    }
}

private actor SequencedBookFeedRepository: BookFeedRepository {
    private var results: [Result<[BookSummary], Error>]

    init(results: [Result<[BookSummary], Error>]) {
        self.results = results
    }

    func fetchBookFeed() async throws -> [BookSummary] {
        let nextResult = results.removeFirst()
        return try nextResult.get()
    }
}

private enum TestReadError: LocalizedError {
    case offline

    var errorDescription: String? {
        switch self {
        case .offline:
            return "Offline read path for testing."
        }
    }
}
