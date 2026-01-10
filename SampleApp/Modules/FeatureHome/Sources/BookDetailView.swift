//
//  BookDetailView.swift
//  SampleApp
//
//  Created by 박민서 on 1/8/26.
//

import CoreDomain
import SwiftUI

public struct BookDetailView: View {
    @StateObject private var viewModel: BookDetailViewModel

    public init(
        bookID: String,
        bookDetailRepository: any BookDetailRepository
    ) {
        _viewModel = StateObject(
            wrappedValue: BookDetailViewModel(
                bookID: bookID,
                bookDetailRepository: bookDetailRepository
            )
        )
    }

    public var body: some View {
        content
            .navigationTitle("Book Detail")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                await viewModel.load()
            }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            ProgressView("Book detail loading...")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()

        case .success(let detail):
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    BookCoverImageView(
                        url: detail.coverURL,
                        width: 140,
                        height: 196
                    )
                    .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: 8) {
                        Text(detail.title)
                            .font(.title2.weight(.bold))

                        if !detail.subtitle.isEmpty {
                            Text(detail.subtitle)
                                .font(.body)
                                .foregroundStyle(.secondary)
                        }

                        Text(detail.priceText)
                            .font(.headline)
                            .foregroundStyle(.blue)
                    }

                    detailSection("Authors", value: detail.authors)
                    detailSection("Publisher", value: detail.publisher)
                    detailSection("Publication Year", value: detail.publicationYear)
                    detailSection("Description", value: detail.descriptionText)
                }
                .padding(20)
            }

        case .error(let message):
            VStack(spacing: 16) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 32))
                    .foregroundStyle(.orange)

                Text("Detail Unavailable")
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

    private func detailSection(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            Text(value.isEmpty ? "-" : value)
                .font(.body)
                .foregroundStyle(.primary)
        }
    }
}
