//
//  BookSummary.swift
//  SampleApp
//
//  Created by 박민서 on 9/8/25.
//

import Foundation

public struct BookSummary: Sendable, Identifiable, Equatable, Codable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let priceText: String
    public let coverURL: URL?

    public init(
        id: String,
        title: String,
        subtitle: String,
        priceText: String,
        coverURL: URL? = nil
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.priceText = priceText
        self.coverURL = coverURL
    }
}
