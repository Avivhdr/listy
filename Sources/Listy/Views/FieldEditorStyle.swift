import Cocoa

// =============================================
// FieldEditorStyle: caret and selection inside Listy's fields
// =============================================
//
// Selected text looks highlighted, literally: a highlighter fill with the scheme's on-highlighter
// ink, the same pairing ListyPaletteTests holds to AA. The caret uses the text color rather than
// the system accent.
//
// The field editor is shared per window and recycled between fields, so its attributes have to
// be (re)applied each time a field takes focus rather than configured once at setup.

enum FieldEditorStyle {

    /// Style the editor currently serving `field`. Call after the field becomes first responder;
    /// before that there is no editor to style.
    static func apply(to field: NSTextField, theme: Theme) {
        guard let editor = field.currentEditor() as? NSTextView else { return }
        editor.selectedTextAttributes = [
            .backgroundColor: theme.colors.highlighter.nsColor,
            .foregroundColor: theme.colors.onHighlighter.nsColor,
        ]
        editor.insertionPointColor = theme.colors.text.nsColor
        // Match the cell's own drawing inset, so typed text lands exactly where the placeholder sat.
        editor.textContainer?.lineFragmentPadding = 2
    }
}
