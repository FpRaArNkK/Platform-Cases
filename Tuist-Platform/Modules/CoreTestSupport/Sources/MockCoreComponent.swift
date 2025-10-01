import Foundation

/// 호출 횟수와 입력값을 기록하는 test double.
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
