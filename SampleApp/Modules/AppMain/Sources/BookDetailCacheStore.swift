//
//  BookDetailCacheStore.swift
//  SampleApp
//
//  Created by 박민서 on 2/5/26.
//

import CoreDomain
import Foundation

protocol BookDetailCacheStore: Sendable {
    func loadBookDetail(id: String) async -> BookDetail?
    func saveBookDetail(_ detail: BookDetail) async
}

actor UserDefaultsBookDetailCacheStore: BookDetailCacheStore {
    private let userDefaults: UserDefaults
    private let keyPrefix: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(
        userDefaults: UserDefaults = .standard,
        keyPrefix: String = "sampleapp.book-detail.cache"
    ) {
        self.userDefaults = userDefaults
        self.keyPrefix = keyPrefix
    }

    func loadBookDetail(id: String) async -> BookDetail? {
        guard
            let data = userDefaults.data(forKey: cacheKey(for: id)),
            let detail = try? decoder.decode(BookDetail.self, from: data)
        else {
            return nil
        }

        return detail
    }

    func saveBookDetail(_ detail: BookDetail) async {
        guard let data = try? encoder.encode(detail) else {
            return
        }

        userDefaults.set(data, forKey: cacheKey(for: detail.id))
    }

    private func cacheKey(for id: String) -> String {
        "\(keyPrefix).\(id)"
    }
}
