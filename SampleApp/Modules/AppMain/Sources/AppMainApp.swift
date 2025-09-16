//
//  AppMainApp.swift
//  SampleApp
//
//  Created by 박민서 on 9/10/25.
//

import CoreDomain
import FeatureHome
import SwiftUI

@main
struct AppMainApp: App {
    private let bookFeedRepository: any BookFeedRepository

    init() {
        bookFeedRepository = NetworkBookFeedRepository.stubbed()
    }

    var body: some Scene {
        WindowGroup {
            SampleAppRootView(bookFeedRepository: bookFeedRepository)
        }
    }
}

private struct SampleAppRootView: View {
    private let bookFeedRepository: any BookFeedRepository

    init(bookFeedRepository: any BookFeedRepository) {
        self.bookFeedRepository = bookFeedRepository
    }

    var body: some View {
        NavigationStack {
            FeatureHomeView(
                title: "Book Feed",
                bookFeedRepository: bookFeedRepository
            )
        }
    }
}
