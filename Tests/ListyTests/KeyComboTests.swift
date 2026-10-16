import XCTest

final class KeyComboTests: XCTestCase {
    func testDisplayStringOrdersModifiersControlOptionShiftCommand() {
        let combo = KeyCombo(keyCode: 0, modifiers: [.command, .shift, .option, .control], keyGlyph: "F")
        XCTAssertEqual(combo.displayString, "\u{2303}\u{2325}\u{21E7}\u{2318}F")
    }

    func testDisplayStringOmitsAbsentModifiers() {
        let combo = KeyCombo(keyCode: 0, modifiers: [.command], keyGlyph: "K")
        XCTAssertEqual(combo.displayString, "\u{2318}K")
    }

    func testDisplayStringWithNoModifiersIsJustTheGlyph() {
        let combo = KeyCombo(keyCode: 0, modifiers: [], keyGlyph: "A")
        XCTAssertEqual(combo.displayString, "A")
    }

    // Hyper+L: all four modifiers.
    func testOpenListDefaultDisplaysAsHyperL() {
        XCTAssertEqual(KeyCombo.openListDefault.displayString, "\u{2303}\u{2325}\u{21E7}\u{2318}L")
    }

    func testQuickAddDefaultDisplaysAsHyperJ() {
        XCTAssertEqual(KeyCombo.quickAddDefault.displayString, "\u{2303}\u{2325}\u{21E7}\u{2318}J")
    }

    // Both ship registered at once, so they must never collide.
    func testDefaultsDiffer() {
        XCTAssertNotEqual(KeyCombo.openListDefault, KeyCombo.quickAddDefault)
    }

    // MARK: - Codable (so a user-customized combo round-trips through PersistedState)

    func testRoundTripPreservesCombo() throws {
        let original = KeyCombo(keyCode: 0x00, modifiers: [.command, .shift], keyGlyph: "A")
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(KeyCombo.self, from: data)
        XCTAssertEqual(decoded, original)
    }

    func testRoundTripPreservesOpenListDefault() throws {
        let data = try JSONEncoder().encode(KeyCombo.openListDefault)
        let decoded = try JSONDecoder().decode(KeyCombo.self, from: data)
        XCTAssertEqual(decoded, KeyCombo.openListDefault)
    }
}
