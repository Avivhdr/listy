import Foundation

// =============================================
// Notebook
// =============================================
//
// The whole set of note lists plus which one is showing. Holds one or more `NoteList`s (always at
// least one after normalization) and the id of the active list. A pure value type: list management
// (add / delete / reorder / rename / accent), note operations, and cross-list moves all return a
// new, normalized Notebook and are unit-tested with no AppKit. The panel renders a Notebook and
// reports intents back to ListController, which applies them here.
//
// Invariants, enforced on every construction (see `normalize`): at least one list exists, list ids
// are unique and non-empty, and note ids are unique across the *whole* notebook (a hand-edited
// store could otherwise repeat one and make a move target two rows at once).

struct Notebook: Equatable {
    private(set) var lists: [NoteList]
    private(set) var activeListID: String

    init(lists: [NoteList], activeListID: String? = nil) {
        let normalized = Notebook.normalize(lists)
        self.lists = normalized
        if let activeListID, normalized.contains(where: { $0.id == activeListID }) {
            self.activeListID = activeListID
        } else {
            self.activeListID = normalized[0].id
        }
    }

    // MARK: - Derived

    var activeList: NoteList { lists.first(where: { $0.id == activeListID }) ?? lists[0] }

    private var activeIndex: Int { lists.firstIndex(where: { $0.id == activeListID }) ?? 0 }

    // MARK: - Active selection

    /// Show a different list. Unknown id is a no-op.
    func activating(id: String) -> Notebook {
        guard lists.contains(where: { $0.id == id }) else { return self }
        return Notebook(lists: lists, activeListID: id)
    }

    // MARK: - List management

    /// Append a new list and make it active. Duplicate names are allowed by design. A soft cap
    /// (`Config.maxLists`) keeps the tab strip from growing without bound; past it this is a no-op.
    func addingList(named name: String, accent: String? = nil) -> Notebook {
        guard lists.count < Config.maxLists else { return self }
        let list = NoteList(name: name, accent: accent)
        return Notebook(lists: lists + [list], activeListID: list.id)
    }

    /// Delete a list, moving its notes to the bottom of the neighbour on its left (or the new first
    /// list, if it was first) so a note is never lost. Deleting the only list has no neighbour to
    /// hand its notes to, so it clears them: a fresh, empty list takes its place, keeping a home for
    /// the next capture. Unknown id is a no-op.
    func removingList(id: String) -> Notebook {
        guard let index = lists.firstIndex(where: { $0.id == id }) else { return self }
        if lists.count == 1 { return Notebook(lists: [NoteList(name: Config.defaultListName)]) }
        let removed = lists[index]
        var remaining = lists
        remaining.remove(at: index)

        let neighbour = index > 0 ? index - 1 : 0
        if !removed.notes.isEmpty {
            let target = remaining[neighbour]
            remaining[neighbour] = target.with(ParkingLot(target.notes + removed.notes))
        }
        // If the active list was the one deleted, follow the notes to their new home.
        let newActive = activeListID == id ? remaining[neighbour].id : activeListID
        return Notebook(lists: remaining, activeListID: newActive)
    }

    /// Rename a list. Blank names are ignored (see `NoteList.renamed`). Unknown id is a no-op.
    func renamingList(id: String, to name: String) -> Notebook {
        Notebook(lists: lists.map { $0.id == id ? $0.renamed(to: name) : $0 }, activeListID: activeListID)
    }

    /// Set or clear a list's emoji accent. Unknown id is a no-op.
    func settingAccent(id: String, accent: String?) -> Notebook {
        Notebook(lists: lists.map { $0.id == id ? $0.withAccent(accent) : $0 }, activeListID: activeListID)
    }

    /// Reorder the lists: move the list with `id` so it sits before `index`. Same insert-before
    /// clamping and no-op rules as reordering notes (`ParkingLot.moving`). Unknown id is a no-op.
    func movingList(id: String, before index: Int) -> Notebook {
        guard let from = lists.firstIndex(where: { $0.id == id }) else { return self }
        var dest = min(max(index, 0), lists.count)
        if from < dest { dest -= 1 }
        dest = min(max(dest, 0), lists.count - 1)
        guard from != dest else { return self }
        var copy = lists
        let moved = copy.remove(at: from)
        copy.insert(moved, at: dest)
        return Notebook(lists: copy, activeListID: activeListID)
    }

    // MARK: - Note operations

    /// Capture a note at the top of a list. Blank or whitespace-only text is ignored, the same
    /// rule as the capture field. `listName == nil` (or a blank name) uses the active list.
    /// Otherwise the first list whose name equals `listName`, after trimming, receives the note,
    /// and the active list stays as it was. An unknown name is a no-op.
    func addingNote(text: String, toListNamed listName: String? = nil) -> Notebook {
        let index: Int
        if let listName {
            let name = listName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty {
                guard let found = lists.firstIndex(where: { $0.name == name }) else { return self }
                index = found
            } else {
                index = activeIndex
            }
        } else {
            index = activeIndex
        }
        var copy = lists
        copy[index] = copy[index].adding(text: text)
        return Notebook(lists: copy, activeListID: activeListID)
    }

