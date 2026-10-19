import CoreGraphics

// =============================================
// NoteListLayout
// =============================================
//
// Pure geometry for the panel's list of notes: how wide the panel gets (for its notes and the draft
// being typed), how tall the list is, and
// where a dragged note lands. Rows are variable height (a note too long for one line wraps rather
// than widen the panel), so every function here takes the actual row heights
// instead of one shared row height. Pointer Y is measured from the top of the list and increases
// downward. AppKit-free, so the rules are unit-tested without a window.

enum NoteListLayout {

    /// Panel width for a list whose longest note needs `longestRowWidth` to sit on one line,
    /// clamped into `minimum...maximum`. Short notes still get the minimum, and a note past the
    /// maximum wraps instead of pushing the panel wider.
    static func width(longestRowWidth: CGFloat, minimum: CGFloat, maximum: CGFloat) -> CGFloat {
        let ceiling = max(minimum, maximum)
        return min(max(longestRowWidth, minimum), ceiling)
    }

    /// Panel width that fits both the longest note (`longestRowWidth`) and the capture field's
    /// draft (`draftWidth`), clamped into `minimum...maximum`. Past the minimum, the draft's need is
    /// rounded up to a whole `step`, so the panel widens in a few visible jumps while you type
    /// rather than a nudge per letter. A draft past the maximum scrolls in the field.
    static func width(longestRowWidth: CGFloat, draftWidth: CGFloat, step: CGFloat,
                      minimum: CGFloat, maximum: CGFloat) -> CGFloat {
        var draft = draftWidth
        if step > 0, draft > minimum { draft = minimum + ((draft - minimum) / step).rounded(.up) * step }
        return width(longestRowWidth: max(longestRowWidth, draft), minimum: minimum, maximum: maximum)
    }

    /// Height of `rowHeights` stacked with `gap` between them, capped at `maxHeight` (past which
    /// the list scrolls).
    static func height(rowHeights: [CGFloat], gap: CGFloat, maxHeight: CGFloat) -> CGFloat {
        guard !rowHeights.isEmpty else { return 0 }
        let stacked = rowHeights.reduce(0, +) + gap * CGFloat(rowHeights.count - 1)
        return min(stacked, maxHeight)
    }

    /// Insert-before index in `0...rowHeights.count`. The flip point between two slots is each
    /// row's own midpoint. An empty list, or a pointer above the first midpoint, is `0`; a
    /// pointer below the last midpoint is `count` (append).
    static func insertionIndex(yFromTop: CGFloat, rowHeights: [CGFloat], gap: CGFloat) -> Int {
        guard !rowHeights.isEmpty else { return 0 }
        var top: CGFloat = 0
        for (i, height) in rowHeights.enumerated() {
            if yFromTop < top + height / 2 { return i }
            top += height + gap
        }
        return rowHeights.count
    }

    /// Y of the insertion line, from the top of the list, for `index` in `0...count`. Index `0`
    /// sits on the top edge of the first row; `count` sits on the bottom edge of the last;
    /// in-between indices sit in the gap between the two neighbouring rows.
    static func insertionLineYFromTop(index: Int, rowHeights: [CGFloat], gap: CGFloat) -> CGFloat {
        guard !rowHeights.isEmpty else { return 0 }
        let i = min(max(index, 0), rowHeights.count)
        if i == 0 { return 0 }
        let above = rowHeights[0..<i].reduce(0, +) + gap * CGFloat(i - 1)
        return i == rowHeights.count ? above : above + gap / 2
    }
}
