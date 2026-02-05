//
//  SampleAppRuntimeSignal.swift
//  SampleApp
//
//  Created by 박민서 on 2/5/26.
//

import CoreDomain
import Foundation
import ObservabilityKit

protocol SampleAppRuntimeSignalSink: Sendable {
    func record(_ signal: SampleAppRuntimeSignal) async
}

enum SampleAppRuntimeSignal: Equatable {
    case bookCoverImageCacheHit(layer: BookCoverImageCacheLayer)
    case bookCoverImageCacheMiss
    case bookCoverImageCoalescingHit
    case bookCoverImageDiskFallback(reason: BookCoverImageDiskFallbackReason)
    case bookFeedSourceTransition(from: BookFeedSource, to: BookFeedSource)
}

enum BookCoverImageCacheLayer: String, Equatable {
    case memory
    case disk
}

enum BookCoverImageDiskFallbackReason: String, Equatable {
    case corruptedFile = "corrupted_file"
}

actor SampleAppRuntimeSignalEmitter: SampleAppRuntimeSignalSink {
    private let observability: Observability

    init(observability: Observability) {
        self.observability = observability
    }

    func record(_ signal: SampleAppRuntimeSignal) async {
        let context = ObservabilityContext(
            traceID: UUID().uuidString,
            spanID: UUID().uuidString
        )

        await observability.withContext(context) {
            _ = try? await observability.emit(signal.observabilityEvent)
        }
    }
}

private extension SampleAppRuntimeSignal {
    var observabilityEvent: ObservabilityEvent {
        switch self {
        case .bookCoverImageCacheHit(let layer):
            return ObservabilityEvent(
                name: layer == .memory ? "book_cover_image.memory_hit" : "book_cover_image.disk_hit",
                subsystem: "com.platform.app",
                category: "AppRuntimeSignals"
            )

        case .bookCoverImageCacheMiss:
            return ObservabilityEvent(
                name: "book_cover_image.cache_miss",
                subsystem: "com.platform.app",
                category: "AppRuntimeSignals"
            )

        case .bookCoverImageCoalescingHit:
            return ObservabilityEvent(
                name: "book_cover_image.coalescing_hit",
                subsystem: "com.platform.app",
                category: "AppRuntimeSignals"
            )

        case .bookCoverImageDiskFallback:
            return ObservabilityEvent(
                name: "book_cover_image.disk_fallback",
                subsystem: "com.platform.app",
                category: "AppRuntimeSignals"
            )

        case .bookFeedSourceTransition(let from, let to):
            return ObservabilityEvent(
                name: transitionEventName(from: from, to: to),
                subsystem: "com.platform.app",
                category: "AppRuntimeSignals"
            )
        }
    }

    func transitionEventName(
        from: BookFeedSource,
        to: BookFeedSource
    ) -> String {
        switch (from, to) {
        case (.live, .history):
            return "book_feed.live_to_history"
        case (.history, .live):
            return "book_feed.history_to_live"
        case (.live, .live):
            return "book_feed.live_to_live"
        case (.history, .history):
            return "book_feed.history_to_history"
        }
    }
}
