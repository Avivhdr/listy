import XCTest

// The pure Model/ sources are compiled into this test bundle, so the types are referenced
// without importing the app module.

final class NoteListTests: XCTestCase {

    private func list(id: String = "L", name: String = "Work", _ texts: [String]) -> NoteList {
        NoteList(id: id, name: name,
                 lot: ParkingLot(texts.enumerated().map { Note(id: "n\($0.offset)", text: $0.element) }))
    }

    // MARK: - Identity & construction

    func testInitTrimsNameAndKeepsID() {
        let l = NoteList(id: "abc", name: "  Deep work  ")
        XCTAssertEqual(l.id, "abc")
        XCTAssertEqual(l.name, "Deep work")
    }

    func testEmptyIDIsReplaced() {
        XCTAssertFalse(NoteList(id: "", name: "x").id.isEmpty)
    }

    // MARK: - Accent (a single-glyph emoji tag)

    func testAccentKeepsSingleGlyph() {
        XCTAssertEqual(NoteList(name: "x", accent: "💼").accent, "💼")
    }

    func testAccentTruncatesToOneGlyph() {
        XCTAssertEqual(NoteList(name: "x", accent: "💼🏠📚").accent, "💼")
    }

    func testBlankAccentBecomesNil() {
        XCTAssertNil(NoteList(name: "x", accent: "   ").accent)
        XCTAssertNil(NoteList(name: "x", accent: "").accent)
    }

    func testWithAccentSetsAndClears() {
        let l = NoteList(name: "x")
        XCTAssertEqual(l.withAccent("🔥").accent, "🔥")
        XCTAssertNil(l.withAccent("🔥").withAccent(nil).accent)
    }

    // MARK: - Rename

    func testRenamedChangesName() {
        XCTAssertEqual(list(["a"]).renamed(to: "Reading").name, "Reading")
    }

    func testRenamedBlankKeepsOldName() {
        let base = list(name: "Work", ["a"])
        XCTAssertEqual(base.renamed(to: "   ").name, "Work")
        XCTAssertEqual(base.renamed(to: "").name, "Work")
    }

    func testRenamedKeepsIDAccentAndNotes() {
        let base = NoteList(id: "L", name: "Work", accent: "💼",
                            lot: ParkingLot([Note(id: "n0", text: "a")]))
        let renamed = base.renamed(to: "Home")
        XCTAssertEqual(renamed.id, "L")
        XCTAssertEqual(renamed.accent, "💼")
        XCTAssertEqual(renamed.notes.map(\.text), ["a"])
    }

    // MARK: - Note operations delegate to the lot

    func testAddingGoesOnTop() {
        XCTAssertEqual(list(["a"]).adding(text: "b").notes.map(\.text), ["b", "a"])
    }

    func testRemovingDeletesOne() {
        XCTAssertEqual(list(["a", "b"]).removing(id: "n0").notes.map(\.text), ["b"])
    }

    func testEditingReplacesText() {
        XCTAssertEqual(list(["a", "b"]).editing(id: "n1", text: "beta").notes.map(\.text), ["a", "beta"])
    }

    func testMovingReorders() {
        XCTAssertEqual(list(["a", "b", "c"]).moving(id: "n0", before: 3).notes.map(\.text),
                       ["b", "c", "a"])
    }

    func testMutationKeepsIdentity() {
        let moved = NoteList(id: "L", name: "Work", accent: "💼",
                             lot: ParkingLot([Note(id: "n0", text: "a")])).adding(text: "b")
        XCTAssertEqual(moved.id, "L")
        XCTAssertEqual(moved.name, "Work")
        XCTAssertEqual(moved.accent, "💼")
    }

    func testCount() {
        XCTAssertEqual(list(["a", "b", "c"]).count, 3)
    }

    // MARK: - Copy text

    func testCopyTextIsOneBulletPerNoteInListOrder() {
        XCTAssertEqual(list(["Buy milk", "Call Dana", "Ship it"]).copyText,
                       "- Buy milk\n- Call Dana\n- Ship it")
    }

    func testCopyTextFollowsReorder() {
        XCTAssertEqual(list(["a", "b"]).moving(id: "n1", before: 0).copyText, "- b\n- a")
    }

    func testCopyTextOfEmptyListIsEmpty() {
        XCTAssertEqual(list([]).copyText, "")
    }
}
