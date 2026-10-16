import XCTest

final class PersistedStateTests: XCTestCase {

    private func decode(_ json: String) throws -> PersistedState {
        try JSONDecoder().decode(PersistedState.self, from: Data(json.utf8))
    }

    func testEmptyObjectDecodesToDefault() throws {
        XCTAssertEqual(try decode("{}"), .default)
    }

    func testWrongTypedFieldsFallBackWithoutLosingTheRest() throws {
        let state = try decode(#"""
        {"lists":[{"id":"A","name":"Inbox","notes":[{"id":"n","text":"keep me"}]}],
         "draft":42, "soundsEnabled":"yes", "openListHotKey":"nope"}
        """#)
        XCTAssertEqual(state.lists.first?.notes.map(\.text), ["keep me"])
        XCTAssertEqual(state.draft, "")
        XCTAssertTrue(state.soundsEnabled)
        XCTAssertEqual(state.openListHotKey, .openListDefault)
    }

    func testAppearanceDefaultsToSystemAndRoundTrips() throws {
        XCTAssertEqual(PersistedState.default.appearance, .system)
        XCTAssertEqual(try decode(#"{"appearance":"dark"}"#).appearance, .dark)
        XCTAssertEqual(try decode(#"{"appearance":"sepia"}"#).appearance, .system)
    }

    func testRoundTrip() throws {
        let state = PersistedState(
            lists: [PersistedNoteList(id: "A", name: "Inbox", accent: nil, notes: [Note(id: "n", text: "x")])],
            activeListID: "A", draft: "  spaced ", openListHotKey: .openListDefault,
            quickAddHotKey: KeyCombo(keyCode: 1, modifiers: [.command, .option], keyGlyph: "S"),
            soundsEnabled: false, didSetUpLaunchAtLogin: true, panelTopCentre: CGPoint(x: 640, y: 812))
        let data = try JSONEncoder().encode(state)
        XCTAssertEqual(try JSONDecoder().decode(PersistedState.self, from: data), state)
    }

    func testPanelPositionDefaultsToUnmovedAndToleratesJunk() throws {
        XCTAssertNil(PersistedState.default.panelTopCentre)
        XCTAssertEqual(try decode(#"{"panelTopCentre":[120,700]}"#).panelTopCentre, CGPoint(x: 120, y: 700))
        XCTAssertNil(try decode(#"{"panelTopCentre":"top"}"#).panelTopCentre)
    }

    // MARK: - normalized

    func testNonFinitePanelPositionIsForgotten() {
        let n = PersistedState(panelTopCentre: CGPoint(x: CGFloat.nan, y: 10)).normalized()
        XCTAssertNil(n.panelTopCentre)
    }

    func testDraftKeepsSpacesButNotNewlines() {
        XCTAssertEqual(PersistedState(draft: " a\nb ").normalized().draft, " a b ")
    }

    func testFreshInstallStaysWithoutLists() {
        let n = PersistedState.default.normalized()
        XCTAssertEqual(n.lists, [])
        XCTAssertNil(n.activeListID)
    }

    func testDanglingActiveListFallsBackToFirst() {
        let n = PersistedState(lists: [PersistedNoteList(id: "A", name: "a", accent: nil, notes: [])],
                               activeListID: "gone").normalized()
        XCTAssertEqual(n.activeListID, "A")
    }

    func testHotKeyWithoutModifiersFallsBack() {
        let bare = KeyCombo(keyCode: 0x25, modifiers: [], keyGlyph: "L")
        XCTAssertEqual(PersistedState(openListHotKey: bare).normalized().openListHotKey, .openListDefault)
        XCTAssertEqual(PersistedState(quickAddHotKey: bare).normalized().quickAddHotKey, .quickAddDefault)
    }

    func testHotKeyWithoutGlyphFallsBack() {
        let blank = KeyCombo(keyCode: 0x25, modifiers: [.command], keyGlyph: "")
        XCTAssertEqual(PersistedState(openListHotKey: blank).normalized().openListHotKey, .openListDefault)
    }

    func testSameComboForBothShortcutsResetsQuickAdd() {
        let combo = KeyCombo(keyCode: 1, modifiers: [.command, .option], keyGlyph: "S")
        let n = PersistedState(openListHotKey: combo, quickAddHotKey: combo).normalized()
        XCTAssertEqual(n.openListHotKey, combo)
        XCTAssertEqual(n.quickAddHotKey, .quickAddDefault)
    }

    func testListShortcutOnQuickAddDefaultPushesQuickAddToTheOtherDefault() {
        let n = PersistedState(openListHotKey: .quickAddDefault, quickAddHotKey: .quickAddDefault).normalized()
        XCTAssertEqual(n.openListHotKey, .quickAddDefault)
        XCTAssertEqual(n.quickAddHotKey, .openListDefault)
    }
}
