//
//  AppMainApp.swift
//  SampleApp
//
//  Created by 박민서 on 9/10/25.
//

import CoreDomain
import FeatureHome
import SwiftUI

@main
struct AppMainApp: App {
    var body: some Scene {
        WindowGroup {
            SampleAppRootView()
        }
    }
}

private struct SampleAppRootView: View {
    @State private var scenario: ProofScenario = .success

    var body: some View {
        NavigationStack {
            FeatureHomeView(
                title: "Book Feed",
                bookFeedRepository: StubBookFeedRepository(scenario: scenario)
            )
            .id(scenario)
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
}

private enum ProofScenario: String, CaseIterable, Identifiable {
    case success
    case empty
    case error

    var id: String { rawValue }

    var menuTitle: String {
        switch self {
        case .success:
            return "Success"
        case .empty:
            return "Empty"
        case .error:
            return "Error"
        }
    }
}

private struct StubBookFeedRepository: BookFeedRepository {
    let scenario: ProofScenario

    func fetchBookFeed() async throws -> [BookSummary] {
        try await Task.sleep(nanoseconds: 350_000_000)

        switch scenario {
        case .success:
            return [
                BookSummary(
                    id: "book-1",
                    title: "Pragmatic Product Shell",
                    subtitle: "Proof-first SampleApp starter",
                    priceText: "$19.99"
                ),
                BookSummary(
                    id: "book-2",
                    title: "SwiftUI Boundaries",
                    subtitle: "AppMain, FeatureHome, CoreDomain",
                    priceText: "$23.00"
                ),
                BookSummary(
                    id: "book-3",
                    title: "Retry Design",
                    subtitle: "Loading and recovery flows",
                    priceText: "$17.50"
                )
            ]

        case .empty:
            return []

        case .error:
            throw StubBookFeedError.unavailable
        }
    }
}

private enum StubBookFeedError: LocalizedError {
    case unavailable

    var errorDescription: String? {
        switch self {
        case .unavailable:
            return "Feed stub intentionally failed. Switch scenario or retry."
        }
    }
}
