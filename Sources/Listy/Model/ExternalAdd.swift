import Foundation

// =============================================
// ExternalAdd
// =============================================
//
// One request to capture a note from outside the panel: a `listy://add` URL, or the userInfo of
// the Release-safe distributed notification. Parsing lives here so the rules (what is an add
// command, what is a blank, when `list` counts) are unit-tested with no AppKit. The app applies
// a parsed request with `Notebook.addingNote(text:toListNamed:)`, the same transition as Enter
// in the capture field.

struct ExternalAdd: Equatable {
    /// The note text as supplied. `ParkingLot.adding` trims it and drops a blank.
    var text: String
    /// The list to capture into. `nil` means the active list. A non-nil name is already trimmed.
    var listName: String?

    /// `listy://add?text=<urlencoded>` with an optional `&list=<name>`.
    /// Any other URL, or a missing or blank `text`, is nil. `+` is not a space: use `%20`.
    static func parse(url: URL) -> ExternalAdd? {
        guard isAddCommand(url),
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let text = items.first(where: { $0.name == "text" })?.value,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let list = items.first(where: { $0.name == "list" })?.value
        return ExternalAdd(text: text, listName: trimmedName(list))
    }

    /// Notification userInfo. `text` is required. `list` is optional. Other keys are ignored.
    static func parse(userInfo: [AnyHashable: Any]?) -> ExternalAdd? {
        guard let text = userInfo?["text"] as? String,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return ExternalAdd(text: text, listName: trimmedName(userInfo?["list"] as? String))
    }

    /// `listy://add` (host) or `listy:///add` (path). The scheme and the command are
    /// case-insensitive. A host of `add` with any extra path is not a command.
    private static func isAddCommand(_ url: URL) -> Bool {
        guard url.scheme?.caseInsensitiveCompare("listy") == .orderedSame else { return false }
        let host = url.host ?? ""
        let path = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if host.isEmpty { return path.caseInsensitiveCompare("add") == .orderedSame }
        return host.caseInsensitiveCompare("add") == .orderedSame && path.isEmpty
    }

    /// A missing or blank name means "the active list".
    private static func trimmedName(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
