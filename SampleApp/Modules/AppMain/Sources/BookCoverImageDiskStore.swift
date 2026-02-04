//
//  BookCoverImageDiskStore.swift
//  SampleApp
//
//  Created by 박민서 on 2/4/26.
//

import CryptoKit
import Foundation

final class BookCoverImageDiskStore: @unchecked Sendable {
    private let fileManager: FileManager
    private let rootDirectoryURL: URL
    private let ioQueue = DispatchQueue(
        label: "com.platformcases.sampleapp.book-cover-disk-store",
        qos: .utility
    )

    init(
        fileManager: FileManager = .default,
        rootDirectoryURL: URL? = nil
    ) {
        self.fileManager = fileManager

        if let rootDirectoryURL {
            self.rootDirectoryURL = rootDirectoryURL
        } else if let cachesDirectoryURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first {
            self.rootDirectoryURL = cachesDirectoryURL.appendingPathComponent(
                "BookCoverImageCache",
                isDirectory: true
            )
        } else {
            self.rootDirectoryURL = URL(fileURLWithPath: NSTemporaryDirectory())
                .appendingPathComponent("BookCoverImageCache", isDirectory: true)
        }
    }

    func cacheKey(for url: URL) -> String {
        let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    func readData(for url: URL) async throws -> Data? {
        try await withCheckedThrowingContinuation { continuation in
            ioQueue.async {
                do {
                    let fileURL = try self.fileURL(for: url)
                    guard self.fileManager.fileExists(atPath: fileURL.path) else {
                        continuation.resume(returning: nil)
                        return
                    }

                    let data = try Data(contentsOf: fileURL)
                    continuation.resume(returning: data)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func writeData(
        _ data: Data,
        for url: URL
    ) async throws {
        try await withCheckedThrowingContinuation { continuation in
            ioQueue.async {
                do {
                    let fileURL = try self.fileURL(for: url)
                    let temporaryURL = fileURL.appendingPathExtension("tmp")

                    try data.write(to: temporaryURL, options: .atomic)
                    defer {
                        try? self.fileManager.removeItem(at: temporaryURL)
                    }

                    if self.fileManager.fileExists(atPath: fileURL.path) {
                        _ = try self.fileManager.replaceItemAt(fileURL, withItemAt: temporaryURL)
                    } else {
                        try self.fileManager.moveItem(at: temporaryURL, to: fileURL)
                    }

                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func deleteData(for url: URL) async throws {
        try await withCheckedThrowingContinuation { continuation in
            ioQueue.async {
                do {
                    let fileURL = try self.fileURL(for: url)
                    guard self.fileManager.fileExists(atPath: fileURL.path) else {
                        continuation.resume()
                        return
                    }

                    try self.fileManager.removeItem(at: fileURL)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func fileURL(for url: URL) throws -> URL {
        try ensureDirectoryExists()
        return rootDirectoryURL.appendingPathComponent(cacheKey(for: url))
    }

    private func ensureDirectoryExists() throws {
        if fileManager.fileExists(atPath: rootDirectoryURL.path) {
            return
        }

        try fileManager.createDirectory(
            at: rootDirectoryURL,
            withIntermediateDirectories: true
        )
    }
}
