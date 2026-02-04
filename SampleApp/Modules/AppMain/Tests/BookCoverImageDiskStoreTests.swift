//
//  BookCoverImageDiskStoreTests.swift
//  SampleApp
//
//  Created by 박민서 on 2/4/26.
//

import Foundation
import XCTest
@testable import AppMain

final class BookCoverImageDiskStoreTests: XCTestCase {
    func testWriteDataReplacesTemporaryFileAtomically() async throws {
        let directoryURL = makeTemporaryDirectoryURL()
        let store = BookCoverImageDiskStore(rootDirectoryURL: directoryURL)
        let url = URL(string: "https://example.com/book.png")!
        let data = Data("first-image".utf8)

        try await store.writeData(data, for: url)

        let fileURL = directoryURL.appendingPathComponent(store.cacheKey(for: url))
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))
        XCTAssertFalse(
            FileManager.default.fileExists(
                atPath: fileURL.appendingPathExtension("tmp").path
            )
        )
        XCTAssertEqual(try Data(contentsOf: fileURL), data)
    }

    func testCacheKeyUsesStableHashForURL() {
        let store = BookCoverImageDiskStore(rootDirectoryURL: makeTemporaryDirectoryURL())
        let url = URL(string: "https://example.com/book.png")!

        XCTAssertEqual(store.cacheKey(for: url), store.cacheKey(for: url))
        XCTAssertNotEqual(
            store.cacheKey(for: url),
            store.cacheKey(for: URL(string: "https://example.com/other.png")!)
        )
    }

    private func makeTemporaryDirectoryURL() -> URL {
        let directoryURL = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )
        return directoryURL
    }
}
