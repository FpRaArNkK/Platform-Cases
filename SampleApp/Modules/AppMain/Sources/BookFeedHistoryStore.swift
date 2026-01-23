//
//  BookFeedHistoryStore.swift
//  SampleApp
//
//  Created by 박민서 on 1/23/26.
//

import CoreDomain
import Foundation

protocol BookFeedHistoryStore: Sendable {
    func loadBookFeedHistory() async -> [BookSummary]?
    func saveBookFeedHistory(_ books: [BookSummary]) async
}

actor UserDefaultsBookFeedHistoryStore: BookFeedHistoryStore {
    private let userDefaults: UserDefaults
    private let historyKey: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(
        userDefaults: UserDefaults = .standard,
        historyKey: String = "sampleapp.book-feed.history"
    ) {
        self.userDefaults = userDefaults
        self.historyKey = historyKey
    }

    func loadBookFeedHistory() async -> [BookSummary]? {
        guard
            let data = userDefaults.data(forKey: historyKey),
            let books = try? decoder.decode([BookSummary].self, from: data)
        else {
            return nil
        }

        return books
    }

    func saveBookFeedHistory(_ books: [BookSummary]) async {
        guard let data = try? encoder.encode(books) else {
            return
        }

        userDefaults.set(data, forKey: historyKey)
    }
}
