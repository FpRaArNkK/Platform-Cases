import XCTest
@testable import AppMain

final class AppMainTests: XCTestCase {
    func testHomeTitleUsesFeatureHomeFixtureTitle() {
        XCTAssertEqual(AppMainFixtureContent.homeTitle, "Home Screen")
    }
}
