//
//  FeatureHomeViewModel.swift
//  SampleApp
//
//  Created by 박민서 on 9/9/25.
//

import CoreDomain
import Foundation

public enum FeatureHomeState: Equatable {
    case loading
    case success([BookSummary])
    case empty
    case error(message: String)
}

@MainActor
public final class FeatureHomeViewModel: ObservableObject {
    @Published public private(set) var state: FeatureHomeState = .loading

    private let bookFeedRepository: any BookFeedRepository
    private var didLoad = false

    public init(bookFeedRepository: any BookFeedRepository) {
        self.bookFeedRepository = bookFeedRepository
    }

    public func load() async {
        guard !didLoad else { return }
        didLoad = true
        await reload()
    }

    public func retry() async {
        await reload()
    }

    private func reload() async {
        state = .loading

        do {
            let books = try await bookFeedRepository.fetchBookFeed()
            state = books.isEmpty ? .empty : .success(books)
        } catch {
            state = .error(message: error.userFacingMessage)
        }
    }
}

private extension Error {
    var userFacingMessage: String {
        let localizedMessage = (self as NSError).localizedDescription
        if localizedMessage.isEmpty || localizedMessage == "The operation could not be completed." {
            return "Please check the proof scenario and try again."
        }

        return localizedMessage
    }
}
