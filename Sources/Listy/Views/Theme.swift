import Cocoa

// =============================================
// Theme: the AppKit side of the design system
// =============================================
//
// Colors come from the pure ListyPalette (where tests hold them to WCAG AA); this file converts
// them to NSColor and holds the fonts and metrics DESIGN.md names. Views read everything visual
// from a Theme so a scheme switch is one re-render.

extension PaletteColor {
    var nsColor: NSColor {
        NSColor(srgbRed: CGFloat(red), green: CGFloat(green), blue: CGFloat(blue), alpha: CGFloat(alpha))
    }
    var cgColor: CGColor { nsColor.cgColor }
}

struct Theme {
    let colors: ColorScheme
    let isDark: Bool

    init(_ colors: ColorScheme) {
        self.colors = colors
        self.isDark = colors == ListyPalette.dark
    }

    /// The AppKit appearance matching the scheme, so system-drawn bits (unemphasized text
    /// selection, menus, scrollers) agree with the card.
    var appearance: NSAppearance? { NSAppearance(named: isDark ? .darkAqua : .aqua) }

    // MARK: - Fonts

    static let captureFont: NSFont = {
        let base = NSFont.systemFont(ofSize: 26, weight: .regular)
        guard let serif = base.fontDescriptor.withDesign(.serif) else { return base }
        return NSFont(descriptor: serif, size: 26) ?? base
    }()
    static let noteFont = NSFont.systemFont(ofSize: 14, weight: .regular)
    static let tabFont = NSFont.systemFont(ofSize: 12, weight: .semibold)
    static let captionFont = NSFont.systemFont(ofSize: 11, weight: .medium)
}

/// Sizes from DESIGN.md, named once so layout code and the sizing math can't drift apart.
enum Metrics {
    static let cardMinWidth: CGFloat = 420
    static let cardMaxWidth: CGFloat = 840
    /// A long draft widens the card in jumps of this much, not per letter.
    static let draftWidthStep: CGFloat = 48
    static let cornerRadius: CGFloat = 16
    static let inset: CGFloat = 18
    static let captureHeight: CGFloat = 52
    static let fieldToRule: CGFloat = 4
    static let ruleToTabs: CGFloat = 12
    static let tabsHeight: CGFloat = 24
    static let tabsToList: CGFloat = 10
    static let rowGap: CGFloat = 1
    static let rowMinHeight: CGFloat = 32
    static let rowVPadding: CGFloat = 7
    static let rowCornerRadius: CGFloat = 7
    static let emptyHeight: CGFloat = 44
    static let quickCaptionHeight: CGFloat = 18
    /// Transparent room around the card inside its window, for the shadow to fall into.
    static let shadowMargin: CGFloat = 28
    static let dragActivationDistance: CGFloat = 4
    static let tabHPadding: CGFloat = 10
    static let tabGap: CGFloat = 4
    static let tabMaxWidth: CGFloat = 160
    static let addTabSize: CGFloat = 22
}

/// Motion from DESIGN.md. `reduced` swaps every transition for a short fade.
enum Motion {
    static var reduced: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    /// ease-out-quart: decelerates without overshoot.
    static let easeOut = CAMediaTimingFunction(controlPoints: 0.25, 1, 0.5, 1)
    static let easeIn = CAMediaTimingFunction(controlPoints: 0.5, 0, 0.75, 0)
    static let easeInOut = CAMediaTimingFunction(controlPoints: 0.65, 0, 0.35, 1)

    static let summon: TimeInterval = 0.20
    static let dismiss: TimeInterval = 0.14
    static let rowIn: TimeInterval = 0.24
    static let checkSweep: TimeInterval = 0.28
    static let checkHold: TimeInterval = 0.22
    static let rowOut: TimeInterval = 0.18
    static let undoWash: TimeInterval = 0.6
    static let fade: TimeInterval = 0.12
}
