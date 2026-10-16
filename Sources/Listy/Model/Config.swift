import Foundation

// Shared limits and defaults. AppKit-free, so Model types and tests can read them.
enum Config {
    /// A soft cap on how many lists exist, so the tab strip can't grow without bound. Past it,
    /// adding a list is a no-op. Notes per list have no cap.
    static let maxLists = 20
    /// The name of the list a fresh install starts with.
    static let defaultListName = "Inbox"
    /// The name a list gets from "+", before the user renames it (the tab opens for renaming).
    static let newListName = "New list"
}
