import XCTest

final class PanelLayoutTests: XCTestCase {

    // A 1000x800 visible area starting at (0, 0).
    private let visible = CGRect(x: 0, y: 0, width: 1000, height: 800)

    func testCentredHorizontally() {
        let f = PanelLayout.frame(size: CGSize(width: 420, height: 200), visible: visible)
        XCTAssertEqual(f.midX, 500)
    }

    func testTopEdgeIsFixedWhateverTheHeight() {
        let short = PanelLayout.frame(size: CGSize(width: 420, height: 100), visible: visible)
        let tall = PanelLayout.frame(size: CGSize(width: 420, height: 400), visible: visible)
        XCTAssertEqual(short.maxY, tall.maxY)
        XCTAssertEqual(short.maxY, 800 - 800 * PanelLayout.topFraction, accuracy: 1)
    }

    func testRespectsScreenOrigin() {
        let second = CGRect(x: 1000, y: -300, width: 1600, height: 900)
        let f = PanelLayout.frame(size: CGSize(width: 600, height: 200), visible: second)
        XCTAssertEqual(f.midX, second.midX)
        XCTAssertEqual(f.maxY, second.maxY - 900 * PanelLayout.topFraction, accuracy: 1)
    }

    func testTooTallMovesUpToStayOnScreen() {
        let f = PanelLayout.frame(size: CGSize(width: 420, height: 700), visible: visible)
        XCTAssertEqual(f.minY, 0)
        XCTAssertEqual(f.maxY, 700)
    }

    func testTallerThanScreenKeepsTopOnScreen() {
        let f = PanelLayout.frame(size: CGSize(width: 420, height: 1000), visible: visible)
        XCTAssertEqual(f.maxY, 800)
    }

    func testMaxListHeightIsHalfTheVisibleHeight() {
        XCTAssertEqual(PanelLayout.maxListHeight(visible: visible), 400)
    }
}
