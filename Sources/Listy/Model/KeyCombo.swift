import Foundation

// =============================================
// KeyCombo — a global keyboard shortcut, as data
// =============================================
//
// The modifier set and display formatting for Listy's global shortcuts. Kept
// Carbon/AppKit-free (a raw virtual key code plus a small custom modifier set) so the combo and
// its glyph string are unit-tested without linking Carbon; `GlobalHotKey` (App/) maps a
// `KeyCombo` onto the real Carbon Hot Key Manager call, and the menu bar renders `displayString`
// as-is for discoverability.

/// A Carbon-independent stand-in for `NSEvent.ModifierFlags` / Carbon's modifier mask, covering
/// only the four keys a global hotkey combo can use.
struct KeyModifiers: OptionSet, Equatable, Codable {
    let rawValue: UInt32

    static let control = KeyModifiers(rawValue: 1 << 0)
    static let option  = KeyModifiers(rawValue: 1 << 1)
    static let shift   = KeyModifiers(rawValue: 1 << 2)
    static let command = KeyModifiers(rawValue: 1 << 3)
}

/// Codable so a user-customized combo (see Settings' shortcut recorder) can round-trip through
/// `PersistedState` — synthesized straight from the three stored properties, same as every other
/// field in the store.
struct KeyCombo: Equatable, Codable {
    /// A Carbon virtual key code (`Carbon.HIToolbox`'s `kVK_*` constants) — these are physical
    /// key *positions* on a US ANSI keyboard, not characters, and have been stable since Carbon.
    var keyCode: UInt32
    var modifiers: KeyModifiers
    /// The key's own glyph, e.g. "F". Kept as data rather than derived from `keyCode` — mapping
    /// every virtual key code to a display character is a large table this app doesn't otherwise
    /// need for the few combos it ships.
    var keyGlyph: String

    /// Open or close the list: Hyper+L (⌃⌥⇧⌘L), the combo a Hyper key sends. All four modifiers
    /// held at once is a combo almost no app claims (Focus Pill also ships it; the user rebinds
    /// Focus Pill's).
    static let openListDefault = KeyCombo(
        keyCode: 0x25,   // kVK_ANSI_L
        modifiers: [.control, .option, .shift, .command],
        keyGlyph: "L"
    )

    /// Quick add, the capture field on its own: Hyper+J ("jot").
    static let quickAddDefault = KeyCombo(
        keyCode: 0x26,   // kVK_ANSI_J
        modifiers: [.control, .option, .shift, .command],
        keyGlyph: "J"
    )

    /// Modifier glyphs in the fixed macOS reading order (⌃⌥⇧⌘) followed by the key's own glyph
    /// — e.g. "⌃⌥⌘F".
    var displayString: String {
        var symbols = ""
        if modifiers.contains(.control) { symbols += "\u{2303}" }  // ⌃
        if modifiers.contains(.option) { symbols += "\u{2325}" }   // ⌥
        if modifiers.contains(.shift) { symbols += "\u{21E7}" }    // ⇧
        if modifiers.contains(.command) { symbols += "\u{2318}" }  // ⌘
        return symbols + keyGlyph
    }
}
