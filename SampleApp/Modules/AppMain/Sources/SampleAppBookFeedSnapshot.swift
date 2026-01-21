//
//  SampleAppBookFeedSnapshot.swift
//  SampleApp
//
//  Created by 박민서 on 1/21/26.
//

import CoreDomain
import Foundation

enum SampleAppBookFeedSnapshot {
    static let books: [BookSummary] = [
        BookSummary(
            id: "snapshot-book-1",
            title: "Saved Offline Shell",
            subtitle: "Last successful snapshot",
            priceText: "$19.99",
            coverURL: URL(string: "https://picsum.photos/seed/sampleapp-snapshot-1/120/180")
        ),
        BookSummary(
            id: "snapshot-book-2",
            title: "History First Recovery",
            subtitle: "Fallback source example",
            priceText: "$23.00",
            coverURL: URL(string: "https://picsum.photos/seed/sampleapp-snapshot-2/120/180")
        )
    ]
}
