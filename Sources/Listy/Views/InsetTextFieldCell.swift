import Cocoa

// =============================================
// InsetTextFieldCell — vertically centred, inset text
// =============================================
//
// AppKit lays a text field's contents out from the TOP of its cell, which is invisible while a
// field is exactly as tall as its text and obvious the moment it isn't: the words sit high in the
// fill and the caret runs short of the bottom edge. (Ported from Focus Pill.)
//
// `drawingRect(forBounds:)` centres the text the cell DRAWS — the resting label, the
// placeholder. It does not move the *field editor*, the NSTextView AppKit swaps in while you
// type: that is positioned through `edit` / `select`, which take the raw cell frame. Fix only
// the drawing rect and the bug appears to survive exactly where it is most visible — text jumps
// to the top the moment you click into the field. Both hooks are needed, and they compose
// safely because `edit` / `select` receive the untouched cell frame, so passing them the
// drawing rect insets once rather than twice.
//
// The same hook carries horizontal insets, which is why this isn't just a centring cell: a bare
// NSTextField starts its text hard against the fill's left edge, and an inline editor needs the
// typed text to land exactly where the label it replaced was sitting.
//
// IMPORTANT: a field using this cell must paint its fill from its LAYER
// (`drawsBackground = false` + `layer.backgroundColor`), because the cell draws its background
// inside this same rect — leave it on and the fill shrinks to the band of text, losing both the
// field's height and its rounded corners.

final class InsetTextFieldCell: NSTextFieldCell {

    /// Horizontal room to reserve inside the fill. Vertical centring is automatic.
    var textInsets = NSEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)

    private var textFont: NSFont { font ?? NSFont.systemFont(ofSize: NSFont.systemFontSize) }

    /// The typographic line height — measured from the font rather than `cellSize(forBounds:)`,
    /// which would re-enter this method.
    private var lineHeight: CGFloat {
        ceil(textFont.ascender - textFont.descender + textFont.leading)
    }

    /// How far below the rect's top the first line's baseline lands (AppKit lays it out one
    /// ascender down), for a rect positioned so the text is *optically* centred.
    ///
    /// Centring the font's own box — ascender to descender — is what a naive implementation
    /// does, and it renders visibly low: SF Pro's ascender reserves height for diacritics that
    /// almost never appear, while its descender is barely a third as deep, so the box has dead
    /// space at the top and the glyphs get pushed down to compensate. Measured in a 26pt chip,
    /// "openforge" sat a full point below centre that way.
    ///
    /// So centre the band the text actually occupies instead: cap height above the baseline,
    /// descender below. That is fixed per font rather than per string, so the words don't drift
    /// vertically as you type a "g" or a "T".
    private func topInset(forHeight height: CGFloat) -> CGFloat {
        let font = textFont
        let visualHeight = font.capHeight + abs(font.descender)
        let inset = (height - visualHeight) / 2 + font.capHeight - font.ascender
        return max(0, inset)
    }

    override func drawingRect(forBounds rect: NSRect) -> NSRect {
        var drawing = super.drawingRect(forBounds: rect)

        drawing.origin.x += textInsets.left
        drawing.size.width = max(0, drawing.size.width - textInsets.left - textInsets.right)

        // Centre only when there is slack; a cell shorter than its text keeps every pixel.
        // NSTextField is flipped, so a positive y offset moves the text down.
        let height = lineHeight
        if drawing.height > height {
            drawing.origin.y += topInset(forHeight: drawing.height)
            drawing.size.height = height
        }
        return drawing
    }

    // The two hooks that place the live field editor. Without them, clicking into a field snaps
    // its text back to the top — the one state the user spends the most time looking at.

    override func edit(withFrame rect: NSRect, in controlView: NSView,
                       editor: NSText, delegate: Any?, event: NSEvent?) {
        super.edit(withFrame: drawingRect(forBounds: rect), in: controlView,
                   editor: editor, delegate: delegate, event: event)
    }

    override func select(withFrame rect: NSRect, in controlView: NSView,
                         editor: NSText, delegate: Any?, start: Int, length: Int) {
        super.select(withFrame: drawingRect(forBounds: rect), in: controlView,
                     editor: editor, delegate: delegate, start: start, length: length)
    }
}
