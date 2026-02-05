//
//  BookCoverImagePipelineTests.swift
//  SampleApp
//
//  Created by 박민서 on 2/3/26.
//

import Foundation
import XCTest
@testable import AppMain

final class BookCoverImagePipelineTests: XCTestCase {
    override func setUp() {
        super.setUp()
        BookCoverImagePipelineURLProtocol.requestHandler = nil
    }

    func testLoadImageDataUsesMemoryCacheAfterFirstSuccess() async {
        let requestCounter = RequestCounter()
        let signalRecorder = RuntimeSignalRecorder()
        let imageData = Self.validImageData
        let diskStore = BookCoverImageDiskStore(rootDirectoryURL: makeTemporaryDirectoryURL())
        let pipeline = BookCoverImagePipeline(
            session: makeSession(),
            diskStore: diskStore,
            runtimeSignalSink: signalRecorder
        )
        let url = URL(string: "https://example.com/book.png")!

        BookCoverImagePipelineURLProtocol.requestHandler = { request in
            await requestCounter.record(request)
            return (
                HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )!,
                imageData
            )
        }

        let firstData = await pipeline.loadImageData(from: url)
        let secondData = await pipeline.loadImageData(from: url)
        let requestCount = await requestCounter.count
        let recordedSignals = await signalRecorder.signals

        XCTAssertEqual(firstData, imageData)
        XCTAssertEqual(secondData, imageData)
        XCTAssertEqual(requestCount, 1)
        XCTAssertEqual(
            recordedSignals,
            [
                .bookCoverImageCacheMiss,
                .bookCoverImageCacheHit(layer: .memory)
            ]
        )
    }

    func testLoadImageDataCoalescesInFlightRequests() async {
        let requestCounter = RequestCounter()
        let requestGate = RequestGate()
        let signalRecorder = RuntimeSignalRecorder()
        let imageData = Self.validImageData
        let diskStore = BookCoverImageDiskStore(rootDirectoryURL: makeTemporaryDirectoryURL())
        let pipeline = BookCoverImagePipeline(
            session: makeSession(),
            diskStore: diskStore,
            runtimeSignalSink: signalRecorder
        )
        let url = URL(string: "https://example.com/coalesced.png")!

        BookCoverImagePipelineURLProtocol.requestHandler = { request in
            await requestCounter.record(request)
            await requestGate.wait()
            return (
                HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )!,
                imageData
            )
        }

        async let firstData = pipeline.loadImageData(from: url)
        async let secondData = pipeline.loadImageData(from: url)

        await Task.yield()

        await requestGate.open()

        let resolvedFirstData = await firstData
        let resolvedSecondData = await secondData
        let finalRequestCount = await requestCounter.count
        let recordedSignals = await signalRecorder.signals

        XCTAssertEqual(resolvedFirstData, imageData)
        XCTAssertEqual(resolvedSecondData, imageData)
        XCTAssertEqual(finalRequestCount, 1)
        XCTAssertEqual(
            recordedSignals,
            [
                .bookCoverImageCacheMiss,
                .bookCoverImageCoalescingHit
            ]
        )
    }

    func testLoadImageDataUsesDiskCacheWhenMemoryCacheIsEmpty() async throws {
        let requestCounter = RequestCounter()
        let imageData = Self.validImageData
        let diskStore = BookCoverImageDiskStore(rootDirectoryURL: makeTemporaryDirectoryURL())
        let signalRecorder = RuntimeSignalRecorder()
        let url = URL(string: "https://example.com/disk-hit.png")!

        BookCoverImagePipelineURLProtocol.requestHandler = { request in
            await requestCounter.record(request)
            return (
                HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )!,
                imageData
            )
        }

        let firstPipeline = BookCoverImagePipeline(
            session: makeSession(),
            diskStore: diskStore
        )
        _ = await firstPipeline.loadImageData(from: url)

        let secondPipeline = BookCoverImagePipeline(
            session: makeSession(),
            diskStore: diskStore,
            runtimeSignalSink: signalRecorder
        )
        let secondData = await secondPipeline.loadImageData(from: url)
        let requestCount = await requestCounter.count
        let recordedSignals = await signalRecorder.signals

        XCTAssertEqual(secondData, imageData)
        XCTAssertEqual(requestCount, 1)
        XCTAssertEqual(
            recordedSignals,
            [
                .bookCoverImageCacheHit(layer: .disk)
            ]
        )
    }

    func testLoadImageDataDeletesCorruptedDiskFileAndFallsBackToNetwork() async throws {
        let requestCounter = RequestCounter()
        let diskStore = BookCoverImageDiskStore(rootDirectoryURL: makeTemporaryDirectoryURL())
        let signalRecorder = RuntimeSignalRecorder()
        let validImageData = Self.validImageData
        let corruptedData = Data("not-an-image".utf8)
        let url = URL(string: "https://example.com/corrupted.png")!

        try await diskStore.writeData(corruptedData, for: url)

        BookCoverImagePipelineURLProtocol.requestHandler = { request in
            await requestCounter.record(request)
            return (
                HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )!,
                validImageData
            )
        }

        let pipeline = BookCoverImagePipeline(
            session: makeSession(),
            diskStore: diskStore,
            runtimeSignalSink: signalRecorder
        )
        let data = await pipeline.loadImageData(from: url)
        let requestCount = await requestCounter.count
        let storedData = try await diskStore.readData(for: url)
        let recordedSignals = await signalRecorder.signals

        XCTAssertEqual(data, validImageData)
        XCTAssertEqual(requestCount, 1)
        XCTAssertEqual(storedData, validImageData)
        XCTAssertEqual(
            recordedSignals,
            [
                .bookCoverImageDiskFallback(reason: .corruptedFile),
                .bookCoverImageCacheMiss
            ]
        )
    }

    private func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [BookCoverImagePipelineURLProtocol.self]
        return URLSession(configuration: configuration)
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

    private static let validImageData = Data(
        base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAusB9sotN3sAAAAASUVORK5CYII="
    )!
}

private final class BookCoverImagePipelineURLProtocol: URLProtocol {
    static var requestHandler: (@Sendable (URLRequest) async -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let requestHandler = Self.requestHandler else {
            client?.urlProtocol(
                self,
                didFailWithError: URLError(.badServerResponse)
            )
            return
        }

        Task {
            let (response, data) = await requestHandler(request)
            client?.urlProtocol(
                self,
                didReceive: response,
                cacheStoragePolicy: .notAllowed
            )
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() {}
}

private actor RequestCounter {
    private var recordedRequests: [URLRequest] = []

    func record(_ request: URLRequest) {
        recordedRequests.append(request)
    }

    var count: Int {
        recordedRequests.count
    }
}

private actor RequestGate {
    private var continuations: [CheckedContinuation<Void, Never>] = []
    private var isOpen = false

    func wait() async {
        if isOpen {
            return
        }

        await withCheckedContinuation { continuation in
            continuations.append(continuation)
        }
    }

    func open() {
        isOpen = true
        continuations.forEach { $0.resume() }
        continuations.removeAll()
    }
}

private actor RuntimeSignalRecorder: SampleAppRuntimeSignalSink {
    private var storedSignals: [SampleAppRuntimeSignal] = []

    func record(_ signal: SampleAppRuntimeSignal) {
        storedSignals.append(signal)
    }

    var signals: [SampleAppRuntimeSignal] {
        storedSignals
    }
}
