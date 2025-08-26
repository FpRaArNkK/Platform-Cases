import Foundation

public struct EncodingFailure: Error, Sendable {
    public let message: String

    public init(message: String) {
        self.message = message
    }
}
