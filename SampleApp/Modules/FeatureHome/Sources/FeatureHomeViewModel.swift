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
    case success(BookFeed)
    case empty(source: BookFeedSource)
    case error(message: String)
}

@MainActor
public final class FeatureHomeViewModel: ObservableObject {
    @Published public private(set) var state: FeatureHomeState = .loading

    private let bookFeedRepository: any BookFeedReadRepository
    private var didLoad = false

    public init(bookFeedRepository: any BookFeedReadRepository) {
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

    public func refresh() async {
        await reload()
    }

    private func reload() async {
        state = .loading

        do {
            let feed = try await bookFeedRepository.fetchBookFeedRead()
            state = feed.isEmpty ? .empty(source: feed.source) : .success(feed)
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
