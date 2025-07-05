import XCTest
@testable import CoreKit
import TestSupport

final class CoreKitTests: XCTestCase {
    func testGreet() {
        let coreKit = CoreKit()
        XCTAssertEqual(coreKit.greet(), "Hello from CoreKit!")
    }

    func testWithTestSupport() {
        let mock = MockCoreComponent()
        let result = mock.performAction(input: "test")

        XCTAssertEqual(mock.callCount, 1)
        XCTAssertEqual(mock.lastInput, "test")
        XCTAssertEqual(result, "Mock: test")
    }

    func testHelperRandomString() {
        let randomStr = TestHelper.randomString(length: 5)
        XCTAssertEqual(randomStr.count, 5)
    }
}
