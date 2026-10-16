import XCTest

final class ListSelectionTests: XCTestCase {

    func testDownFromFieldEntersFirstRow() {
        XCTAssertEqual(ListSelection.field.down(count: 3), .row(0))
    }

    func testDownFromFieldWithNoRowsStays() {
        XCTAssertEqual(ListSelection.field.down(count: 0), .field)
    }

    func testDownStopsAtLastRow() {
        XCTAssertEqual(ListSelection.row(1).down(count: 3), .row(2))
        XCTAssertEqual(ListSelection.row(2).down(count: 3), .row(2))
    }

    func testUpFromFirstRowReturnsToField() {
        XCTAssertEqual(ListSelection.row(0).up(count: 3), .field)
        XCTAssertEqual(ListSelection.row(2).up(count: 3), .row(1))
        XCTAssertEqual(ListSelection.field.up(count: 3), .field)
    }

    func testAfterRemovalStaysOnIndexOrStepsBack() {
        XCTAssertEqual(ListSelection.row(1).afterRemoval(remaining: 3), .row(1))
        XCTAssertEqual(ListSelection.row(3).afterRemoval(remaining: 3), .row(2))
        XCTAssertEqual(ListSelection.row(0).afterRemoval(remaining: 0), .field)
        XCTAssertEqual(ListSelection.field.afterRemoval(remaining: 2), .field)
    }

    func testClamped() {
        XCTAssertEqual(ListSelection.row(9).clamped(count: 2), .row(1))
        XCTAssertEqual(ListSelection.row(0).clamped(count: 0), .field)
    }
}
