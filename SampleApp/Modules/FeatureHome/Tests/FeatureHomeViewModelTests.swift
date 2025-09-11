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
        let repository = ImmediateBookFeedRepository(result: .success(books))
        let viewModel = FeatureHomeViewModel(bookFeedRepository: repository)

        await viewModel.load()

        XCTAssertEqual(viewModel.state, .success(books))
    }

    func testLoadShowsEmptyWhenFeedIsEmpty() async {
        let repository = ImmediateBookFeedRepository(result: .success([]))
        let viewModel = FeatureHomeViewModel(bookFeedRepository: repository)

        await viewModel.load()

        XCTAssertEqual(viewModel.state, .empty)
    }

    func testRetryPassesThroughLoadingBeforeSuccess() async {
        let repository = BlockingBookFeedRepository()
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
        await repository.complete(with: .success(books))
        await retry.value

        XCTAssertEqual(viewModel.state, .success(books))
    }
}

private struct ImmediateBookFeedRepository: BookFeedRepository {
    let result: Result<[BookSummary], Error>

    func fetchBookFeed() async throws -> [BookSummary] {
        try result.get()
    }
}

private actor BlockingBookFeedRepository: BookFeedRepository {
    private var continuation: CheckedContinuation<[BookSummary], Error>?
    private var pendingResult: Result<[BookSummary], Error>?

    func fetchBookFeed() async throws -> [BookSummary] {
        try await withCheckedThrowingContinuation { continuation in
            if let pendingResult {
                self.pendingResult = nil
                continuation.resume(with: pendingResult)
                return
            }

            self.continuation = continuation
        }
    }

    func complete(with result: Result<[BookSummary], Error>) {
        if let continuation {
            self.continuation = nil
            continuation.resume(with: result)
            return
        }

        pendingResult = result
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
