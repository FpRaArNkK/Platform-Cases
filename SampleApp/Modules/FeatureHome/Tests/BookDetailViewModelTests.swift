//
//  BookDetailViewModelTests.swift
//  SampleApp
//
//  Created by 박민서 on 1/9/26.
//

import CoreDomain
import XCTest
@testable import FeatureHome

@MainActor
final class BookDetailViewModelTests: XCTestCase {
    func testLoadShowsSuccessWhenDetailExists() async {
        let detail = BookDetail(
            id: "book-1",
            title: "Pragmatic Product Shell",
            subtitle: "Proof-first SampleApp starter",
            authors: "Platform Cases Team",
            publisher: "SampleApp Press",
            publicationYear: "2026",
            priceText: "$19.99",
            descriptionText: "This detail path proves a separate loading surface.",
            coverURL: URL(string: "https://example.com/book-1.png")
        )
        let repository = ImmediateBookDetailRepository(result: .success(detail))
        let viewModel = BookDetailViewModel(
            bookID: detail.id,
            bookDetailRepository: repository
        )

        await viewModel.load()

        XCTAssertEqual(viewModel.state, .success(detail))
    }

    func testRetryPassesThroughLoadingBeforeSuccess() async {
        let repository = BlockingBookDetailRepository()
        let viewModel = BookDetailViewModel(
            bookID: "book-2",
            bookDetailRepository: repository
        )

        let initialLoad = Task {
            await viewModel.load()
        }
        await Task.yield()
        XCTAssertEqual(viewModel.state, .loading)

        await repository.complete(with: .failure(TestDetailError.offline))
        await initialLoad.value
        XCTAssertEqual(viewModel.state, .error(message: TestDetailError.offline.errorDescription ?? ""))

        let retry = Task {
            await viewModel.retry()
        }
        await Task.yield()
        XCTAssertEqual(viewModel.state, .loading)

        let detail = BookDetail(
            id: "book-2",
            title: "Retry Success",
            subtitle: "Recovered detail state",
            authors: "Platform Cases Team",
            publisher: "SampleApp Press",
            publicationYear: "2026",
            priceText: "$23.00",
            descriptionText: "Retry should stay scoped to the detail view model.",
            coverURL: URL(string: "https://example.com/book-2.png")
        )
        await repository.complete(with: .success(detail))
        await retry.value

        XCTAssertEqual(viewModel.state, .success(detail))
    }

    func testRetryShowsSuccessWhenRepositoryReturnsCachedFallback() async {
        let cachedDetail = BookDetail(
            id: "book-3",
            title: "Cached Detail",
            subtitle: "Second consumer fallback",
            authors: "Platform Cases Team",
            publisher: "SampleApp Press",
            publicationYear: "2026",
            priceText: "$21.00",
            descriptionText: "Cached detail fallback should still end in a success state.",
            coverURL: URL(string: "https://example.com/book-3.png")
        )
        let repository = ImmediateBookDetailRepository(result: .success(cachedDetail))
        let viewModel = BookDetailViewModel(
            bookID: cachedDetail.id,
            bookDetailRepository: repository
        )

        await viewModel.retry()

        XCTAssertEqual(viewModel.state, .success(cachedDetail))
    }
}

private struct ImmediateBookDetailRepository: BookDetailRepository {
    let result: Result<BookDetail, Error>

    func fetchBookDetail(id: String) async throws -> BookDetail {
        try result.get()
    }
}

private actor BlockingBookDetailRepository: BookDetailRepository {
    private var continuation: CheckedContinuation<BookDetail, Error>?
    private var pendingResult: Result<BookDetail, Error>?

    func fetchBookDetail(id: String) async throws -> BookDetail {
        try await withCheckedThrowingContinuation { continuation in
            if let pendingResult {
                self.pendingResult = nil
                continuation.resume(with: pendingResult)
                return
            }

            self.continuation = continuation
        }
    }

    func complete(with result: Result<BookDetail, Error>) {
        if let continuation {
            self.continuation = nil
            continuation.resume(with: result)
            return
        }

        pendingResult = result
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
