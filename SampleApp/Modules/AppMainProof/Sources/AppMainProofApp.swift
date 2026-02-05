//
//  AppMainProofApp.swift
//  SampleApp
//
//  Created by 박민서 on 9/12/25.
//

import CoreDomain
import FeatureHome
import Foundation
import SwiftUI

@main
struct AppMainProofApp: App {
    var body: some Scene {
        WindowGroup {
            AppMainProofRootView()
        }
    }
}

private struct AppMainProofRootView: View {
    private let forcedScenario: ProofScenario?
    private let coverImageClient: BookCoverImageClient
    @State private var scenario: ProofScenario
    private let fetchDelayNanoseconds: UInt64

    init() {
        let launchConfiguration = ProofLaunchConfiguration.current
        let coverImagePipeline = ProofBookCoverImagePipeline()
        forcedScenario = launchConfiguration.forcedScenario
        _scenario = State(initialValue: launchConfiguration.initialScenario)
        fetchDelayNanoseconds = launchConfiguration.fetchDelayNanoseconds
        coverImageClient = BookCoverImageClient { url in
            await coverImagePipeline.loadImageData(from: url)
        }
    }

    var body: some View {
        let liveRepository = ProofBookRepository(
            scenario: activeScenario,
            fetchDelayNanoseconds: fetchDelayNanoseconds
        )
        let bookDetailRepository = ProofBookDetailRepository(
            liveRepository: liveRepository
        )
        let bookFeedRepository = ProofBookFeedReadRepository(
            scenario: activeScenario,
            liveRepository: liveRepository
        )

        NavigationStack {
            FeatureHomeView(
                title: "Book Feed",
                bookFeedRepository: bookFeedRepository,
                bookDetailRepository: bookDetailRepository
            )
            .bookCoverImageClient(coverImageClient)
            .id(activeScenario)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ForEach(ProofScenario.allCases) { scenario in
                            Button(scenario.menuTitle) {
                                self.scenario = scenario
                            }
                        }
                    } label: {
                        Label("Proof", systemImage: "line.3.horizontal.decrease.circle")
                    }
                }
            }
        }
    }

    private var activeScenario: ProofScenario {
        forcedScenario ?? scenario
    }
}

actor ProofBookDetailRepository: BookDetailRepository {
    private let liveRepository: any BookDetailRepository
    private var lastSuccessfulDetails: [String: BookDetail] = [:]

    init(liveRepository: any BookDetailRepository) {
        self.liveRepository = liveRepository
    }

    func fetchBookDetail(id: String) async throws -> BookDetail {
        do {
            let detail = try await liveRepository.fetchBookDetail(id: id)
            lastSuccessfulDetails[id] = detail
            return detail
        } catch {
            if let cachedDetail = lastSuccessfulDetails[id] {
                return cachedDetail
            }

            throw error
        }
    }
}

private enum ProofScenario: String, CaseIterable, Identifiable {
    case loadingProof = "loading-proof"
    case success
    case history
    case empty
    case error
    case retry

    var id: String { rawValue }

    var menuTitle: String {
        switch self {
        case .loadingProof:
            return "Loading"
        case .success:
            return "Success"
        case .history:
            return "History"
        case .empty:
            return "Empty"
        case .error:
            return "Error"
        case .retry:
            return "Retry"
        }
    }
}

private actor ProofBookRepository: BookFeedRepository, BookDetailRepository {
    let scenario: ProofScenario
    let fetchDelayNanoseconds: UInt64
    private var fetchCount = 0

    init(
        scenario: ProofScenario,
        fetchDelayNanoseconds: UInt64
    ) {
        self.scenario = scenario
        self.fetchDelayNanoseconds = fetchDelayNanoseconds
    }

    func fetchBookFeed() async throws -> [BookSummary] {
        fetchCount += 1

        switch scenario {
        case .loadingProof:
            try await Task.sleep(nanoseconds: 5_000_000_000)
            return ProofBooks.feed
        case .success:
            try await Task.sleep(nanoseconds: fetchDelayNanoseconds)
            return ProofBooks.feed
        case .history:
            if fetchCount == 1 {
                try await Task.sleep(nanoseconds: fetchDelayNanoseconds)
                return ProofBooks.feed
            }

            try await Task.sleep(nanoseconds: 350_000_000)
            throw ProofBookFeedError.unavailable
        case .empty:
            try await Task.sleep(nanoseconds: fetchDelayNanoseconds)
            return []
        case .error:
            try await Task.sleep(nanoseconds: fetchDelayNanoseconds)
            throw ProofBookFeedError.unavailable
        case .retry:
            if fetchCount == 1 {
                try await Task.sleep(nanoseconds: 350_000_000)
                throw ProofBookFeedError.unavailable
            }

            try await Task.sleep(nanoseconds: 350_000_000)
            return ProofBooks.feed
        }
    }

    func fetchBookDetail(id: String) async throws -> BookDetail {
        switch scenario {
        case .loadingProof:
            try await Task.sleep(nanoseconds: 5_000_000_000)
            return ProofBooks.detail(id: id)
        case .success, .history, .empty:
            try await Task.sleep(nanoseconds: fetchDelayNanoseconds)
            return ProofBooks.detail(id: id)
        case .error:
            try await Task.sleep(nanoseconds: fetchDelayNanoseconds)
            throw ProofBookFeedError.unavailable
        case .retry:
            if fetchCount <= 1 {
                try await Task.sleep(nanoseconds: 350_000_000)
                throw ProofBookFeedError.unavailable
            }

            try await Task.sleep(nanoseconds: 350_000_000)
            return ProofBooks.detail(id: id)
        }
    }
}

