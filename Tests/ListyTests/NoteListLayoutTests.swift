import XCTest

final class NoteListLayoutTests: XCTestCase {

    /// `count` rows of the same height — the shape the list had before notes could wrap.
    private func uniform(_ count: Int, _ height: CGFloat) -> [CGFloat] {
        Array(repeating: height, count: count)
    }

    // MARK: - width

    func testShortNotesStillGetTheMinimumWidth() {
        XCTAssertEqual(NoteListLayout.width(longestRowWidth: 120, minimum: 420, maximum: 840), 420)
        XCTAssertEqual(NoteListLayout.width(longestRowWidth: 0, minimum: 420, maximum: 840), 420)
    }

    func testAMediumNoteWidensTheDrawerToFitIt() {
        XCTAssertEqual(NoteListLayout.width(longestRowWidth: 600, minimum: 420, maximum: 840), 600)
    }

    func testALongNoteStopsAtTheMaximumAndWrapsInstead() {
        XCTAssertEqual(NoteListLayout.width(longestRowWidth: 5000, minimum: 420, maximum: 840), 840)
    }

    func testTheBoundsThemselvesAreAllowed() {
        XCTAssertEqual(NoteListLayout.width(longestRowWidth: 420, minimum: 420, maximum: 840), 420)
        XCTAssertEqual(NoteListLayout.width(longestRowWidth: 840, minimum: 420, maximum: 840), 840)
    }

    func testAMaximumBelowTheMinimumYieldsTheMinimum() {
        // Nonsense bounds shouldn't produce a drawer narrower than its own floor.
        XCTAssertEqual(NoteListLayout.width(longestRowWidth: 900, minimum: 420, maximum: 100), 420)
    }

    // MARK: - width with a draft

    private func width(row: CGFloat = 0, draft: CGFloat) -> CGFloat {
        NoteListLayout.width(longestRowWidth: row, draftWidth: draft, step: 48, minimum: 420, maximum: 840)
    }

    func testAShortDraftKeepsTheMinimum() {
        XCTAssertEqual(width(draft: 300), 420)
        XCTAssertEqual(width(draft: 420), 420)
    }

    func testALongDraftWidensInWholeSteps() {
        XCTAssertEqual(width(draft: 421), 468)
        XCTAssertEqual(width(draft: 468), 468)
        XCTAssertEqual(width(draft: 469), 516)
    }

    func testADraftStopsAtTheMaximum() {
        XCTAssertEqual(width(draft: 5000), 840)
        XCTAssertEqual(width(draft: 830), 840)
    }

    func testTheWiderOfDraftAndNotesWins() {
        XCTAssertEqual(width(row: 700, draft: 500), 700)
        XCTAssertEqual(width(row: 450, draft: 500), 516)
    }

    func testNoStepFollowsTheDraftExactly() {
        XCTAssertEqual(NoteListLayout.width(longestRowWidth: 0, draftWidth: 433, step: 0, minimum: 420, maximum: 840), 433)
    }

    // MARK: - height

    func testEmptyListHasNoHeight() {
        XCTAssertEqual(NoteListLayout.height(rowHeights: [], gap: 2, maxHeight: 220), 0)
    }

    func testHeightStacksRowsAndGaps() {
        // 30 + 2 + 46 + 2 + 30
        XCTAssertEqual(NoteListLayout.height(rowHeights: [30, 46, 30], gap: 2, maxHeight: 220), 110)
    }

    func testHeightIsCappedSoTheListScrolls() {
        XCTAssertEqual(NoteListLayout.height(rowHeights: uniform(20, 30), gap: 2, maxHeight: 220), 220)
    }

    // MARK: - insertionIndex

    func testEmptyListIsAlwaysZero() {
        XCTAssertEqual(NoteListLayout.insertionIndex(yFromTop: 0, rowHeights: [], gap: 2), 0)
        XCTAssertEqual(NoteListLayout.insertionIndex(yFromTop: 40, rowHeights: [], gap: 2), 0)
    }

    func testPointerAboveFirstMidpointInsertsAtFront() {
        // 3 rows of 10, no gap: midpoints at 5, 15, 25.
        XCTAssertEqual(NoteListLayout.insertionIndex(yFromTop: 0, rowHeights: uniform(3, 10), gap: 0), 0)
        XCTAssertEqual(NoteListLayout.insertionIndex(yFromTop: 4.9, rowHeights: uniform(3, 10), gap: 0), 0)
    }

