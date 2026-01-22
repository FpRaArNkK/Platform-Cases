//
//  FeatureHomeView.swift
//  SampleApp
//
//  Created by 박민서 on 9/9/25.
//

import CoreDomain
import SwiftUI

public struct FeatureHomeView: View {
    @StateObject private var viewModel: FeatureHomeViewModel
    private let title: String
    private let bookDetailRepository: any BookDetailRepository

    public init(
        title: String = "Book Feed",
        bookFeedRepository: any BookFeedReadRepository,
        bookDetailRepository: any BookDetailRepository
    ) {
        self.title = title
        self.bookDetailRepository = bookDetailRepository
        _viewModel = StateObject(
            wrappedValue: FeatureHomeViewModel(bookFeedRepository: bookFeedRepository)
        )
    }

    public var body: some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.large)
            .task {
                await viewModel.load()
            }
            .refreshable {
                await viewModel.refresh()
            }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            ProgressView("Book feed loading...")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()

        case .success(let feed):
            VStack(spacing: 0) {
                sourceBanner(for: feed.source)

                List(feed.books) { book in
                    NavigationLink {
                        BookDetailView(
                            bookID: book.id,
                            bookDetailRepository: bookDetailRepository
                        )
                    } label: {
                        BookSummaryRow(book: book)
                    }
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
                }
                .listStyle(.plain)
            }

        case .empty(let source):
            VStack(spacing: 16) {
                sourceBanner(for: source)

                Image(systemName: "books.vertical")
                    .font(.system(size: 32))
                    .foregroundStyle(.secondary)

                Text("No Books Yet")
                    .font(.title3.weight(.semibold))

                Text(source.emptyDescription)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .error(let message):
            VStack(spacing: 16) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 32))
                    .foregroundStyle(.orange)

                Text("Feed Unavailable")
                    .font(.title3.weight(.semibold))

                Text(message)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Button("Retry") {
                    Task {
                        await viewModel.retry()
                    }
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func sourceBanner(for source: BookFeedSource) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: source.iconName)
                .font(.footnote.weight(.semibold))

            VStack(alignment: .leading, spacing: 2) {
                Text(source.title)
                    .font(.footnote.weight(.semibold))

                Text(source.subtitle)
                    .font(.caption)
            }

            Spacer(minLength: 12)

            if source != .live {
                Button("Retry Live") {
                    Task {
                        await viewModel.refresh()
                    }
                }
                .font(.footnote.weight(.semibold))
                .buttonStyle(.borderless)
            }
        }
        .foregroundStyle(source.tint)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(source.backgroundTint)
    }
}

private extension BookFeedSource {
    var title: String {
        switch self {
        case .live:
            return "Live source"
        case .history:
            return "Saved history"
        case .snapshot:
            return "Starter snapshot"
        }
    }

    var subtitle: String {
        switch self {
        case .live:
            return "You're reading the latest network result."
        case .history:
            return "The app kept the last successful feed while live data is unavailable."
        case .snapshot:
            return "The app is showing bundled starter data until live data comes back."
        }
    }

    var iconName: String {
        switch self {
        case .live:
            return "dot.radiowaves.left.and.right"
        case .history:
            return "clock.arrow.circlepath"
        case .snapshot:
            return "shippingbox"
        }
    }

    var tint: Color {
        switch self {
        case .live:
            return .blue
        case .history:
            return .orange
        case .snapshot:
            return .secondary
        }
    }

    var backgroundTint: Color {
        switch self {
        case .live:
            return Color.blue.opacity(0.08)
        case .history:
            return Color.orange.opacity(0.12)
        case .snapshot:
            return Color.secondary.opacity(0.12)
        }
    }

    var emptyDescription: String {
        switch self {
        case .live:
            return "Change proof scenario or retry after refreshing the feed."
        case .history:
            return "The saved feed is empty. Retry when live data is available again."
        case .snapshot:
            return "The starter snapshot is empty. Retry when live data is available."
        }
    }
}