private enum ProofBooks {
    static let feed: [BookSummary] = [
        BookSummary(
            id: "book-1",
            title: "Pragmatic Product Shell",
            subtitle: "Proof-first SampleApp starter",
            priceText: "$19.99",
            coverURL: URL(string: "https://picsum.photos/seed/sampleapp-proof-1/120/180")
        ),
        BookSummary(
            id: "book-2",
            title: "SwiftUI Boundaries",
            subtitle: "AppMain, FeatureHome, CoreDomain",
            priceText: "$23.00",
            coverURL: URL(string: "https://picsum.photos/seed/sampleapp-proof-2/120/180")
        ),
        BookSummary(
            id: "book-3",
            title: "Retry Design",
            subtitle: "Loading and recovery flows",
            priceText: "$17.50",
            coverURL: URL(string: "https://picsum.photos/seed/sampleapp-proof-3/120/180")
        )
    ]
    static func detail(id: String) -> BookDetail {
        BookDetail(
            id: id,
            title: "Pragmatic Product Shell",
            subtitle: "Proof-first SampleApp starter",
            authors: "Platform Cases Team",
            publisher: "SampleApp Press",
            publicationYear: "2026",
            priceText: "$19.99",
            descriptionText: "This detail proof keeps navigation, loading, retry, and cover image pressure in the app path.",
            coverURL: URL(string: "https://picsum.photos/seed/\(id)/240/360")
        )
    }
}

private actor ProofBookFeedReadRepository: BookFeedReadRepository {
    private let scenario: ProofScenario
    private let liveRepository: any BookFeedRepository
    private var lastSuccessfulBooks: [BookSummary]?

    init(
        scenario: ProofScenario,
        liveRepository: any BookFeedRepository
    ) {
        self.scenario = scenario
        self.liveRepository = liveRepository
    }

    func fetchBookFeedRead() async throws -> BookFeed {
        do {
            let books = try await liveRepository.fetchBookFeed()
            lastSuccessfulBooks = books
            return BookFeed(
                books: books,
                source: .live
            )
        } catch {
            if scenario == .error {
                throw error
            }

            if let lastSuccessfulBooks {
                return BookFeed(
                    books: lastSuccessfulBooks,
                    source: .history
                )
            }

            throw error
        }
    }
}

private enum ProofBookFeedError: LocalizedError {
    case unavailable

    var errorDescription: String? {
        switch self {
        case .unavailable:
            return "Feed stub intentionally failed. Switch scenario or retry."
        }
    }
}

private struct ProofLaunchConfiguration {
    let forcedScenario: ProofScenario?
    let initialScenario: ProofScenario
    let fetchDelayNanoseconds: UInt64

    static let current = ProofLaunchConfiguration(
        forcedScenario: ProcessInfo.processInfo.proofScenario,
        initialScenario: ProcessInfo.processInfo.proofScenario ?? .success,
        fetchDelayNanoseconds: ProcessInfo.processInfo.proofFetchDelayNanoseconds ?? 350_000_000
    )
}

private extension ProcessInfo {
    var proofScenario: ProofScenario? {
        value(after: "-sampleapp-proof-scenario")
            .flatMap(ProofScenario.init(rawValue:))
    }

    var proofFetchDelayNanoseconds: UInt64? {
        guard
            let rawValue = value(after: "-sampleapp-proof-fetch-delay-ms"),
            let milliseconds = UInt64(rawValue)
        else {
            return nil
        }

        return milliseconds * 1_000_000
    }

    func value(after flag: String) -> String? {
        guard let index = arguments.firstIndex(of: flag) else {
            return nil
        }

        let nextIndex = arguments.index(after: index)
        guard nextIndex < arguments.endIndex else {
            return nil
        }

        return arguments[nextIndex]
    }
}
