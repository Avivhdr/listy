import Foundation

// =============================================
// Note
// =============================================
//
// One note on a list. A pure value type (no AppKit) so ParkingLot's transitions and the whole
// persistence round-trip run in the hostless test bundle. Identity is a stable string id so a
// row, a delete, a check-off or an undo targets one exact note even as its text changes.

struct Note: Equatable {
    /// Stable identity for rows, delete, check-off and undo. Defaults to a fresh UUID string.
    var id: String
    /// The note's text.
    var text: String

    init(id: String = UUID().uuidString, text: String) {
        self.id = id
        self.text = text
    }
}

extension Note: Codable {
    enum CodingKeys: String, CodingKey { case id, text }

    // Tolerant decode (matches PersistedState): a missing or blank field falls back rather than
    // failing the whole load, so the store can gain or lose fields across versions. A blank
    // `text` yields an empty note that `ParkingLot` later drops.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? UUID().uuidString
        text = (try? c.decode(String.self, forKey: .text)) ?? ""
    }
}
