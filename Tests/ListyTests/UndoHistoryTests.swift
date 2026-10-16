import XCTest

final class UndoHistoryTests: XCTestCase {

    private func entry(_ id: String) -> RemovedNote {
        RemovedNote(note: Note(id: id, text: id), listID: "L", index: 0)
    }

    func testPopsNewestFirst() {
        let h = UndoHistory().pushing(entry("a")).pushing(entry("b"))
        let first = h.popping()
        XCTAssertEqual(first?.entry.note.id, "b")
        XCTAssertEqual(first?.history.popping()?.entry.note.id, "a")
    }

    func testEmptyPopsNil() {
        XCTAssertNil(UndoHistory().popping())
        XCTAssertTrue(UndoHistory().isEmpty)
    }

    func testForgetsOldestPastLimit() {
        var h = UndoHistory()
        for i in 0..<(UndoHistory.limit + 3) { h = h.pushing(entry("n\(i)")) }
        XCTAssertEqual(h.removed.count, UndoHistory.limit)
        XCTAssertEqual(h.removed.first?.note.id, "n3")
    }
}
