import Foundation

// =============================================
// ListyPalette: the colors and the contrast math
// =============================================
//
// The panel floats over any app and wallpaper, so it carries its own opaque surface and every
// text color is checked against every surface it can sit on. AppKit-free (plain Double
// components) so ListyPaletteTests can enforce WCAG AA instead of trusting it. Views convert with
// `nsColor` (see PaletteColor+AppKit.swift). DESIGN.md's frontmatter lists the same values.

/// An sRGB color in `0...1` components.
struct PaletteColor: Equatable {
    var red: Double
    var green: Double
    var blue: Double
    var alpha: Double

    init(_ red: Double, _ green: Double, _ blue: Double, alpha: Double = 1.0) {
        self.red = red; self.green = green; self.blue = blue; self.alpha = alpha
    }

    /// From a 0xRRGGBB literal.
    init(hex: UInt32, alpha: Double = 1.0) {
        self.init(Double((hex >> 16) & 0xFF) / 255, Double((hex >> 8) & 0xFF) / 255,
                  Double(hex & 0xFF) / 255, alpha: alpha)
    }

    static let white = PaletteColor(1, 1, 1)

    func withAlpha(_ a: Double) -> PaletteColor { PaletteColor(red, green, blue, alpha: a) }

    /// This color (with its own alpha) source-over an opaque `background`, in sRGB space.
    func composited(over background: PaletteColor) -> PaletteColor {
        PaletteColor(alpha * red + (1 - alpha) * background.red,
                     alpha * green + (1 - alpha) * background.green,
                     alpha * blue + (1 - alpha) * background.blue)
    }

    /// WCAG 2.1 relative luminance of an opaque color.
    var relativeLuminance: Double {
        func linearize(_ c: Double) -> Double {
            c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linearize(red) + 0.7152 * linearize(green) + 0.0722 * linearize(blue)
    }

    /// WCAG 2.1 contrast ratio (1...21) between two opaque colors.
    static func contrastRatio(_ a: PaletteColor, _ b: PaletteColor) -> Double {
        let l1 = a.relativeLuminance, l2 = b.relativeLuminance
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }
}

enum ListyPalette {

    // MARK: - Surfaces (opaque)

    /// Panel gradient, top to bottom.
    static let ink = PaletteColor(hex: 0x1F2027)
    static let inkDeep = PaletteColor(hex: 0x15161B)
    /// The capture field and inline editor: white at 7% over `ink`.
    static let fieldFillAlpha = 0.07
    static var field: PaletteColor { PaletteColor.white.withAlpha(fieldFillAlpha).composited(over: ink) }
    /// A hovered or keyboard-selected row: white at 5% over `ink`.
    static let rowSelectedAlpha = 0.05
    static var rowSelected: PaletteColor {
        PaletteColor.white.withAlpha(rowSelectedAlpha).composited(over: ink)
    }

    /// Every surface text can sit on.
    static var textSurfaces: [PaletteColor] { [ink, inkDeep, field, rowSelected] }

    // MARK: - Text

    /// Note text and typed text.
    static let paper = PaletteColor(hex: 0xF5F1E8)
    /// Idle tab labels, captions, empty-state text.
    static let paperDim = PaletteColor(hex: 0xB9B5AC)
    /// Field placeholder.
    static let placeholder = PaletteColor(hex: 0xA29F98)

    // MARK: - Accent

    /// The caret, the active tab, the check, the check-off swipe, the drop line.
    static let highlighter = PaletteColor(hex: 0xFFD23F)
    /// Text set on a `highlighter` fill (the active tab, a checked note mid-swipe).
    static let onHighlighter = inkDeep

    // MARK: - Glyphs (non-text, WCAG 3:1)

    /// The gripper and idle row controls.
    static let glyph = PaletteColor(hex: 0x8A877F)
    /// The delete control on hover.
    static let coral = PaletteColor(hex: 0xFF8C7A)

    // MARK: - Elevation

    static let shadowAlpha = 0.45
    /// A hairline rim on the panel's edge, so it separates from a dark app behind it.
    static let rimAlpha = 0.10
}
