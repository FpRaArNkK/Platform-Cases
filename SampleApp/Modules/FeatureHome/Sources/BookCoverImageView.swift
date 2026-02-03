//
//  BookCoverImageView.swift
//  SampleApp
//
//  Created by 박민서 on 1/10/26.
//

import Foundation
import SwiftUI

struct BookCoverImageView: View {
    @Environment(\.bookCoverImageClient) private var imageClient
    @StateObject private var viewModel = BookCoverImageViewModel()

    let url: URL?
    let width: CGFloat
    let height: CGFloat

    init(
        url: URL?,
        width: CGFloat = 52,
        height: CGFloat = 72
    ) {
        self.url = url
        self.width = width
        self.height = height
    }

    var body: some View {
        Group {
            switch viewModel.state {
            case .idle, .loading:
                placeholder(
                    systemImage: "photo",
                    tint: .secondary
                )

            case .success(let image):
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: width, height: height)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            case .failure:
                placeholder(
                    systemImage: "photo.badge.exclamationmark",
                    tint: .orange
                )
            }
        }
        .task(id: url) {
            await viewModel.load(url: url, client: imageClient)
        }
        .onDisappear {
            viewModel.cancelPendingRequest()
        }
        .frame(width: width, height: height)
        .background(Color(.secondarySystemFill))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func placeholder(
        systemImage: String,
        tint: Color
    ) -> some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color(.secondarySystemFill))
            .overlay {
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(tint)
            }
            .frame(width: width, height: height)
    }
}
