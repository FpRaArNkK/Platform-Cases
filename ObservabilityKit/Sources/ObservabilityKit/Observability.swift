import Foundation

/// Validates, filters, and serializes observability records into a single JSON line.
public actor Observability {
    /// Receives the serialized envelope after validation and policy filtering succeed.
    public typealias LineHandler = @Sendable (String) async -> Void

    public enum Failure: Error, Sendable, Equatable {
        case invalidEventName(String)
        case invalidField(String)
        case missingIdentity
        case piiViolation(String)
    }

    /// Runtime policy that controls emission, sampling, and attribute filtering.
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

        /// Default schema and filtering policy used by the current package contract.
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

    private struct EncodedEnvelope: Encodable {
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

    /// Applies trace and span identity to emissions created inside the async operation scope.
    public func withContext<T>(
        _ context: ObservabilityContext,
        operation: @Sendable () async throws -> T
    ) async rethrows -> T {
        try await Self.$scopedContext.withValue(context) {
            try await operation()
        }
    }

    /// Applies trace and span identity to emissions created inside the async operation scope.
    public static func withContext<T>(
        _ context: ObservabilityContext,
        operation: @Sendable () async throws -> T
    ) async rethrows -> T {
        try await Self.$scopedContext.withValue(context) {
            try await operation()
        }
    }

    /// Returns the serialized JSON line unless emission is disabled, cancelled, or sampled out.
    @discardableResult
    public func emit(
        _ record: ObservabilityEvent,
        context explicitContext: ObservabilityContext? = nil
    ) async throws -> String? {
        guard configuration.isEnabled else {
            return nil
        }

        guard !Task.isCancelled else {
            return nil
        }

        guard passesSamplingGate() else {
            return nil
        }

        let resolvedContext = explicitContext ?? Self.scopedContext
        if let resolvedContext {
            guard !resolvedContext.traceID.isEmpty, !resolvedContext.spanID.isEmpty else {
                throw Failure.missingIdentity
            }
        }

        try validateEmissionInput(record, context: resolvedContext)

        let filteredAttributes = try filterAllowedAttributes(record.attributes)

        let encodedEnvelope = EncodedEnvelope(
            v: record.schemaVersion,
            ts: timestampFormatter.string(from: record.timestamp),
            kind: record.kind.rawValue,
            name: record.name,
            subsystem: record.subsystem,
            category: record.category,
            traceID: resolvedContext?.traceID,
            spanID: resolvedContext?.spanID,
            level: record.level.rawValue,
            attrs: filteredAttributes.isEmpty ? nil : filteredAttributes,
            durationMS: record.durationMS
        )

        let encodedData = try encoder.encode(encodedEnvelope)
        guard let serializedLine = String(data: encodedData, encoding: .utf8) else {
            throw Failure.invalidField("json_encoding")
        }

        await lineHandler(serializedLine)
        return serializedLine
    }

    private func passesSamplingGate() -> Bool {
        let rate = configuration.sampleRate
        guard rate > 0 else {
            return false
        }
        guard rate < 1 else {
            return true
        }

        samplingCounter &+= 1
        let sampleBucket = Double(samplingCounter % 10_000) / 10_000
        return sampleBucket < rate
    }

    private func validateEmissionInput(
        _ record: ObservabilityEvent,
        context: ObservabilityContext?
    ) throws {
        guard record.schemaVersion > 0 else {
            throw Failure.invalidField("schemaVersion")
        }

        try validateEventName(record.name)

        guard !record.subsystem.isEmpty else {
            throw Failure.invalidField("subsystem")
        }

        guard !record.category.isEmpty else {
            throw Failure.invalidField("category")
        }

        if record.kind == .metric {
            try validateMetricEvent(record)
            return
        }

        if record.kind == .span {
            guard let context else {
                throw Failure.missingIdentity
            }
            try validateSpanEvent(record, context: context)
        }
    }

    private func validateEventName(_ name: String) throws {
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

    private func filterAllowedAttributes(
        _ attributes: [String: ObservabilityEvent.AttributeValue]
    ) throws -> [String: ObservabilityEvent.AttributeValue] {
        var filteredAttributes: [String: ObservabilityEvent.AttributeValue] = [:]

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

            filteredAttributes[key] = value
        }

        return filteredAttributes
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
