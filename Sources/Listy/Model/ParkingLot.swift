import Foundation

// =============================================
// ParkingLot
// =============================================
//
// One ordered list of notes, as a pure value type. Every mutation returns a new, normalized
// ParkingLot, so all state transitions (add, edit, delete, reorder, restore) are unit-tested with
// no AppKit. The name comes from Focus Pill, where this list held thoughts parked away from the
// focus task.
//
// Order is top to bottom as shown. New notes go on top, directly under the capture field.

struct ParkingLot: Equatable {
    private(set) var notes: [Note]

    init(_ notes: [Note] = []) {
        self.notes = ParkingLot.normalize(notes)
    }

    var count: Int { notes.count }

    // MARK: - Mutations (each returns a new normalized lot)

    /// Add a freshly captured note at the top. Blank or whitespace-only text is ignored.
    func adding(text: String) -> ParkingLot {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return self }
        return ParkingLot([Note(text: trimmed)] + notes)
    }

    /// Put an existing note (with its id) back at `index`, clamped to `0...count`. Used to undo a
    /// removal. A note whose id is already here is a no-op, so an undo can't duplicate a row.
    func inserting(_ note: Note, at index: Int) -> ParkingLot {
        guard !notes.contains(where: { $0.id == note.id }) else { return self }
        var copy = notes
        copy.insert(note, at: min(max(index, 0), copy.count))
        return ParkingLot(copy)
    }

    /// Remove the note with `id`. Unknown id is a no-op.
    func removing(id: String) -> ParkingLot {
        ParkingLot(notes.filter { $0.id != id })
    }

    /// Replace the text of the note with `id`, keeping its id and slot. Blank text is ignored (the
    /// original text stays), so clearing the editor and saving cancels rather than silently
    /// deleting. Deleting is the delete control's job. Unknown id is a no-op.
    func editing(id: String, text: String) -> ParkingLot {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return self }
        return ParkingLot(notes.map { $0.id == id ? Note(id: $0.id, text: trimmed) : $0 })
    }

    /// Move the note with `id` so it is inserted before `index` in the current list.
    /// `index` is clamped to `0...count` (`count` means append at the end). Unknown id is a
    /// no-op; moving a note into the slot it already occupies is a no-op too.
    func moving(id: String, before index: Int) -> ParkingLot {
        guard let from = notes.firstIndex(where: { $0.id == id }) else { return self }
        var dest = min(max(index, 0), notes.count)
        if from < dest { dest -= 1 }
        dest = min(max(dest, 0), notes.count - 1)
        guard from != dest else { return self }
        var copy = notes
        let note = copy.remove(at: from)
        copy.insert(note, at: dest)
        return ParkingLot(copy)
    }

    // MARK: - Normalization

    /// Trim text, drop blank notes, and guarantee unique non-empty ids. Applied on every
    /// construction so nothing invalid is ever held or persisted. There is no cap: Listy never
    /// drops a note on its own.
    private static func normalize(_ input: [Note]) -> [Note] {
        var seen = Set<String>()
        var out: [Note] = []
        for note in input {
            let trimmed = note.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            var id = note.id
            if id.isEmpty || seen.contains(id) { id = UUID().uuidString }
            seen.insert(id)
            out.append(Note(id: id, text: trimmed))
        }
        return out
    }
}
