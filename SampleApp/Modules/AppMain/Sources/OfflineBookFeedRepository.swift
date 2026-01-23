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

    init(
        liveRepository: any BookFeedRepository,
        historyStore: any BookFeedHistoryStore
    ) {
        self.liveRepository = liveRepository
        self.historyStore = historyStore
    }

    func fetchBookFeedRead() async throws -> BookFeed {
        do {
            let books = try await liveRepository.fetchBookFeed()
            await historyStore.saveBookFeedHistory(books)
            return BookFeed(
                books: books,
                source: .live
            )
        } catch {
            if let lastSuccessfulBooks = await historyStore.loadBookFeedHistory() {
                return BookFeed(
                    books: lastSuccessfulBooks,
                    source: .history
                )
            }

            throw error
        }
    }
}
