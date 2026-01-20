//
//  FeatureHomeViewModelTests.swift
//  SampleApp
//
//  Created by 박민서 on 9/11/25.
//

import CoreDomain
import XCTest
@testable import FeatureHome

@MainActor
final class FeatureHomeViewModelTests: XCTestCase {
    func testLoadShowsSuccessWhenBooksExist() async {
        let books = [
            BookSummary(
                id: "book-1",
                title: "Domain-Driven UIKit",
                subtitle: "Pragmatic app architecture",
                priceText: "$24.99"
            )
        ]
        let repository = ImmediateBookFeedReadRepository(
            result: .success(BookFeed(books: books, source: .live))
        )
        let viewModel = FeatureHomeViewModel(bookFeedRepository: repository)

        await viewModel.load()

        XCTAssertEqual(
            viewModel.state,
            .success(BookFeed(books: books, source: .live))
        )
    }

    func testLoadShowsEmptyWhenFeedIsEmpty() async {
        let repository = ImmediateBookFeedReadRepository(
            result: .success(BookFeed(books: [], source: .live))
        )
        let viewModel = FeatureHomeViewModel(bookFeedRepository: repository)

        await viewModel.load()

        XCTAssertEqual(viewModel.state, .empty(source: .live))
    }

    func testRetryPassesThroughLoadingBeforeSuccess() async {
        let repository = BlockingBookFeedReadRepository()
        let viewModel = FeatureHomeViewModel(bookFeedRepository: repository)

        let initialLoad = Task {
            await viewModel.load()
        }
        await Task.yield()
        XCTAssertEqual(viewModel.state, .loading)

        await repository.complete(with: .failure(TestFeedError.offline))
        await initialLoad.value
        XCTAssertEqual(viewModel.state, .error(message: TestFeedError.offline.errorDescription ?? ""))

        let retry = Task {
            await viewModel.retry()
        }
        await Task.yield()
        XCTAssertEqual(viewModel.state, .loading)

        let books = [
            BookSummary(
                id: "book-2",
                title: "Retry Success",
                subtitle: "Recovered after loading",
                priceText: "$18.00"
            )
        ]
        await repository.complete(
            with: .success(BookFeed(books: books, source: .live))
        )
        await retry.value

        XCTAssertEqual(
            viewModel.state,
            .success(BookFeed(books: books, source: .live))
        )
    }

    func testRefreshShowsLiveSourceWhenFallbackSourceRecovers() async {
        let snapshotBooks = [
            BookSummary(
                id: "snapshot-book-1",
                title: "Snapshot",
                subtitle: "Fallback source",
                priceText: "$12.00"
            )
        ]
        let liveBooks = [
            BookSummary(
                id: "live-book-1",
                title: "Live",
                subtitle: "Recovered source",
                priceText: "$24.00"
            )
        ]
        let repository = SequencedBookFeedReadRepository(
            results: [
                .success(BookFeed(books: snapshotBooks, source: .snapshot)),
                .success(BookFeed(books: liveBooks, source: .live))
            ]
        )
        let viewModel = FeatureHomeViewModel(bookFeedRepository: repository)

        await viewModel.load()
        XCTAssertEqual(
            viewModel.state,
            .success(BookFeed(books: snapshotBooks, source: .snapshot))
        )

        await viewModel.refresh()
        XCTAssertEqual(
            viewModel.state,
            .success(BookFeed(books: liveBooks, source: .live))
        )
    }
}

private struct ImmediateBookFeedReadRepository: BookFeedReadRepository {
    let result: Result<BookFeed, Error>

    func fetchBookFeedRead() async throws -> BookFeed {
        try result.get()
    }
}

private actor BlockingBookFeedReadRepository: BookFeedReadRepository {
    private var continuation: CheckedContinuation<BookFeed, Error>?
    private var pendingResult: Result<BookFeed, Error>?

    func fetchBookFeedRead() async throws -> BookFeed {
        try await withCheckedThrowingContinuation { continuation in
            if let pendingResult {
                self.pendingResult = nil
                continuation.resume(with: pendingResult)
                return
            }

            self.continuation = continuation
        }
    }

    func complete(with result: Result<BookFeed, Error>) {
        if let continuation {
            self.continuation = nil
            continuation.resume(with: result)
            return
        }

        pendingResult = result
    }
}

private actor SequencedBookFeedReadRepository: BookFeedReadRepository {
    private var results: [Result<BookFeed, Error>]

    init(results: [Result<BookFeed, Error>]) {
        self.results = results
    }

    func fetchBookFeedRead() async throws -> BookFeed {
        let nextResult = results.removeFirst()
        return try nextResult.get()
    }
}

private enum TestFeedError: LocalizedError {
    case offline

    var errorDescription: String? {
        switch self {
        case .offline:
            return "Offline mode for testing."
        }
    }
}
