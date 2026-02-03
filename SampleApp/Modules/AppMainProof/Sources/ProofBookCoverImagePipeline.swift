//
//  ProofBookCoverImagePipeline.swift
//  SampleApp
//
//  Created by 박민서 on 2/3/26.
//

import Foundation

actor ProofBookCoverImagePipeline {
    private let session: URLSession
    private let memoryCache: ProofBookCoverImageMemoryCache
    private var inFlightRequests: [URL: Task<Data?, Never>] = [:]

    init(
        session: URLSession = .shared,
        memoryCache: ProofBookCoverImageMemoryCache = ProofBookCoverImageMemoryCache()
    ) {
        self.session = session
        self.memoryCache = memoryCache
    }

    func loadImageData(from url: URL) async -> Data? {
        if let cachedData = await memoryCache.data(for: url) {
            return cachedData
        }

        if let inFlightRequest = inFlightRequests[url] {
            return await inFlightRequest.value
        }

        let request = Task<Data?, Never> { [session, memoryCache] in
            do {
                let (data, response) = try await session.data(from: url)
                guard
                    !Task.isCancelled,
                    let httpResponse = response as? HTTPURLResponse,
                    200..<300 ~= httpResponse.statusCode
                else {
                    return nil
                }

                await memoryCache.insert(data, for: url)
                return data
            } catch {
                return nil
            }
        }

        inFlightRequests[url] = request
        let data = await request.value
        inFlightRequests[url] = nil
        return data
    }
}

actor ProofBookCoverImageMemoryCache {
    private var storage: [URL: Data] = [:]

    func data(for url: URL) -> Data? {
        storage[url]
    }

    func insert(
        _ data: Data,
        for url: URL
    ) {
        storage[url] = data
    }
}
