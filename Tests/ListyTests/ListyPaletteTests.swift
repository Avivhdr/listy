import XCTest

// WCAG 2.1 AA, enforced for both schemes. Text needs 4.5:1 against every surface it can sit on;
// non-text glyphs need 3:1. Change a color in ListyPalette only with these green.
final class ListyPaletteTests: XCTestCase {

    private let schemes: [(String, ColorScheme)] = [("light", ListyPalette.light), ("dark", ListyPalette.dark)]

    private func assertContrast(_ pick: (ColorScheme) -> PaletteColor, atLeast floor: Double, _ name: String,
                                on surfaces: ((ColorScheme) -> [PaletteColor])? = nil,
                                file: StaticString = #filePath, line: UInt = #line) {
        for (schemeName, scheme) in schemes {
            for (i, bg) in (surfaces?(scheme) ?? scheme.textSurfaces).enumerated() {
                let ratio = PaletteColor.contrastRatio(pick(scheme), bg)
                XCTAssertGreaterThanOrEqual(ratio, floor, "\(schemeName) \(name) on surface \(i): \(ratio)",
                                            file: file, line: line)
            }
        }
    }

    func testSurfacesAreOpaque() {
        for (_, scheme) in schemes { for s in scheme.textSurfaces { XCTAssertEqual(s.alpha, 1) } }
    }

    func testTextClearsAA() { assertContrast(\.text, atLeast: 4.5, "text") }
    func testDimTextClearsAA() { assertContrast(\.textDim, atLeast: 4.5, "textDim") }
    func testPlaceholderClearsAA() { assertContrast(\.placeholder, atLeast: 4.5, "placeholder") }

    func testTextOnHighlighterClearsAA() {
        assertContrast(\.onHighlighter, atLeast: 4.5, "onHighlighter", on: { [$0.highlighter] })
    }

    func testGlyphsClearNonTextContrast() {
        assertContrast(\.glyph, atLeast: 3, "glyph")
        assertContrast(\.danger, atLeast: 3, "danger")
    }

    func testSchemeFollowsChoice() {
        XCTAssertEqual(ListyPalette.scheme(for: .light, systemIsDark: true), ListyPalette.light)
        XCTAssertEqual(ListyPalette.scheme(for: .dark, systemIsDark: false), ListyPalette.dark)
        XCTAssertEqual(ListyPalette.scheme(for: .system, systemIsDark: true), ListyPalette.dark)
        XCTAssertEqual(ListyPalette.scheme(for: .system, systemIsDark: false), ListyPalette.light)
    }

    func testContrastMathMatchesKnownValues() {
        XCTAssertEqual(PaletteColor.contrastRatio(.white, PaletteColor(0, 0, 0)), 21, accuracy: 0.01)
        XCTAssertEqual(PaletteColor.contrastRatio(.white, .white), 1, accuracy: 0.001)
    }
}
