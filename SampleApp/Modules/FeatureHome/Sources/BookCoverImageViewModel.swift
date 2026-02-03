//
//  BookCoverImageViewModel.swift
//  SampleApp
//
//  Created by 박민서 on 2/3/26.
//

import Foundation
import UIKit

@MainActor
final class BookCoverImageViewModel: ObservableObject {
    enum State {
        case idle
        case loading
        case success(UIImage)
        case failure

        enum Kind: Equatable {
            case idle
            case loading
            case success
            case failure
        }

        var kind: Kind {
            switch self {
            case .idle:
                return .idle
            case .loading:
                return .loading
            case .success:
                return .success
            case .failure:
                return .failure
            }
        }
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var displayedURL: URL?

    private var requestToken = UUID()

    func load(
        url: URL?,
        client: BookCoverImageClient
    ) async {
        let token = UUID()
        requestToken = token

        guard let url else {
            displayedURL = nil
            state = .idle
            return
        }

        displayedURL = nil
        state = .loading

        let data = await client.imageData(for: url)

        guard !Task.isCancelled, requestToken == token else {
            return
        }

        guard
            let data,
            let image = UIImage(data: data)
        else {
            displayedURL = nil
            state = .failure
            return
        }

        displayedURL = url
        state = .success(image)
    }

    func cancelPendingRequest() {
        requestToken = UUID()
        displayedURL = nil
        state = .idle
    }
}
