//
//  AppMainApp.swift
//  SampleApp
//
//  Created by 박민서 on 9/10/25.
//

import CoreDomain
import FeatureHome
import ObservabilityKit
import SwiftUI

@main
struct AppMainApp: App {
    private let bookFeedRepository: any BookFeedRepository

    init() {
        let observability = Observability(configuration: .o1Baseline)
        bookFeedRepository = NetworkBookFeedRepository.stubbed(observability: observability)

        Task {
            await SampleAppBootstrap.emit(using: observability)
        }
    }

    var body: some Scene {
        WindowGroup {
            SampleAppRootView(bookFeedRepository: bookFeedRepository)
        }
    }
}

enum SampleAppBootstrap {
    static func emit(using observability: Observability) async {
        let context = ObservabilityContext(
            traceID: UUID().uuidString,
            spanID: UUID().uuidString
        )

        await observability.withContext(context) {
            try? await observability.emit(
                ObservabilityEvent(
                    name: "app.bootstrap",
                    subsystem: "com.platform.app",
                    category: "AppMain",
                    attributes: [
                        "result": .string("success")
                    ]
                )
            )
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
