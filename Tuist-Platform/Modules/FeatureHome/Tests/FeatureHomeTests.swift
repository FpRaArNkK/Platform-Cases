import XCTest
@testable import FeatureHome

final class FeatureHomeTests: XCTestCase {
    func testTitle() {
        let feature = FeatureHome()
        XCTAssertEqual(feature.title(), "Home Screen")
    }
}
