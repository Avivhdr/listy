import XCTest

final class ConfigTests: XCTestCase {
    func testListCapIsTwenty() {
        XCTAssertEqual(Config.maxLists, 20)
    }
}
