//
//  BookCoverImageClient.swift
//  SampleApp
//
//  Created by 박민서 on 2/3/26.
//

import Foundation
import SwiftUI

public struct BookCoverImageClient: Sendable {
    public let loadImageData: @Sendable (URL) async -> Data?

    public init(loadImageData: @escaping @Sendable (URL) async -> Data?) {
        self.loadImageData = loadImageData
    }

    public func imageData(for url: URL) async -> Data? {
        await loadImageData(url)
    }

    public static let unconfigured = BookCoverImageClient { _ in
        nil
    }
}

private struct BookCoverImageClientKey: EnvironmentKey {
    static let defaultValue = BookCoverImageClient.unconfigured
}

public extension EnvironmentValues {
    var bookCoverImageClient: BookCoverImageClient {
        get { self[BookCoverImageClientKey.self] }
        set { self[BookCoverImageClientKey.self] = newValue }
    }
}

public extension View {
    func bookCoverImageClient(_ client: BookCoverImageClient) -> some View {
        environment(\.bookCoverImageClient, client)
    }
}
