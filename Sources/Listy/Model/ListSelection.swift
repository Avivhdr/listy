import Foundation

// =============================================
// ListSelection
// =============================================
//
// Where the keyboard is in the panel: the capture field, or one row of the active list. ↓ from
// the field enters the rows, ↑ from the first row returns to the field, and removing the selected
// row keeps the keyboard on a neighbour. AppKit-free so the rules are unit-tested; the panel view
// only applies the result.

enum ListSelection: Equatable {
    case field
    case row(Int)

    /// ↓: field to the first row (if any), row to the next one, staying on the last.
    func down(count: Int) -> ListSelection {
        switch self {
        case .field: return count > 0 ? .row(0) : .field
        case .row(let i): return count > 0 ? .row(min(i + 1, count - 1)) : .field
        }
    }

    /// ↑: row to the previous one, the first row back to the field.
    func up(count: Int) -> ListSelection {
        switch self {
        case .field: return .field
        case .row(let i): return i <= 0 || count == 0 ? .field : .row(min(i - 1, count - 1))
        }
    }

    /// After the selected row is removed and `count` rows remain: stay on the same index (the row
    /// below slides up into it), or step back to the new last row, or return to the field when the
    /// list is empty.
    func afterRemoval(remaining count: Int) -> ListSelection {
        guard case .row(let i) = self else { return self }
        return count == 0 ? .field : .row(min(i, count - 1))
    }

    /// Clamp into a list that now has `count` rows (it was re-rendered or switched).
    func clamped(count: Int) -> ListSelection {
        guard case .row(let i) = self else { return self }
        return count == 0 ? .field : .row(min(max(i, 0), count - 1))
    }
}
