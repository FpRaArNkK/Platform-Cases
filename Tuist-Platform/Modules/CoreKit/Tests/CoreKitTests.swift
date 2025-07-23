import XCTest
@testable import CoreKit

final class CoreKitTests: XCTestCase {
    func testGreet() {
        let coreKit = CoreKit()
        XCTAssertEqual(coreKit.greet(), "Hello from CoreKit!")
    }
}
