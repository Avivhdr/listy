import XCTest

final class NotebookTests: XCTestCase {

    private func list(id: String, name: String, accent: String? = nil, _ texts: [String]) -> NoteList {
        NoteList(id: id, name: name, accent: accent,
                 lot: ParkingLot(texts.enumerated().map { Note(id: "\(id)-\($0.offset)", text: $0.element) }))
    }

    private func book(_ lists: [NoteList], active: String? = nil) -> Notebook {
        Notebook(lists: lists, activeListID: active)
    }

    // MARK: - Construction & invariants

    func testEmptyInputGetsOneList() {
        let b = Notebook(lists: [])
        XCTAssertEqual(b.lists.count, 1)
        XCTAssertEqual(b.activeListID, b.lists[0].id)
    }

    func testActiveDefaultsToFirstWhenUnset() {
        let b = book([list(id: "A", name: "1", ["x"]), list(id: "B", name: "2", ["y"])])
        XCTAssertEqual(b.activeListID, "A")
    }

    func testDanglingActiveFallsBackToFirst() {
        let b = book([list(id: "A", name: "1", ["x"])], active: "nope")
        XCTAssertEqual(b.activeListID, "A")
    }

    func testDuplicateListIDsAreRegenerated() {
        let b = book([list(id: "same", name: "1", ["x"]), list(id: "same", name: "2", ["y"])])
        XCTAssertNotEqual(b.lists[0].id, b.lists[1].id)
    }

