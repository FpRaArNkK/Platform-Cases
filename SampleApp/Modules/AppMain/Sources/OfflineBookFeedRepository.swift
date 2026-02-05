//
//  OfflineBookFeedRepository.swift
//  SampleApp
//
//  Created by 박민서 on 1/21/26.
//

import CoreDomain
import Foundation

actor OfflineBookFeedRepository: BookFeedReadRepository {
    private let liveRepository: any BookFeedRepository
    private let historyStore: any BookFeedHistoryStore
    private let runtimeSignalSink: (any SampleAppRuntimeSignalSink)?
    private var lastReturnedSource: BookFeedSource?

    init(
        liveRepository: any BookFeedRepository,
        historyStore: any BookFeedHistoryStore,
        runtimeSignalSink: (any SampleAppRuntimeSignalSink)? = nil
    ) {
        self.liveRepository = liveRepository
        self.historyStore = historyStore
        self.runtimeSignalSink = runtimeSignalSink
    }

    func fetchBookFeedRead() async throws -> BookFeed {
        do {
            let books = try await liveRepository.fetchBookFeed()
            await historyStore.saveBookFeedHistory(books)
            let feed = BookFeed(
                books: books,
                source: .live
            )
            await recordSourceTransitionIfNeeded(to: feed.source)
            return feed
        } catch {
            if let lastSuccessfulBooks = await historyStore.loadBookFeedHistory() {
                let feed = BookFeed(
                    books: lastSuccessfulBooks,
                    source: .history
                )
                await recordSourceTransitionIfNeeded(to: feed.source)
                return feed
            }

            throw error
        }
    }

    private func recordSourceTransitionIfNeeded(to source: BookFeedSource) async {
        defer { lastReturnedSource = source }

        guard let previousSource = lastReturnedSource, previousSource != source else {
            return
        }

        await runtimeSignalSink?.record(
            .bookFeedSourceTransition(from: previousSource, to: source)
        )
    }
}
