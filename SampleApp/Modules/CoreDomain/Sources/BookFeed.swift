//
//  BookFeed.swift
//  SampleApp
//
//  Created by 박민서 on 1/20/26.
//

import Foundation

public enum BookFeedSource: String, Sendable, Equatable {
    case live
    case history
    case snapshot
}

public struct BookFeed: Sendable, Equatable {
    public let books: [BookSummary]
    public let source: BookFeedSource

    public init(
        books: [BookSummary],
        source: BookFeedSource
    ) {
        self.books = books
        self.source = source
    }

    public var isEmpty: Bool {
        books.isEmpty
    }

    public var isFallback: Bool {
        source != .live
    }
}
