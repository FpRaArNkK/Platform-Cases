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
            historyStore: InMemoryBookFeedHistoryStore()
        )

        let feed = try await repository.fetchBookFeedRead()

        XCTAssertEqual(feed, BookFeed(books: Self.liveBooks, source: .live))
    }

    func testFetchBookFeedReadThrowsWhenUpstreamFailsBeforeAnySuccess() async {
        let repository = OfflineBookFeedRepository(
            liveRepository: ImmediateBookFeedRepository(
                result: .failure(TestReadError.offline)
            ),
            historyStore: InMemoryBookFeedHistoryStore()
        )

        do {
            _ = try await repository.fetchBookFeedRead()
            XCTFail("Expected fetchBookFeedRead to throw")
        } catch {
            XCTAssertEqual(
                (error as NSError).localizedDescription,
                TestReadError.offline.errorDescription
            )
        }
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
            historyStore: InMemoryBookFeedHistoryStore()
        )

        let liveFeed = try await repository.fetchBookFeedRead()
        let historyFeed = try await repository.fetchBookFeedRead()

        XCTAssertEqual(liveFeed, BookFeed(books: Self.liveBooks, source: .live))
        XCTAssertEqual(historyFeed, BookFeed(books: Self.liveBooks, source: .history))
    }

    func testFetchBookFeedReadRecordsLiveHistoryLiveSourceTransitions() async throws {
        let signalRecorder = RuntimeSignalRecorder()
        let liveRepository = SequencedBookFeedRepository(
            results: [
                .success(Self.liveBooks),
                .failure(TestReadError.offline),
                .success(Self.liveBooks)
            ]
        )
        let repository = OfflineBookFeedRepository(
            liveRepository: liveRepository,
            historyStore: InMemoryBookFeedHistoryStore(),
            runtimeSignalSink: signalRecorder
        )

        _ = try await repository.fetchBookFeedRead()
        _ = try await repository.fetchBookFeedRead()
        _ = try await repository.fetchBookFeedRead()

        let recordedSignals = await signalRecorder.signals

        XCTAssertEqual(
            recordedSignals,
            [
                .bookFeedSourceTransition(from: .live, to: .history),
                .bookFeedSourceTransition(from: .history, to: .live)
            ]
        )
    }

    private static let liveBooks = [
        BookSummary(
            id: "book-1",
            title: "Live Recovery",
            subtitle: "Fresh data",
            priceText: "$22.00"
        )
    ]
}

private actor InMemoryBookFeedHistoryStore: BookFeedHistoryStore {
    private var books: [BookSummary]?

    func loadBookFeedHistory() async -> [BookSummary]? {
        books
    }

    func saveBookFeedHistory(_ books: [BookSummary]) async {
        self.books = books
    }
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

private actor RuntimeSignalRecorder: SampleAppRuntimeSignalSink {
    private var storedSignals: [SampleAppRuntimeSignal] = []

    func record(_ signal: SampleAppRuntimeSignal) {
        storedSignals.append(signal)
    }

    var signals: [SampleAppRuntimeSignal] {
        storedSignals
    }
}
