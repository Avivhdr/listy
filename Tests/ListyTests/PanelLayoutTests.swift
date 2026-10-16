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

    // MARK: - A remembered position

    func testRememberedTopCentreIsWhereTheTopEdgeSits() {
        let f = PanelLayout.frame(size: CGSize(width: 420, height: 200), visible: visible,
                                  topCentre: CGPoint(x: 300, y: 500))
        XCTAssertEqual(PanelLayout.topCentre(of: f), CGPoint(x: 300, y: 500))
    }

    func testRememberedPositionGrowsAroundTheSameCentreLine() {
        let anchor = CGPoint(x: 400, y: 600)
        let narrow = PanelLayout.frame(size: CGSize(width: 420, height: 100), visible: visible, topCentre: anchor)
        let wide = PanelLayout.frame(size: CGSize(width: 600, height: 300), visible: visible, topCentre: anchor)
        XCTAssertEqual(narrow.midX, wide.midX)
        XCTAssertEqual(narrow.maxY, wide.maxY)
    }

    func testHangingOffASideIsPushedBackOnScreen() {
        let size = CGSize(width: 420, height: 200)
        let right = PanelLayout.frame(size: size, visible: visible, topCentre: CGPoint(x: 950, y: 600))
        let left = PanelLayout.frame(size: size, visible: visible, topCentre: CGPoint(x: 20, y: 600))
        XCTAssertEqual(right.maxX, 1000)
        XCTAssertEqual(left.minX, 0)
    }

    func testDraggedLowItMovesUpToFitTheList() {
        let f = PanelLayout.frame(size: CGSize(width: 420, height: 300), visible: visible,
                                  topCentre: CGPoint(x: 500, y: 100))
        XCTAssertEqual(f.minY, 0)
        XCTAssertEqual(f.maxY, 300)
    }

    func testDraggedAboveTheVisibleAreaComesBackDown() {
        let f = PanelLayout.frame(size: CGSize(width: 420, height: 200), visible: visible,
                                  topCentre: CGPoint(x: 500, y: 900))
        XCTAssertEqual(f.maxY, 800)
    }

    func testWiderThanScreenKeepsTheLeadingEdgeOnScreen() {
        let f = PanelLayout.frame(size: CGSize(width: 1200, height: 200), visible: visible,
                                  topCentre: CGPoint(x: 500, y: 600))
        XCTAssertEqual(f.minX, 0)
    }

    func testScreenIndexCountsEdgesAsOnScreen() {
        let screens = [CGRect(x: 0, y: 0, width: 1000, height: 800),
                       CGRect(x: 1000, y: 0, width: 1600, height: 900)]
        XCTAssertEqual(PanelLayout.screenIndex(containing: CGPoint(x: 1800, y: 900), in: screens), 1)
        XCTAssertEqual(PanelLayout.screenIndex(containing: CGPoint(x: 500, y: 400), in: screens), 0)
    }

    func testScreenIndexIsNilOffEveryScreen() {
        let screens = [CGRect(x: 0, y: 0, width: 1000, height: 800)]
        XCTAssertNil(PanelLayout.screenIndex(containing: CGPoint(x: -400, y: 400), in: screens))
    }
}
