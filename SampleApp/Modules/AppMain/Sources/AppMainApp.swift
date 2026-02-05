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
    private let bookFeedRepository: any BookFeedReadRepository
    private let bookDetailRepository: any BookDetailRepository
    private let coverImageClient: BookCoverImageClient

    init() {
        let observability = Observability(configuration: .o1Baseline)
        let runtimeSignalEmitter = SampleAppRuntimeSignalEmitter(observability: observability)
        let liveRepository = NetworkBookFeedRepository.stubbed(observability: observability)
        let coverImagePipeline = BookCoverImagePipeline(runtimeSignalSink: runtimeSignalEmitter)
        let detailRepository = OfflineBookDetailRepository(
            liveRepository: liveRepository,
            cacheStore: UserDefaultsBookDetailCacheStore()
        )
        bookFeedRepository = OfflineBookFeedRepository(
            liveRepository: liveRepository,
            historyStore: UserDefaultsBookFeedHistoryStore(),
            runtimeSignalSink: runtimeSignalEmitter
        )
        bookDetailRepository = detailRepository
        coverImageClient = BookCoverImageClient { url in
            await coverImagePipeline.loadImageData(from: url)
        }

        Task {
            await SampleAppBootstrap.emit(using: observability)
        }
    }

    var body: some Scene {
        WindowGroup {
            SampleAppRootView(
                bookFeedRepository: bookFeedRepository,
                bookDetailRepository: bookDetailRepository,
                coverImageClient: coverImageClient
            )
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
    private let bookFeedRepository: any BookFeedReadRepository
    private let bookDetailRepository: any BookDetailRepository
    private let coverImageClient: BookCoverImageClient

    init(
        bookFeedRepository: any BookFeedReadRepository,
        bookDetailRepository: any BookDetailRepository,
        coverImageClient: BookCoverImageClient
    ) {
        self.bookFeedRepository = bookFeedRepository
        self.bookDetailRepository = bookDetailRepository
        self.coverImageClient = coverImageClient
    }

    var body: some View {
        NavigationStack {
            FeatureHomeView(
                title: "Book Feed",
                bookFeedRepository: bookFeedRepository,
                bookDetailRepository: bookDetailRepository
            )
            .bookCoverImageClient(coverImageClient)
        }
    }
}
