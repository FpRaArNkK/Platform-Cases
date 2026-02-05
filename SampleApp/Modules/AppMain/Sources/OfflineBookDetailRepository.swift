//
//  OfflineBookDetailRepository.swift
//  SampleApp
//
//  Created by 박민서 on 2/5/26.
//

import CoreDomain
import Foundation

actor OfflineBookDetailRepository: BookDetailRepository {
    private let liveRepository: any BookDetailRepository
    private let cacheStore: any BookDetailCacheStore

    init(
        liveRepository: any BookDetailRepository,
        cacheStore: any BookDetailCacheStore
    ) {
        self.liveRepository = liveRepository
        self.cacheStore = cacheStore
    }

    func fetchBookDetail(id: String) async throws -> BookDetail {
        do {
            let detail = try await liveRepository.fetchBookDetail(id: id)
            await cacheStore.saveBookDetail(detail)
            return detail
        } catch {
            if let cachedDetail = await cacheStore.loadBookDetail(id: id) {
                return cachedDetail
            }

            throw error
        }
    }
}