    func testNoteIDsAreUniqueAcrossLists() {
        // Both lists hand-built with a colliding note id "dup".
        let a = NoteList(id: "A", name: "1", lot: ParkingLot([Note(id: "dup", text: "x")]))
        let c = NoteList(id: "B", name: "2", lot: ParkingLot([Note(id: "dup", text: "y")]))
        let b = book([a, c])
        let ids = b.lists.flatMap { $0.notes.map(\.id) }
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    // MARK: - Active selection

    func testActivating() {
        let b = book([list(id: "A", name: "1", ["x"]), list(id: "B", name: "2", ["y"])])
        XCTAssertEqual(b.activating(id: "B").activeListID, "B")
    }

    func testActivatingUnknownIsNoOp() {
        let b = book([list(id: "A", name: "1", ["x"])])
        XCTAssertEqual(b.activating(id: "nope"), b)
    }

    // MARK: - Add / reorder lists

    func testAddingListAppendsAndActivates() {
        let b = book([list(id: "A", name: "1", ["x"])]).addingList(named: "Home", accent: "🏠")
        XCTAssertEqual(b.lists.count, 2)
        XCTAssertEqual(b.lists.last?.name, "Home")
        XCTAssertEqual(b.lists.last?.accent, "🏠")
        XCTAssertEqual(b.activeListID, b.lists.last?.id)
    }

    func testAddingDuplicateNameIsAllowed() {
        let b = book([list(id: "A", name: "Sep 3", ["x"])]).addingList(named: "Sep 3")
        XCTAssertEqual(b.lists.map(\.name), ["Sep 3", "Sep 3"])
    }

    func testAddingListRespectsCap() {
        var b = book([list(id: "A", name: "1", ["x"])])
        while b.lists.count < Config.maxLists { b = b.addingList(named: "n") }
        let atCap = b
        XCTAssertEqual(b.lists.count, Config.maxLists)
        XCTAssertEqual(atCap.addingList(named: "one too many"), atCap)
    }

    func testMovingListReorders() {
        let b = book([list(id: "A", name: "1", ["x"]),
                      list(id: "B", name: "2", ["y"]),
                      list(id: "C", name: "3", ["z"])])
        XCTAssertEqual(b.movingList(id: "A", before: 3).lists.map(\.id), ["B", "C", "A"])
        XCTAssertEqual(b.movingList(id: "C", before: 0).lists.map(\.id), ["C", "A", "B"])
    }

    func testMovingListKeepsActive() {
        let b = book([list(id: "A", name: "1", ["x"]), list(id: "B", name: "2", ["y"])], active: "B")
        XCTAssertEqual(b.movingList(id: "B", before: 0).activeListID, "B")
    }

    // MARK: - Rename / accent

    func testRenamingList() {
        let b = book([list(id: "A", name: "1", ["x"])]).renamingList(id: "A", to: "Reading")
        XCTAssertEqual(b.lists.first?.name, "Reading")
    }

    func testSettingAccent() {
        let b = book([list(id: "A", name: "1", ["x"])]).settingAccent(id: "A", accent: "📚")
        XCTAssertEqual(b.lists.first?.accent, "📚")
        XCTAssertNil(b.settingAccent(id: "A", accent: nil).lists.first?.accent)
    }

    // MARK: - Delete a list

    func testRemovingListMovesNotesToLeftNeighbour() {
        let b = book([list(id: "A", name: "1", ["a1", "a2"]),
                      list(id: "B", name: "2", ["b1"]),
                      list(id: "C", name: "3", ["c1"])])
        let result = b.removingList(id: "B")
        XCTAssertEqual(result.lists.map(\.id), ["A", "C"])
        // B's notes append to A (its left neighbour).
        XCTAssertEqual(result.lists.first?.notes.map(\.text), ["a1", "a2", "b1"])
    }

    func testRemovingFirstListMovesNotesToNewFirst() {
        let b = book([list(id: "A", name: "1", ["a1"]), list(id: "B", name: "2", ["b1"])])
        let result = b.removingList(id: "A")
        XCTAssertEqual(result.lists.map(\.id), ["B"])
        XCTAssertEqual(result.lists.first?.notes.map(\.text), ["b1", "a1"])
    }

    func testRemovingActiveListActivatesNeighbour() {
        let b = book([list(id: "A", name: "1", ["a1"]), list(id: "B", name: "2", ["b1"])], active: "B")
        XCTAssertEqual(b.removingList(id: "B").activeListID, "A")
    }

    func testRemovingLastListLeavesAFreshEmptyList() {
        let b = book([list(id: "A", name: "1", accent: "📚", ["a1", "a2"])])
        let result = b.removingList(id: "A")
        XCTAssertEqual(result.lists.count, 1)
        let fresh = result.lists[0]
        XCTAssertNotEqual(fresh.id, "A")
        XCTAssertEqual(fresh.name, Config.defaultListName)
        XCTAssertNil(fresh.accent)
        XCTAssertTrue(fresh.notes.isEmpty)
        XCTAssertEqual(result.activeListID, fresh.id)
    }

    func testRemovingUnknownListIsNoOp() {
        let b = book([list(id: "A", name: "1", ["a1"])])
        XCTAssertEqual(b.removingList(id: "nope"), b)
    }

    // MARK: - Note operations

    func testAddingNoteGoesToActiveList() {
        let b = book([list(id: "A", name: "1", ["a1"]), list(id: "B", name: "2", ["b1"])], active: "B")
            .addingNote(text: "fresh")
        XCTAssertEqual(b.lists.first(where: { $0.id == "B" })?.notes.map(\.text), ["fresh", "b1"])
        XCTAssertEqual(b.lists.first(where: { $0.id == "A" })?.notes.map(\.text), ["a1"])
    }

    func testAddingNoteToNamedListKeepsTheActiveList() {
        let b = book([list(id: "A", name: "Inbox", ["a1"]), list(id: "B", name: "Errands", ["b1"])], active: "A")
            .addingNote(text: "  stamps  ", toListNamed: "Errands")
        XCTAssertEqual(b.activeListID, "A")
        XCTAssertEqual(b.lists.first(where: { $0.id == "B" })?.notes.map(\.text), ["stamps", "b1"])
        XCTAssertEqual(b.lists.first(where: { $0.id == "A" })?.notes.map(\.text), ["a1"])
    }

    func testAddingNoteToNamedListTrimsTheName() {
        let b = book([list(id: "A", name: "Inbox", ["a1"])]).addingNote(text: "milk", toListNamed: "  Inbox  ")
        XCTAssertEqual(b.activeList.notes.map(\.text), ["milk", "a1"])
    }

    func testAddingNoteToUnknownListIsNoOp() {
        let b = book([list(id: "A", name: "Inbox", ["a1"])])
        XCTAssertEqual(b.addingNote(text: "milk", toListNamed: "Errands"), b)
    }

    func testAddingBlankNoteToNamedListIsNoOp() {
        let b = book([list(id: "A", name: "Inbox", ["a1"])])
        XCTAssertEqual(b.addingNote(text: " \n ", toListNamed: "Inbox"), b)
    }

    func testAddingNoteToABlankNameUsesTheActiveList() {
        let b = book([list(id: "A", name: "Inbox", ["a1"]), list(id: "B", name: "Errands", ["b1"])], active: "B")
            .addingNote(text: "milk", toListNamed: "  ")
        XCTAssertEqual(b.activeListID, "B")
        XCTAssertEqual(b.lists.first(where: { $0.id == "B" })?.notes.map(\.text), ["milk", "b1"])
    }

    func testAddingNoteToDuplicateNameUsesTheFirstList() {
        let b = book([list(id: "A", name: "Inbox", ["a1"]), list(id: "B", name: "Inbox", ["b1"])], active: "B")
            .addingNote(text: "milk", toListNamed: "Inbox")
        XCTAssertEqual(b.lists.first(where: { $0.id == "A" })?.notes.map(\.text), ["milk", "a1"])
        XCTAssertEqual(b.lists.first(where: { $0.id == "B" })?.notes.map(\.text), ["b1"])
        XCTAssertEqual(b.activeListID, "B")
    }

    func testRemovingNoteFindsItsList() {
        let b = book([list(id: "A", name: "1", ["a1", "a2"]), list(id: "B", name: "2", ["b1"])], active: "B")
        let result = b.removingNote(id: "A-0")
        XCTAssertEqual(result.lists.first?.notes.map(\.text), ["a2"])
    }

    func testEditingAndMovingNoteWithinList() {
        let b = book([list(id: "A", name: "1", ["a1", "a2", "a3"])])
        XCTAssertEqual(b.editingNote(id: "A-1", text: "beta").lists[0].notes.map(\.text),
                       ["a1", "beta", "a3"])
        XCTAssertEqual(b.movingNote(id: "A-0", before: 3).lists[0].notes.map(\.text),
                       ["a2", "a3", "a1"])
    }

    // MARK: - Cross-list note move

    func testMovingNoteToAnotherList() {
        let b = book([list(id: "A", name: "1", ["a1", "a2"]), list(id: "B", name: "2", ["b1", "b2"])])
        let result = b.movingNote(id: "A-0", toListID: "B", before: 1)
        XCTAssertEqual(result.lists.first(where: { $0.id == "A" })?.notes.map(\.text), ["a2"])
        XCTAssertEqual(result.lists.first(where: { $0.id == "B" })?.notes.map(\.text), ["b1", "a1", "b2"])
    }

    func testMovingNoteToItsOwnListIsAReorder() {
        let b = book([list(id: "A", name: "1", ["a1", "a2", "a3"])])
        let result = b.movingNote(id: "A-0", toListID: "A", before: 3)
        XCTAssertEqual(result.lists[0].notes.map(\.text), ["a2", "a3", "a1"])
    }

    func testMovingNoteUnknownTargetIsNoOp() {
        let b = book([list(id: "A", name: "1", ["a1"])])
        XCTAssertEqual(b.movingNote(id: "A-0", toListID: "gone", before: 0), b)
    }

    func testMovedNoteKeepsItsID() {
        let b = book([list(id: "A", name: "1", ["a1"]), list(id: "B", name: "2", ["b1"])])
        let result = b.movingNote(id: "A-0", toListID: "B", before: 0)
        XCTAssertEqual(result.lists.first(where: { $0.id == "B" })?.notes.first?.id, "A-0")
    }

    // MARK: - Removal with undo

    func testRemovingRecordedReportsListAndIndex() {
        let b = book([list(id: "A", name: "1", ["a1", "a2", "a3"]), list(id: "B", name: "2", ["b1"])])
        let result = b.removingNoteRecorded(id: "A-1")
        XCTAssertEqual(result?.notebook.lists[0].notes.map(\.text), ["a1", "a3"])
        XCTAssertEqual(result?.removed, RemovedNote(note: Note(id: "A-1", text: "a2"), listID: "A", index: 1))
    }

    func testRemovingRecordedUnknownIsNil() {
        XCTAssertNil(book([list(id: "A", name: "1", ["a1"])]).removingNoteRecorded(id: "nope"))
    }

    func testRestoringPutsNoteBackWhereItWas() {
        let b = book([list(id: "A", name: "1", ["a1", "a2", "a3"])])
        let removed = b.removingNoteRecorded(id: "A-1")!
        let restored = removed.notebook.restoring(removed.removed)
        XCTAssertEqual(restored, b)
    }

    func testRestoringIntoAnotherListThanTheActiveOneKeepsActive() {
        let b = book([list(id: "A", name: "1", ["a1"]), list(id: "B", name: "2", ["b1"])], active: "B")
        let removed = b.removingNoteRecorded(id: "A-0")!
        let restored = removed.notebook.restoring(removed.removed)
        XCTAssertEqual(restored.activeListID, "B")
        XCTAssertEqual(restored.lists[0].notes.map(\.text), ["a1"])
    }

    func testRestoringAfterListDeletedGoesToTopOfActiveList() {
        let b = book([list(id: "A", name: "1", ["a1"]), list(id: "B", name: "2", ["b1", "b2"])], active: "A")
        let removed = b.removingNoteRecorded(id: "B-1")!
        let withoutB = removed.notebook.removingList(id: "B")
        let restored = withoutB.restoring(removed.removed)
        XCTAssertEqual(restored.lists.map(\.id), ["A"])
        XCTAssertEqual(restored.lists[0].notes.map(\.text), ["b2", "a1", "b1"])
    }

    func testRestoringTwiceDoesNotDuplicate() {
        let b = book([list(id: "A", name: "1", ["a1", "a2"])])
        let removed = b.removingNoteRecorded(id: "A-0")!
        let once = removed.notebook.restoring(removed.removed)
        XCTAssertEqual(once.restoring(removed.removed), once)
    }

    func testListIDContainingNote() {
        let b = book([list(id: "A", name: "1", ["a1"]), list(id: "B", name: "2", ["b1"])])
        XCTAssertEqual(b.listID(containingNote: "B-0"), "B")
        XCTAssertNil(b.listID(containingNote: "nope"))
    }
}
