import Foundation

// =============================================
// NoteList
// =============================================
//
// One named list of notes. It wraps a `ParkingLot` (the ordered-notes engine, which keeps all its
// own add / remove / edit / move / restore rules) and adds the three things a lot
// alone can't carry: a stable id, a display name, and an optional single-emoji accent. A pure
// value type (no AppKit), so it compiles into the hostless test bundle and every transition is
// unit-tested. Each mutation returns a new, normalized NoteList — the same immutable shape the lot
// itself uses.

struct NoteList: Equatable {
    let id: String
    /// The tab's label. Trimmed; may be empty.
    let name: String
    /// An optional single-emoji tag shown on the tab, or nil. Kept to one glyph so a tab reads as
    /// a name with a mark, never a name with a word.
    let accent: String?
    let lot: ParkingLot

    var notes: [Note] { lot.notes }
    var count: Int { lot.count }

    init(id: String = UUID().uuidString, name: String, accent: String? = nil, lot: ParkingLot = ParkingLot()) {
        self.id = id.isEmpty ? UUID().uuidString : id
        self.name = NoteList.normalized(name: name)
        self.accent = NoteList.normalized(accent: accent)
        self.lot = lot
    }

    // MARK: - Note operations (delegate to the wrapped lot)

    func adding(text: String) -> NoteList { with(lot.adding(text: text)) }
    func removing(id: String) -> NoteList { with(lot.removing(id: id)) }
    func editing(id: String, text: String) -> NoteList { with(lot.editing(id: id, text: text)) }
    func moving(id: String, before index: Int) -> NoteList { with(lot.moving(id: id, before: index)) }
    func inserting(_ note: Note, at index: Int) -> NoteList { with(lot.inserting(note, at: index)) }

    // MARK: - List operations

    /// Rename the list. A blank name is ignored (the old name stays), mirroring how editing a note
    /// to blank cancels rather than wiping it — a list you can't tell apart is worse than no rename.
    func renamed(to newName: String) -> NoteList {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return self }
        return NoteList(id: id, name: trimmed, accent: accent, lot: lot)
    }

    /// Set or clear the emoji accent. `nil` (or blank) clears it.
    func withAccent(_ newAccent: String?) -> NoteList {
        NoteList(id: id, name: name, accent: newAccent, lot: lot)
    }

    /// Same list identity, name, and accent, carrying a new lot — the seam every note mutation
    /// returns through, and the hook Notebook uses to graft notes across lists.
    func with(_ newLot: ParkingLot) -> NoteList {
        NoteList(id: id, name: name, accent: accent, lot: newLot)
    }

    // MARK: - Sharing

    /// The notes as plain text for the pasteboard, one "- " bullet per line in list order, so it
    /// pastes as a list into a chat or a doc. Empty for an empty list.
    var copyText: String {
        notes.map { "- \($0.text)" }.joined(separator: "\n")
    }

    // MARK: - Normalization

    private static func normalized(name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func normalized(accent: String?) -> String? {
        guard let raw = accent?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        // One grapheme cluster: a family emoji or a flag is still a single mark.
        return String(raw.prefix(1))
    }
}
