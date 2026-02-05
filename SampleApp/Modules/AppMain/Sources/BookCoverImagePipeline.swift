//
//  BookCoverImagePipeline.swift
//  SampleApp
//
//  Created by 박민서 on 2/3/26.
//

import FeatureHome
import Foundation
import UIKit

actor BookCoverImagePipeline {
    private let session: URLSession
    private let memoryCache: BookCoverImageMemoryCache
    private let diskStore: BookCoverImageDiskStore
    private let runtimeSignalSink: (any SampleAppRuntimeSignalSink)?
    private var inFlightRequests: [URL: Task<Data?, Never>] = [:]

    init(
        session: URLSession = .shared,
        memoryCache: BookCoverImageMemoryCache = BookCoverImageMemoryCache(),
        diskStore: BookCoverImageDiskStore = BookCoverImageDiskStore(),
        runtimeSignalSink: (any SampleAppRuntimeSignalSink)? = nil
    ) {
        self.session = session
        self.memoryCache = memoryCache
        self.diskStore = diskStore
        self.runtimeSignalSink = runtimeSignalSink
    }

    func loadImageData(from url: URL) async -> Data? {
        if let cachedData = await memoryCache.data(for: url) {
            await runtimeSignalSink?.record(.bookCoverImageCacheHit(layer: .memory))
            return cachedData
        }

        do {
            if let diskCachedData = try await diskStore.readData(for: url) {
                if isDecodableImageData(diskCachedData) {
                    await memoryCache.insert(diskCachedData, for: url)
                    await runtimeSignalSink?.record(.bookCoverImageCacheHit(layer: .disk))
                    return diskCachedData
                }

                try? await diskStore.deleteData(for: url)
                await runtimeSignalSink?.record(
                    .bookCoverImageDiskFallback(reason: .corruptedFile)
                )
            }
        } catch {
            // disk cache는 best-effort 후보 경로이므로 read 실패는 network fallback으로 넘긴다.
        }

        if let inFlightRequest = inFlightRequests[url] {
            await runtimeSignalSink?.record(.bookCoverImageCoalescingHit)
            return await inFlightRequest.value
        }

        await runtimeSignalSink?.record(.bookCoverImageCacheMiss)
        let request = Task<Data?, Never> { [session, memoryCache, diskStore] in
            do {
                let (data, response) = try await session.data(from: url)
                guard
                    !Task.isCancelled,
                    let httpResponse = response as? HTTPURLResponse,
                    200..<300 ~= httpResponse.statusCode,
                    self.isDecodableImageData(data)
                else {
                    return nil
                }

                await memoryCache.insert(data, for: url)
                try? await diskStore.writeData(data, for: url)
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

    nonisolated private func isDecodableImageData(_ data: Data) -> Bool {
        UIImage(data: data) != nil
    }
}

actor BookCoverImageMemoryCache {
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