    func testMidpointFlipsToTheNextSlot() {
        XCTAssertEqual(NoteListLayout.insertionIndex(yFromTop: 5, rowHeights: uniform(3, 10), gap: 0), 1)
        XCTAssertEqual(NoteListLayout.insertionIndex(yFromTop: 14.9, rowHeights: uniform(3, 10), gap: 0), 1)
        XCTAssertEqual(NoteListLayout.insertionIndex(yFromTop: 15, rowHeights: uniform(3, 10), gap: 0), 2)
    }

    func testPointerBelowLastMidpointAppends() {
        XCTAssertEqual(NoteListLayout.insertionIndex(yFromTop: 25, rowHeights: uniform(3, 10), gap: 0), 3)
        XCTAssertEqual(NoteListLayout.insertionIndex(yFromTop: 80, rowHeights: uniform(3, 10), gap: 0), 3)
    }

    func testGapSitsInTheSlotAfterTheRowAbove() {
        // rowHeight 10, gap 2, stride 12. Row 0 is 0...10 (mid 5); row 1 starts at 12 (mid 17).
        // A pointer in the gap (y = 11) is past row 0's midpoint, so it inserts before row 1.
        XCTAssertEqual(NoteListLayout.insertionIndex(yFromTop: 11, rowHeights: uniform(3, 10), gap: 2), 1)
    }

    func testEachRowFlipsAtItsOwnMidpointWhenHeightsDiffer() {
        // A wrapped note in the middle: 10, 40, 10 with no gap.
        // Tops are 0 / 10 / 50, so the midpoints are 5, 30 and 55 — the tall row holds the
        // pointer for far longer than its neighbours do.
        let heights: [CGFloat] = [10, 40, 10]
        XCTAssertEqual(NoteListLayout.insertionIndex(yFromTop: 4, rowHeights: heights, gap: 0), 0)
        XCTAssertEqual(NoteListLayout.insertionIndex(yFromTop: 6, rowHeights: heights, gap: 0), 1)
        XCTAssertEqual(NoteListLayout.insertionIndex(yFromTop: 29, rowHeights: heights, gap: 0), 1)
        XCTAssertEqual(NoteListLayout.insertionIndex(yFromTop: 31, rowHeights: heights, gap: 0), 2)
        XCTAssertEqual(NoteListLayout.insertionIndex(yFromTop: 56, rowHeights: heights, gap: 0), 3)
    }

    // MARK: - insertionLineYFromTop

    func testLineAtFrontIsZero() {
        XCTAssertEqual(NoteListLayout.insertionLineYFromTop(index: 0, rowHeights: uniform(3, 10), gap: 2), 0)
    }

    func testLineAtEndIsTheBottomOfTheLastRow() {
        // 3 rows of 10 + 2 gaps of 2 = 34.
        XCTAssertEqual(NoteListLayout.insertionLineYFromTop(index: 3, rowHeights: uniform(3, 10), gap: 2), 34)
    }

    func testLineBetweenRowsSitsInTheGap() {
        // Between row 0 and 1: top of row 1 is 12, gap center is 11.
        XCTAssertEqual(NoteListLayout.insertionLineYFromTop(index: 1, rowHeights: uniform(3, 10), gap: 2), 11)
    }

    func testLineFollowsTheRealRowHeights() {
        // 10, 40, 10 with a gap of 2: row 1 spans 12...52, so the line before row 2 is at 53.
        let heights: [CGFloat] = [10, 40, 10]
        XCTAssertEqual(NoteListLayout.insertionLineYFromTop(index: 1, rowHeights: heights, gap: 2), 11)
        XCTAssertEqual(NoteListLayout.insertionLineYFromTop(index: 2, rowHeights: heights, gap: 2), 53)
        XCTAssertEqual(NoteListLayout.insertionLineYFromTop(index: 3, rowHeights: heights, gap: 2), 64)
    }

    func testLineIndexIsClamped() {
        XCTAssertEqual(NoteListLayout.insertionLineYFromTop(index: -4, rowHeights: uniform(3, 10), gap: 0), 0)
        XCTAssertEqual(NoteListLayout.insertionLineYFromTop(index: 99, rowHeights: uniform(3, 10), gap: 0), 30)
    }

    func testEmptyListLineIsZero() {
        XCTAssertEqual(NoteListLayout.insertionLineYFromTop(index: 0, rowHeights: [], gap: 2), 0)
    }
}
