import XCTest

final class ParkingLotTests: XCTestCase {

    private func lot(_ texts: [String]) -> ParkingLot {
        ParkingLot(texts.enumerated().map { Note(id: "id\($0.offset)", text: $0.element) })
    }

    // MARK: - adding

    func testAddingGoesOnTop() {
        let result = lot(["a", "b"]).adding(text: "c")
        XCTAssertEqual(result.notes.map(\.text), ["c", "a", "b"])
    }

    func testAddingTrimsAndIgnoresBlank() {
        XCTAssertEqual(ParkingLot().adding(text: "  hi  ").notes.map(\.text), ["hi"])
        XCTAssertEqual(ParkingLot().adding(text: "   ").notes.count, 0)
        XCTAssertEqual(ParkingLot().adding(text: "").notes.count, 0)
    }

    // MARK: - removing / moving

    func testRemovingDeletesOne() {
        let result = lot(["a", "b", "c"]).removing(id: "id1")
        XCTAssertEqual(result.notes.map(\.text), ["a", "c"])
    }

    func testRemovingUnknownIdIsNoOp() {
        let base = lot(["a"])
        XCTAssertEqual(base.removing(id: "nope"), base)
    }

    func testMovingInsertsBeforeIndex() {
        XCTAssertEqual(lot(["a", "b", "c"]).moving(id: "id0", before: 3).notes.map(\.text),
                       ["b", "c", "a"])
        XCTAssertEqual(lot(["a", "b", "c"]).moving(id: "id2", before: 0).notes.map(\.text),
                       ["c", "a", "b"])
        XCTAssertEqual(lot(["a", "b", "c"]).moving(id: "id1", before: 3).notes.map(\.text),
                       ["a", "c", "b"])
    }

    func testMovingToOwnSlotIsNoOp() {
        let base = lot(["a", "b", "c"])
        // Insert-before the current index, or the slot immediately after, both mean "stay put".
        XCTAssertEqual(base.moving(id: "id1", before: 1), base)
        XCTAssertEqual(base.moving(id: "id1", before: 2), base)
    }

    func testMovingUnknownIdIsNoOp() {
        let base = lot(["a"])
        XCTAssertEqual(base.moving(id: "nope", before: 0), base)
    }

    // MARK: - editing

    func testEditingReplacesTextInPlace() {
        let result = lot(["a", "b", "c"]).editing(id: "id1", text: "beta")
        XCTAssertEqual(result.notes.map(\.text), ["a", "beta", "c"])
    }

    func testEditingKeepsIdAndSlot() {
        let result = lot(["a", "b", "c"]).editing(id: "id1", text: "beta")
        XCTAssertEqual(result.notes[1].id, "id1")
    }

    func testEditingTrims() {
        let result = lot(["a"]).editing(id: "id0", text: "  tidy  ")
        XCTAssertEqual(result.notes.map(\.text), ["tidy"])
    }

    func testEditingBlankIsNoOpKeepsOriginal() {
        let base = lot(["a", "b"])
        XCTAssertEqual(base.editing(id: "id0", text: "   "), base)
        XCTAssertEqual(base.editing(id: "id0", text: ""), base)
    }

    func testEditingUnknownIdIsNoOp() {
        let base = lot(["a"])
        XCTAssertEqual(base.editing(id: "nope", text: "x"), base)
    }

    func testMovingClampsOutOfRangeIndex() {
        XCTAssertEqual(lot(["a", "b", "c"]).moving(id: "id0", before: 99).notes.map(\.text),
                       ["b", "c", "a"])
        XCTAssertEqual(lot(["a", "b", "c"]).moving(id: "id2", before: -4).notes.map(\.text),
                       ["c", "a", "b"])
    }

    // MARK: - counts

    func testCount() {
        XCTAssertEqual(lot(["a", "b", "c"]).count, 3)
        XCTAssertEqual(ParkingLot().count, 0)
    }

    // MARK: - normalization

    func testNormalizeDropsBlankAndTrims() {
        let dirty = ParkingLot([Note(id: "x", text: "  keep  "),
                                Note(id: "y", text: "   "),
                                Note(id: "z", text: "")])
        XCTAssertEqual(dirty.notes.map(\.text), ["keep"])
    }

    func testNormalizeRegeneratesDuplicateIds() {
        let dupes = ParkingLot([Note(id: "same", text: "a"), Note(id: "same", text: "b")])
        XCTAssertEqual(dupes.notes.count, 2)
        XCTAssertNotEqual(dupes.notes[0].id, dupes.notes[1].id)
    }

    func testNoCap() {
        let many = (0..<500).map { Note(id: "id\($0)", text: "n\($0)") }
        XCTAssertEqual(ParkingLot(many).count, 500)
    }

    // MARK: - inserting (undo)

    func testInsertingPutsNoteBackAtIndexWithItsID() {
        let result = lot(["a", "c"]).inserting(Note(id: "b", text: "b"), at: 1)
        XCTAssertEqual(result.notes.map(\.text), ["a", "b", "c"])
        XCTAssertEqual(result.notes[1].id, "b")
    }

    func testInsertingClampsIndex() {
        XCTAssertEqual(lot(["a"]).inserting(Note(id: "z", text: "z"), at: 9).notes.map(\.text), ["a", "z"])
        XCTAssertEqual(lot(["a"]).inserting(Note(id: "z", text: "z"), at: -2).notes.map(\.text), ["z", "a"])
    }

    func testInsertingExistingIDIsNoOp() {
        let base = lot(["a", "b"])
        XCTAssertEqual(base.inserting(Note(id: "id0", text: "again"), at: 0), base)
    }
}
