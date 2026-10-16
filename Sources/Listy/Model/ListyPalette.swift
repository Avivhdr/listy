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

/// Which color scheme the panel uses. Stored in PersistedState; `system` follows macOS.
enum AppearanceMode: String, Codable, CaseIterable {
    case system, light, dark
}

/// One complete set of panel colors. Every text color must clear WCAG AA on every surface in
/// `textSurfaces`; ListyPaletteTests checks both schemes.
struct ColorScheme: Equatable {
    /// Panel gradient, top to bottom. Opaque.
    let surfaceTop: PaletteColor
    let surfaceBottom: PaletteColor
    /// The capture field and the inline editor.
    let field: PaletteColor
    /// A hovered or keyboard-selected row.
    let rowSelected: PaletteColor
    /// Note text and typed text.
    let text: PaletteColor
    /// Idle tab labels, captions, empty-state text.
    let textDim: PaletteColor
    /// Field placeholder.
    let placeholder: PaletteColor
    /// The gripper and idle row controls. Non-text: 3:1.
    let glyph: PaletteColor
    /// The delete control on hover. Non-text: 3:1.
    let danger: PaletteColor
    /// The highlighter. Only ever a fill behind text: the active tab, a checked note mid-swipe,
    /// the drop line, an undone note's wash.
    let highlighter: PaletteColor
    /// Text set on a `highlighter` fill.
    let onHighlighter: PaletteColor
    /// Hairline under the capture field and around the panel edge.
    let rule: PaletteColor
    /// Drop shadow strength.
    let shadowAlpha: Double

    var textSurfaces: [PaletteColor] { [surfaceTop, surfaceBottom, field, rowSelected] }
}

enum ListyPalette {

    /// The highlighter yellow, shared by both schemes.
    static let highlighter = PaletteColor(hex: 0xFFD23F)

    /// Paper: a warm off-white card with ink text.
    static let light: ColorScheme = {
        let paper = PaletteColor(hex: 0xF7F2E4)
        let ink = PaletteColor(hex: 0x1E1B16)
        return ColorScheme(
            surfaceTop: paper,
            surfaceBottom: PaletteColor(hex: 0xEEE7D5),
            field: ink.withAlpha(0.06).composited(over: paper),
            rowSelected: ink.withAlpha(0.05).composited(over: paper),
            text: ink,
            textDim: PaletteColor(hex: 0x5C5548),
            placeholder: PaletteColor(hex: 0x6B6457),
            glyph: PaletteColor(hex: 0x7A7264),
            danger: PaletteColor(hex: 0xB8402E),
            highlighter: highlighter,
            onHighlighter: ink,
            rule: ink.withAlpha(0.12),
            shadowAlpha: 0.28)
    }()

    /// Ink: a near-black card with paper-coloured text.
    static let dark: ColorScheme = {
        let ink = PaletteColor(hex: 0x1F2027)
        return ColorScheme(
            surfaceTop: ink,
            surfaceBottom: PaletteColor(hex: 0x15161B),
            field: PaletteColor.white.withAlpha(0.07).composited(over: ink),
            rowSelected: PaletteColor.white.withAlpha(0.05).composited(over: ink),
            text: PaletteColor(hex: 0xF5F1E8),
            textDim: PaletteColor(hex: 0xB9B5AC),
            placeholder: PaletteColor(hex: 0xA29F98),
            glyph: PaletteColor(hex: 0x8A877F),
            danger: PaletteColor(hex: 0xFF8C7A),
            highlighter: highlighter,
            onHighlighter: PaletteColor(hex: 0x15161B),
            rule: PaletteColor.white.withAlpha(0.10),
            shadowAlpha: 0.45)
    }()

    static let all: [ColorScheme] = [light, dark]

    /// The scheme to draw with, given the user's choice and whether macOS is in dark mode.
    static func scheme(for mode: AppearanceMode, systemIsDark: Bool) -> ColorScheme {
        switch mode {
        case .light: return light
        case .dark: return dark
        case .system: return systemIsDark ? dark : light
        }
    }
}
