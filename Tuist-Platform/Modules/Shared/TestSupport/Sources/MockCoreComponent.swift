import Foundation

/// CoreKit 테스트용 Mock 컴포넌트
public final class MockCoreComponent {
    public var callCount: Int = 0
    public var lastInput: String?

    public init() {}

    public func performAction(input: String) -> String {
        callCount += 1
        lastInput = input
        return "Mock: \(input)"
    }
}
