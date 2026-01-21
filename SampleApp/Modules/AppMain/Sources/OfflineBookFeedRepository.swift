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
    private let snapshotBooks: [BookSummary]
    private var lastSuccessfulBooks: [BookSummary]?

    init(
        liveRepository: any BookFeedRepository,
        snapshotBooks: [BookSummary] = []
    ) {
        self.liveRepository = liveRepository
        self.snapshotBooks = snapshotBooks
    }

    func fetchBookFeedRead() async throws -> BookFeed {
        do {
            let books = try await liveRepository.fetchBookFeed()
            lastSuccessfulBooks = books
            return BookFeed(
                books: books,
                source: .live
            )
        } catch {
            if let lastSuccessfulBooks {
                return BookFeed(
                    books: lastSuccessfulBooks,
                    source: .history
                )
            }

            if !snapshotBooks.isEmpty {
                return BookFeed(
                    books: snapshotBooks,
                    source: .snapshot
                )
            }

            throw error
        }
    }
}
