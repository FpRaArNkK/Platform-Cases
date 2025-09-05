import Foundation

public actor Observability {
    public typealias LineHandler = @Sendable (String) async -> Void

    public enum Failure: Error, Sendable, Equatable {
        case invalidEventName(String)
        case invalidField(String)
        case missingIdentity
        case piiViolation(String)
    }

    public struct Configuration: Sendable, Equatable {
        public enum PIIViolationMode: Sendable, Equatable {
            case strictFail
            case drop
        }

        public var isEnabled: Bool
        public var sampleRate: Double
        public var piiViolationMode: PIIViolationMode
        public var allowlistKeys: Set<String>
        public var denylistPatterns: Set<String>

        public init(
            isEnabled: Bool = true,
            sampleRate: Double = 1.0,
            piiViolationMode: PIIViolationMode = .strictFail,
            allowlistKeys: Set<String> = [],
            denylistPatterns: Set<String> = []
        ) {
            self.isEnabled = isEnabled
            self.sampleRate = min(max(sampleRate, 0.0), 1.0)
            self.piiViolationMode = piiViolationMode
            self.allowlistKeys = allowlistKeys
            self.denylistPatterns = denylistPatterns
        }

        public static var o1Baseline: Configuration {
            Configuration(
                isEnabled: true,
                sampleRate: 1.0,
                piiViolationMode: .strictFail,
                allowlistKeys: [
                    "result",
                    "error.kind",
                    "error.code",
                    "http.method",
                    "http.status_code",
                    "url.host",
                    "url.path_template",
                    "retry.attempt",
                    "cache.hit",
                    "cache.force_refresh",
                    "span.parent_id",
                ],
                denylistPatterns: [
                    "authorization",
                    "cookie",
                    "set-cookie",
                    "token",
                    "access_token",
                    "refresh_token",
                    "password",
                    "secret",
                    "session",
                    "body",
                    "http_body",
                ]
            )
        }
    }

    @TaskLocal
    private static var scopedContext: ObservabilityContext?

    private struct Envelope: Encodable {
        let v: Int
        let ts: String
        let kind: String
        let name: String
        let subsystem: String
        let category: String
        let traceID: String?
        let spanID: String?
        let level: String?
        let attrs: [String: ObservabilityEvent.AttributeValue]?
        let durationMS: Double?

        enum CodingKeys: String, CodingKey {
            case v
            case ts
            case kind
            case name
            case subsystem
            case category
            case traceID = "trace_id"
            case spanID = "span_id"
            case level
            case attrs
            case durationMS = "duration_ms"
        }
    }

    private var configuration: Configuration
    private var samplingCounter: UInt64 = 0
    private let lineHandler: LineHandler
    private let encoder: JSONEncoder
    private let timestampFormatter: ISO8601DateFormatter

    public init(
        configuration: Configuration = .o1Baseline,
        lineHandler: @escaping LineHandler = { _ in }
    ) {
        self.configuration = configuration
        self.lineHandler = lineHandler

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        self.encoder = encoder

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        self.timestampFormatter = formatter
    }

    public func currentConfiguration() -> Configuration {
        configuration
    }

    public func setEnabled(_ enabled: Bool) {
        configuration.isEnabled = enabled
    }

    public func setSampleRate(_ sampleRate: Double) {
        configuration.sampleRate = min(max(sampleRate, 0.0), 1.0)
    }

    public func setPIIViolationMode(_ mode: Configuration.PIIViolationMode) {
        configuration.piiViolationMode = mode
    }

    public func withContext<T>(
        _ context: ObservabilityContext,
        operation: @Sendable () async throws -> T
    ) async rethrows -> T {
        try await Self.$scopedContext.withValue(context) {
            try await operation()
        }
    }

    public static func withContext<T>(
        _ context: ObservabilityContext,
        operation: @Sendable () async throws -> T
    ) async rethrows -> T {
        try await Self.$scopedContext.withValue(context) {
            try await operation()
        }
    }

    @discardableResult
    public func emit(
        _ event: ObservabilityEvent,
        context explicitContext: ObservabilityContext? = nil
    ) async throws -> String? {
        guard configuration.isEnabled else {
            return nil
        }

        guard !Task.isCancelled else {
            return nil
        }

        guard shouldEmitBySampling() else {
            return nil
        }

        let context = explicitContext ?? Self.scopedContext
        if let context {
            guard !context.traceID.isEmpty, !context.spanID.isEmpty else {
                throw Failure.missingIdentity
            }
        }

        try validateEvent(event, context: context)

        let sanitizedAttrs = try sanitizeAttributes(event.attributes)

        let envelope = Envelope(
            v: event.schemaVersion,
            ts: timestampFormatter.string(from: event.timestamp),
            kind: event.kind.rawValue,
            name: event.name,
            subsystem: event.subsystem,
            category: event.category,
            traceID: context?.traceID,
            spanID: context?.spanID,
            level: event.level.rawValue,
            attrs: sanitizedAttrs.isEmpty ? nil : sanitizedAttrs,
            durationMS: event.durationMS
        )

        let data = try encoder.encode(envelope)
        guard let line = String(data: data, encoding: .utf8) else {
            throw Failure.invalidField("json_encoding")
        }

        await lineHandler(line)
        return line
    }

    private func shouldEmitBySampling() -> Bool {
        let rate = configuration.sampleRate
        guard rate > 0 else {
            return false
        }
        guard rate < 1 else {
            return true
        }

        samplingCounter &+= 1
        let bucket = Double(samplingCounter % 10_000) / 10_000
        return bucket < rate
    }

    private func validateEvent(_ event: ObservabilityEvent, context: ObservabilityContext?) throws {
        guard event.schemaVersion > 0 else {
            throw Failure.invalidField("schemaVersion")
        }

        try validateName(event.name)

        guard !event.subsystem.isEmpty else {
            throw Failure.invalidField("subsystem")
        }

        guard !event.category.isEmpty else {
            throw Failure.invalidField("category")
        }

        if event.kind == .metric {
            try validateMetricEvent(event)
            return
        }

        if event.kind == .span {
            guard let context else {
                throw Failure.missingIdentity
            }
            try validateSpanEvent(event, context: context)
        }
    }

    private func validateName(_ name: String) throws {
        let segments = name.split(separator: ".", omittingEmptySubsequences: false)
        guard segments.count == 2 || segments.count == 3 else {
            throw Failure.invalidEventName(name)
        }

        for segment in segments {
            guard segment.range(of: "^[a-z][a-z0-9_]*$", options: .regularExpression) != nil else {
                throw Failure.invalidEventName(name)
            }
        }
    }

    private func sanitizeAttributes(
        _ attributes: [String: ObservabilityEvent.AttributeValue]
    ) throws -> [String: ObservabilityEvent.AttributeValue] {
        var sanitized: [String: ObservabilityEvent.AttributeValue] = [:]

        for (key, value) in attributes {
            let lowered = key.lowercased()
            if configuration.denylistPatterns.contains(where: { lowered.contains($0) }) {
                if configuration.piiViolationMode == .strictFail {
                    throw Failure.piiViolation(key)
                }
                continue
            }

            guard configuration.allowlistKeys.contains(key) else {
                continue
            }

            sanitized[key] = value
        }

        return sanitized
    }

    private func validateMetricEvent(_ event: ObservabilityEvent) throws {
        let isDurationMetric = event.name.hasSuffix("_ms")
        let duration = event.durationMS

        if isDurationMetric {
            guard let duration else {
                throw Failure.invalidField("durationMS.required")
            }
            guard duration >= 0 else {
                throw Failure.invalidField("durationMS.negative")
            }
            return
        }

        guard duration == nil else {
            throw Failure.invalidField("durationMS.unexpected")
        }
    }

    private func validateSpanEvent(
        _ event: ObservabilityEvent,
        context: ObservabilityContext
    ) throws {
        guard let duration = event.durationMS else {
            throw Failure.invalidField("durationMS.required")
        }

        guard duration >= 0 else {
            throw Failure.invalidField("durationMS.negative")
        }

        guard let parentValue = event.attributes["span.parent_id"] else {
            return
        }

        guard case .string(let parentID) = parentValue else {
            throw Failure.invalidField("span.parent_id.type")
        }

        guard !parentID.isEmpty else {
            throw Failure.invalidField("span.parent_id.empty")
        }

        guard parentID != context.spanID else {
            throw Failure.invalidField("span.parent_id.self")
        }
    }
}
