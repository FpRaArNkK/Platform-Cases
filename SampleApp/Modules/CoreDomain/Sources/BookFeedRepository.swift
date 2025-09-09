//
//  BookFeedRepository.swift
//  SampleApp
//
//  Created by 박민서 on 9/8/25.
//

import Foundation

public protocol BookFeedRepository: Sendable {
    func fetchBookFeed() async throws -> [BookSummary]
}
