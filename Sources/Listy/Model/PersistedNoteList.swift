import Foundation

// =============================================
// PersistedNoteList
// =============================================
//
// The Codable form of one `NoteList` in the store. It mirrors NoteList's fields (id, name, accent,
// notes) but stays a plain DTO: the domain type wraps a `ParkingLot` and isn't itself Codable, so
// the persistence boundary lives here. Decoding is tolerant (matches `Note` / `PersistedState`): a missing or wrong-typed field
// falls back rather than failing the whole load, so the store can gain or lose fields across
// versions without discarding what the user had.

struct PersistedNoteList: Codable, Equatable {
    var id: String
    var name: String
    var accent: String?
    var notes: [Note]

    init(id: String, name: String, accent: String?, notes: [Note]) {
        self.id = id
        self.name = name
        self.accent = accent
        self.notes = notes
    }

    enum CodingKeys: String, CodingKey { case id, name, accent, notes }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? UUID().uuidString
        name = (try? c.decode(String.self, forKey: .name)) ?? ""
        accent = try? c.decode(String.self, forKey: .accent)
        notes = (try? c.decode([Note].self, forKey: .notes)) ?? []
    }
}

extension PersistedNoteList {
    /// The Codable form of a domain `NoteList`.
    init(_ list: NoteList) {
        self.init(id: list.id, name: list.name, accent: list.accent, notes: list.notes)
    }

    /// Rebuild the domain `NoteList` (which re-normalizes name / accent and wraps the notes in a
    /// `ParkingLot`).
    var noteList: NoteList {
        NoteList(id: id, name: name, accent: accent, lot: ParkingLot(notes))
    }
}
