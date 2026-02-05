//
//  ProofBookDetailRepositoryTests.swift
//  SampleApp
//
//  Created by 박민서 on 2/5/26.
//

import CoreDomain
import XCTest
@testable import AppMainProof

final class ProofBookDetailRepositoryTests: XCTestCase {
    func testFetchBookDetailReturnsLiveAndCachesOnSuccess() async throws {
        let detail = Self.bookDetail(id: "book-1", title: "Live Proof Detail")
        let repository = ProofBookDetailRepository(
            liveRepository: ImmediateBookDetailRepository(result: .success(detail))
        )

        let result = try await repository.fetchBookDetail(id: detail.id)

        XCTAssertEqual(result, detail)
    }

    func testFetchBookDetailReturnsCachedDetailWhenUpstreamFailsAfterSuccess() async throws {
        let detail = Self.bookDetail(id: "book-2", title: "Cached Proof Detail")
        let repository = ProofBookDetailRepository(
            liveRepository: SequencedBookDetailRepository(
                results: [
                    .success(detail),
                    .failure(TestDetailError.offline)
                ]
            )
        )

        let liveResult = try await repository.fetchBookDetail(id: detail.id)
        let cachedResult = try await repository.fetchBookDetail(id: detail.id)

        XCTAssertEqual(liveResult, detail)
        XCTAssertEqual(cachedResult, detail)
    }

    func testFetchBookDetailThrowsWhenUpstreamFailsBeforeAnySuccess() async {
        let repository = ProofBookDetailRepository(
            liveRepository: ImmediateBookDetailRepository(result: .failure(TestDetailError.offline))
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
            subtitle: "Proof detail cache",
            authors: "Platform Cases Team",
            publisher: "SampleApp Press",
            publicationYear: "2026",
            priceText: "$19.99",
            descriptionText: "Proof detail cache fallback should mirror the app-local policy.",
            coverURL: URL(string: "https://example.com/\(id).png")
        )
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
            return "Offline proof detail mode for testing."
        }
    }
}