    /// Delete / edit / reorder a note within whichever list holds it. Only the active list's rows
    /// are visible, so in practice that is the active list; searching every list keeps it correct
    /// regardless and costs nothing at these sizes.
    func removingNote(id: String) -> Notebook {
        replacingListContaining(noteID: id) { $0.removing(id: id) }
    }
    func editingNote(id: String, text: String) -> Notebook {
        replacingListContaining(noteID: id) { $0.editing(id: id, text: text) }
    }
    func movingNote(id: String, before index: Int) -> Notebook {
        replacingListContaining(noteID: id) { $0.moving(id: id, before: index) }
    }

    /// Move a note from whichever list holds it into `toListID`, inserted before `index`. A move
    /// into the note's own list is just a reorder. Unknown note or target is a no-op.
    func movingNote(id: String, toListID: String, before index: Int) -> Notebook {
        guard let sourceIndex = lists.firstIndex(where: { $0.notes.contains(where: { $0.id == id }) }),
              let note = lists[sourceIndex].notes.first(where: { $0.id == id }),
              let destIndex = lists.firstIndex(where: { $0.id == toListID }) else { return self }
        if sourceIndex == destIndex { return movingNote(id: id, before: index) }

        var copy = lists
        copy[sourceIndex] = copy[sourceIndex].removing(id: id)
        let target = copy[destIndex]
        var targetNotes = target.notes
        targetNotes.insert(note, at: min(max(index, 0), targetNotes.count))
        copy[destIndex] = target.with(ParkingLot(targetNotes))
        return Notebook(lists: copy, activeListID: activeListID)
    }

    // MARK: - Removal with undo

    /// Remove the note with `id` and return what an undo needs to put it back: the note itself,
    /// the list it was on, and its index there. Check-off and delete both come through here.
    /// Unknown id returns nil.
    func removingNoteRecorded(id: String) -> (notebook: Notebook, removed: RemovedNote)? {
        guard let listIndex = lists.firstIndex(where: { $0.notes.contains(where: { $0.id == id }) }),
              let noteIndex = lists[listIndex].notes.firstIndex(where: { $0.id == id }) else { return nil }
        let list = lists[listIndex]
        let removed = RemovedNote(note: list.notes[noteIndex], listID: list.id, index: noteIndex)
        return (removingNote(id: id), removed)
    }

    /// Put a removed note back where it was. If its list has since been deleted, it goes to the top
    /// of the active list instead. If a note with the same id is already in the notebook, this is a
    /// no-op, so replaying an undo can't duplicate a row. The active list doesn't change.
    func restoring(_ removed: RemovedNote) -> Notebook {
        guard !lists.contains(where: { $0.notes.contains(where: { $0.id == removed.note.id }) }) else {
            return self
        }
        var copy = lists
        if let index = copy.firstIndex(where: { $0.id == removed.listID }) {
            copy[index] = copy[index].inserting(removed.note, at: removed.index)
        } else {
            copy[activeIndex] = copy[activeIndex].inserting(removed.note, at: 0)
        }
        return Notebook(lists: copy, activeListID: activeListID)
    }

    /// The list that currently holds the note with `id`, if any.
    func listID(containingNote id: String) -> String? {
        lists.first(where: { $0.notes.contains(where: { $0.id == id }) })?.id
    }

    // MARK: - Helpers

    private func replacingActive(_ transform: (NoteList) -> NoteList) -> Notebook {
        var copy = lists
        copy[activeIndex] = transform(copy[activeIndex])
        return Notebook(lists: copy, activeListID: activeListID)
    }

    private func replacingListContaining(noteID: String, _ transform: (NoteList) -> NoteList) -> Notebook {
        guard let index = lists.firstIndex(where: { $0.notes.contains(where: { $0.id == noteID }) }) else {
            return self
        }
        var copy = lists
        copy[index] = transform(copy[index])
        return Notebook(lists: copy, activeListID: activeListID)
    }

    // MARK: - Normalization

    /// Guarantee the invariants: at least one list, unique non-empty list ids, and note ids unique
    /// across the whole notebook. Per-list note rules (trim, drop blanks, cap) already run inside
    /// `ParkingLot`; this adds the cross-list id uniqueness a single lot can't see.
    private static func normalize(_ input: [NoteList]) -> [NoteList] {
        var seenListIDs = Set<String>()
        var seenNoteIDs = Set<String>()
        var out: [NoteList] = []
        for list in input {
            var listID = list.id
            if listID.isEmpty || seenListIDs.contains(listID) { listID = UUID().uuidString }
            seenListIDs.insert(listID)

            var notes: [Note] = []
            for note in list.notes {
                var noteID = note.id
                if noteID.isEmpty || seenNoteIDs.contains(noteID) { noteID = UUID().uuidString }
                seenNoteIDs.insert(noteID)
                notes.append(Note(id: noteID, text: note.text))
            }
            out.append(NoteList(id: listID, name: list.name, accent: list.accent, lot: ParkingLot(notes)))
        }
        return out.isEmpty ? [NoteList(name: "")] : out
    }
}

/// A note that left the notebook by check-off or delete, with where it was, so undo can put it back.
struct RemovedNote: Equatable {
    let note: Note
    let listID: String
    let index: Int
}
