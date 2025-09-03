import Foundation

public struct ObservabilityEvent: Sendable, Equatable {
    public enum Kind: String, Sendable {
        case log
        case metric
        case span
    }

    public enum Level: String, Sendable {
        case debug
        case info
        case warn
        case error
    }

    public enum AttributeValue: Sendable, Equatable, Encodable {
        case string(String)
        case number(Double)
        case bool(Bool)

        public func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            switch self {
            case .string(let value):
                try container.encode(value)
            case .number(let value):
                try container.encode(value)
            case .bool(let value):
                try container.encode(value)
            }
        }
    }

    public let schemaVersion: Int
    public let timestamp: Date
    public let kind: Kind
    public let name: String
    public let subsystem: String
    public let category: String
    public let level: Level
    public let attributes: [String: AttributeValue]
    public let durationMS: Double?

    public init(
        schemaVersion: Int = 1,
        timestamp: Date = Date(),
        kind: Kind = .log,
        name: String,
        subsystem: String,
        category: String,
        level: Level = .info,
        attributes: [String: AttributeValue] = [:],
        durationMS: Double? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.timestamp = timestamp
        self.kind = kind
        self.name = name
        self.subsystem = subsystem
        self.category = category
        self.level = level
        self.attributes = attributes
        self.durationMS = durationMS
    }
}
