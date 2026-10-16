import XCTest

// WCAG 2.1 AA, enforced. Body text needs 4.5:1 against every surface it can sit on; non-text
// glyphs need 3:1. Change a color in ListyPalette only with these green.
final class ListyPaletteTests: XCTestCase {

    private func assertContrast(_ fg: PaletteColor, on surfaces: [PaletteColor], atLeast floor: Double,
                                _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        for (i, bg) in surfaces.enumerated() {
            let ratio = PaletteColor.contrastRatio(fg, bg)
            XCTAssertGreaterThanOrEqual(ratio, floor, "\(name) on surface \(i): \(ratio)", file: file, line: line)
        }
    }

    func testSurfacesAreOpaque() {
        for s in ListyPalette.textSurfaces { XCTAssertEqual(s.alpha, 1) }
    }

    func testNoteTextClearsAA() {
        assertContrast(ListyPalette.paper, on: ListyPalette.textSurfaces, atLeast: 4.5, "paper")
    }

    func testDimTextClearsAA() {
        assertContrast(ListyPalette.paperDim, on: ListyPalette.textSurfaces, atLeast: 4.5, "paperDim")
    }

    func testPlaceholderClearsAA() {
        assertContrast(ListyPalette.placeholder, on: ListyPalette.textSurfaces, atLeast: 4.5, "placeholder")
    }

    func testHighlighterAsTextClearsAA() {
        assertContrast(ListyPalette.highlighter, on: ListyPalette.textSurfaces, atLeast: 4.5, "highlighter")
    }

    func testTextOnHighlighterClearsAA() {
        assertContrast(ListyPalette.onHighlighter, on: [ListyPalette.highlighter], atLeast: 4.5, "onHighlighter")
    }

    func testGlyphsClearNonTextContrast() {
        assertContrast(ListyPalette.glyph, on: ListyPalette.textSurfaces, atLeast: 3, "glyph")
        assertContrast(ListyPalette.coral, on: ListyPalette.textSurfaces, atLeast: 3, "coral")
    }

    func testContrastMathMatchesKnownValues() {
        XCTAssertEqual(PaletteColor.contrastRatio(.white, PaletteColor(0, 0, 0)), 21, accuracy: 0.01)
        XCTAssertEqual(PaletteColor.contrastRatio(.white, .white), 1, accuracy: 0.001)
    }

    func testFieldIsWhiteOverInk() {
        let f = ListyPalette.field
        XCTAssertGreaterThan(f.relativeLuminance, ListyPalette.ink.relativeLuminance)
    }
}
