//
//  SampleAppRuntimeSignalEmitterTests.swift
//  SampleApp
//
//  Created by 박민서 on 2/5/26.
//

import Foundation
import ObservabilityKit
import XCTest
@testable import AppMain

final class SampleAppRuntimeSignalEmitterTests: XCTestCase {
    func testRecordMapsImageSignalsToAllowedObservabilityEvents() async throws {
        let recorder = ObservabilityLineRecorder()
        let emitter = SampleAppRuntimeSignalEmitter(
            observability: makeObservability(recorder: recorder)
        )

        await emitter.record(.bookCoverImageCacheHit(layer: .memory))
        await emitter.record(.bookCoverImageCacheMiss)
        await emitter.record(.bookCoverImageCoalescingHit)
        await emitter.record(.bookCoverImageDiskFallback(reason: .corruptedFile))

        let events = try await recorder.decodedEvents()

        XCTAssertEqual(
            events.map(\.name),
            [
                "book_cover_image.memory_hit",
                "book_cover_image.cache_miss",
                "book_cover_image.coalescing_hit",
                "book_cover_image.disk_fallback"
            ]
        )
        XCTAssertNil(events[0].attrs?["title"])
    }

    func testRecordMapsSourceTransitionToAllowedObservabilityEvent() async throws {
        let recorder = ObservabilityLineRecorder()
        let emitter = SampleAppRuntimeSignalEmitter(
            observability: makeObservability(recorder: recorder)
        )

        await emitter.record(.bookFeedSourceTransition(from: .live, to: .history))

        let events = try await recorder.decodedEvents()

        XCTAssertEqual(events.map(\.name), ["book_feed.live_to_history"])
        XCTAssertEqual(events[0].category, "AppRuntimeSignals")
    }

    private func makeObservability(recorder: ObservabilityLineRecorder) -> Observability {
        Observability(configuration: .o1Baseline) { line in
            await recorder.record(line)
        }
    }
}

private actor ObservabilityLineRecorder {
    private var lines: [String] = []

    func record(_ line: String) {
        lines.append(line)
    }

    func decodedEvents() throws -> [CapturedObservabilityEvent] {
        try lines.map(CapturedObservabilityEvent.decode)
    }
}

private struct CapturedObservabilityEvent: Decodable, Equatable {
    let name: String
    let subsystem: String
    let category: String
    let traceID: String?
    let spanID: String?
    let attrs: [String: CapturedObservabilityValue]?

    enum CodingKeys: String, CodingKey {
        case name
        case subsystem
        case category
        case traceID = "trace_id"
        case spanID = "span_id"
        case attrs
    }

    static func decode(_ line: String) throws -> CapturedObservabilityEvent {
        try JSONDecoder().decode(
            CapturedObservabilityEvent.self,
            from: Data(line.utf8)
        )
    }
}

private enum CapturedObservabilityValue: Decodable, Equatable {
    case string(String)
    case number(Double)
    case bool(Bool)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        if let value = try? container.decode(String.self) {
            self = .string(value)
            return
        }

        if let value = try? container.decode(Double.self) {
            self = .number(value)
            return
        }

        if let value = try? container.decode(Bool.self) {
            self = .bool(value)
            return
        }

        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Unsupported value"
        )
    }
}
