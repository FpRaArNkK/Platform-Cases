//
//  BookDetailViewModel.swift
//  SampleApp
//
//  Created by 박민서 on 1/8/26.
//

import CoreDomain
import Foundation

public enum BookDetailState: Equatable {
    case loading
    case success(BookDetail)
    case error(message: String)
}

@MainActor
public final class BookDetailViewModel: ObservableObject {
    @Published public private(set) var state: BookDetailState = .loading

    private let bookID: String
    private let bookDetailRepository: any BookDetailRepository
    private var didLoad = false

    public init(
        bookID: String,
        bookDetailRepository: any BookDetailRepository
    ) {
        self.bookID = bookID
        self.bookDetailRepository = bookDetailRepository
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
            let detail = try await bookDetailRepository.fetchBookDetail(id: bookID)
            state = .success(detail)
        } catch {
            state = .error(message: error.userFacingMessage)
        }
    }
}

private extension Error {
    var userFacingMessage: String {
        let localizedMessage = (self as NSError).localizedDescription
        if localizedMessage.isEmpty || localizedMessage == "The operation could not be completed." {
            return "Please try loading this product detail again."
        }

        return localizedMessage
    }
}
