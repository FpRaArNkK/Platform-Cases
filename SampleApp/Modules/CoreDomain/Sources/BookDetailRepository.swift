//
//  BookDetailRepository.swift
//  SampleApp
//
//  Created by 박민서 on 1/7/26.
//

import Foundation

public protocol BookDetailRepository: Sendable {
    func fetchBookDetail(id: String) async throws -> BookDetail
}
