//
//  BookDetail.swift
//  SampleApp
//
//  Created by 박민서 on 1/7/26.
//

import Foundation

public struct BookDetail: Sendable, Identifiable, Equatable, Codable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let authors: String
    public let publisher: String
    public let publicationYear: String
    public let priceText: String
    public let descriptionText: String
    public let coverURL: URL?

    public init(
        id: String,
        title: String,
        subtitle: String,
        authors: String,
        publisher: String,
        publicationYear: String,
        priceText: String,
        descriptionText: String,
        coverURL: URL? = nil
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.authors = authors
        self.publisher = publisher
        self.publicationYear = publicationYear
        self.priceText = priceText
        self.descriptionText = descriptionText
        self.coverURL = coverURL
    }
}
