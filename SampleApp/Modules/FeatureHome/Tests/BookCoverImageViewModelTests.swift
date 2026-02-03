//
//  BookCoverImageViewModelTests.swift
//  SampleApp
//
//  Created by 박민서 on 2/3/26.
//

import Foundation
import XCTest
@testable import FeatureHome

@MainActor
final class BookCoverImageViewModelTests: XCTestCase {
    func testLoadShowsSuccessWhenClientReturnsImageData() async {
        let url = URL(string: "https://example.com/book-1.png")!
        let viewModel = BookCoverImageViewModel()
        let client = BookCoverImageClient { _ in
            Self.validImageData
        }

        await viewModel.load(url: url, client: client)

        XCTAssertEqual(viewModel.state.kind, .success)
        XCTAssertEqual(viewModel.displayedURL, url)
    }

    func testLoadKeepsLatestResultWhenPreviousRequestFinishesLater() async {
        let firstURL = URL(string: "https://example.com/slow.png")!
        let secondURL = URL(string: "https://example.com/fast.png")!
        let loader = ControlledBookCoverImageLoader()
        let client = BookCoverImageClient { url in
            await loader.load(url: url)
        }
        let viewModel = BookCoverImageViewModel()

        let firstLoad = Task {
            await viewModel.load(url: firstURL, client: client)
        }
        await Task.yield()

        let secondLoad = Task {
            await viewModel.load(url: secondURL, client: client)
        }
        await Task.yield()

        await loader.complete(url: secondURL, with: Self.validImageData)
        await secondLoad.value

        XCTAssertEqual(viewModel.state.kind, .success)
        XCTAssertEqual(viewModel.displayedURL, secondURL)

        await loader.complete(url: firstURL, with: Self.validImageData)
        await firstLoad.value

        XCTAssertEqual(viewModel.state.kind, .success)
        XCTAssertEqual(viewModel.displayedURL, secondURL)
    }

    func testCancelPendingRequestResetsStateAndIgnoresLateResult() async {
        let url = URL(string: "https://example.com/cancelled.png")!
        let loader = ControlledBookCoverImageLoader()
        let client = BookCoverImageClient { requestedURL in
            await loader.load(url: requestedURL)
        }
        let viewModel = BookCoverImageViewModel()

        let loadTask = Task {
            await viewModel.load(url: url, client: client)
        }
        await Task.yield()

        viewModel.cancelPendingRequest()
        await loader.complete(url: url, with: Self.validImageData)
        await loadTask.value

        XCTAssertEqual(viewModel.state.kind, .idle)
        XCTAssertNil(viewModel.displayedURL)
    }

    private static let validImageData = Data(
        base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAusB9sotN3sAAAAASUVORK5CYII="
    )!
}

private actor ControlledBookCoverImageLoader {
    private var continuations: [URL: CheckedContinuation<Data?, Never>] = [:]
    private var pendingResults: [URL: Data?] = [:]

    func load(url: URL) async -> Data? {
        if let pendingResult = pendingResults.removeValue(forKey: url) {
            return pendingResult
        }

        return await withCheckedContinuation { continuation in
            continuations[url] = continuation
        }
    }

    func complete(
        url: URL,
        with data: Data?
    ) {
        if let continuation = continuations.removeValue(forKey: url) {
            continuation.resume(returning: data)
            return
        }

        pendingResults[url] = data
    }
}
