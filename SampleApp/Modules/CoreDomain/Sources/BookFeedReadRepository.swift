//
//  BookFeedReadRepository.swift
//  SampleApp
//
//  Created by 박민서 on 1/20/26.
//

import Foundation

public protocol BookFeedReadRepository: Sendable {
    func fetchBookFeedRead() async throws -> BookFeed
}
