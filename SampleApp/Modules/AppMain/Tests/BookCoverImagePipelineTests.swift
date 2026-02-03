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
        let imageData = Data("cached-image".utf8)
        let pipeline = BookCoverImagePipeline(session: makeSession())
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

        XCTAssertEqual(firstData, imageData)
        XCTAssertEqual(secondData, imageData)
        XCTAssertEqual(requestCount, 1)
    }

    func testLoadImageDataCoalescesInFlightRequests() async {
        let requestCounter = RequestCounter()
        let requestGate = RequestGate()
        let imageData = Data("shared-image".utf8)
        let pipeline = BookCoverImagePipeline(session: makeSession())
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

        XCTAssertEqual(resolvedFirstData, imageData)
        XCTAssertEqual(resolvedSecondData, imageData)
        XCTAssertEqual(finalRequestCount, 1)
    }

    private func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [BookCoverImagePipelineURLProtocol.self]
        return URLSession(configuration: configuration)
    }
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
