import Foundation

// =============================================
// UndoHistory
// =============================================
//
// The notes that left by check-off or delete, newest last, so ⌘Z can put them back one at a time.
// It lives in memory only: quitting clears it. Bounded so a long day of check-offs can't grow it
// without limit.

struct UndoHistory: Equatable {
    static let limit = 50

    private(set) var removed: [RemovedNote] = []

    var isEmpty: Bool { removed.isEmpty }

    /// Record a removal. Past `limit`, the oldest entry is forgotten.
    func pushing(_ entry: RemovedNote) -> UndoHistory {
        var copy = self
        copy.removed.append(entry)
        if copy.removed.count > UndoHistory.limit {
            copy.removed.removeFirst(copy.removed.count - UndoHistory.limit)
        }
        return copy
    }

    /// The most recent removal and the history without it, or nil when there's nothing to undo.
    func popping() -> (history: UndoHistory, entry: RemovedNote)? {
        guard let last = removed.last else { return nil }
        var copy = self
        copy.removed.removeLast()
        return (copy, last)
    }
}
