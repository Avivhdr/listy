import Foundation

// =============================================
// PersistedState
// =============================================
//
// Everything Listy keeps across launches: the lists, which one is active, the capture field's
// draft, the two global shortcuts, and the sound switch. A pure value type, so the whole
// round-trip (encode, store, decode, normalize) runs in unit tests and a corrupt or hand-edited
// store can never produce a broken panel.

struct PersistedState: Equatable {
    /// The note lists. Empty on a fresh install; `ListController` creates the first one.
    var lists: [PersistedNoteList] = []
    /// The id of the list the panel shows; `nil` falls back to the first list.
    var activeListID: String? = nil
    /// Text typed into the capture field but not yet added. Kept exactly as typed, spaces
    /// included, so reopening the panel puts the cursor back where you left off.
    var draft: String = ""
    /// The global shortcut that opens and closes the list.
    var openListHotKey: KeyCombo = .openListDefault
    /// The global shortcut that opens only the capture field.
    var quickAddHotKey: KeyCombo = .quickAddDefault
    /// Check-off and list-emptied sounds.
    var soundsEnabled: Bool = true
    /// Light, dark, or follow macOS.
    var appearance: AppearanceMode = .system
    /// Set once Listy has registered itself to launch at login on first run. After that the
    /// system's login item setting is the source of truth, so turning it off in System Settings
    /// sticks.
    var didSetUpLaunchAtLogin: Bool = false

    static let `default` = PersistedState()

    /// Clamp every field into a usable range. Applied on both save and load.
    func normalized() -> PersistedState {
        var out = self
        let notes = PersistedState.normalizedLists(lists, activeListID: activeListID)
        out.lists = notes.lists
        out.activeListID = notes.activeListID
        out.draft = draft.replacingOccurrences(of: "\n", with: " ")
        out.openListHotKey = PersistedState.normalizedHotKey(openListHotKey, fallback: .openListDefault)
        out.quickAddHotKey = PersistedState.normalizedHotKey(quickAddHotKey, fallback: .quickAddDefault)
        // Two shortcuts on one combo would make one of them dead. The list shortcut wins.
        if out.quickAddHotKey == out.openListHotKey {
            out.quickAddHotKey = out.openListHotKey == .quickAddDefault ? .openListDefault : .quickAddDefault
        }
        return out
    }

    /// Round-trip the lists through `Notebook`, which enforces its invariants (unique list ids,
    /// note ids unique across the whole notebook) and, per list, the `ParkingLot` rules. Empty
    /// stays empty: a fresh install carries no lists.
    private static func normalizedLists(_ lists: [PersistedNoteList], activeListID: String?)
        -> (lists: [PersistedNoteList], activeListID: String?) {
        guard !lists.isEmpty else { return ([], nil) }
        let notebook = Notebook(lists: lists.map(\.noteList), activeListID: activeListID)
        return (notebook.lists.map(PersistedNoteList.init), notebook.activeListID)
    }

    /// A global hotkey needs at least one modifier (a bare letter would swallow that key
    /// system-wide) and a glyph to display. Anything else falls back to the shipped default.
    private static func normalizedHotKey(_ value: KeyCombo, fallback: KeyCombo) -> KeyCombo {
        guard !value.modifiers.isEmpty, !value.keyGlyph.isEmpty else { return fallback }
        return value
    }
}

extension PersistedState: Codable {
    enum CodingKeys: String, CodingKey {
        case lists, activeListID, draft, openListHotKey, quickAddHotKey, soundsEnabled
        case appearance, didSetUpLaunchAtLogin
    }

    // Tolerant: a missing or wrong-typed field falls back to its default rather than failing the
    // whole load, so the store can gain or lose fields across versions without losing notes.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = PersistedState.default
        lists = (try? c.decode([PersistedNoteList].self, forKey: .lists)) ?? d.lists
        activeListID = try? c.decode(String.self, forKey: .activeListID)
        draft = (try? c.decode(String.self, forKey: .draft)) ?? d.draft
        openListHotKey = (try? c.decode(KeyCombo.self, forKey: .openListHotKey)) ?? d.openListHotKey
        quickAddHotKey = (try? c.decode(KeyCombo.self, forKey: .quickAddHotKey)) ?? d.quickAddHotKey
        soundsEnabled = (try? c.decode(Bool.self, forKey: .soundsEnabled)) ?? d.soundsEnabled
        appearance = (try? c.decode(AppearanceMode.self, forKey: .appearance)) ?? d.appearance
        didSetUpLaunchAtLogin = (try? c.decode(Bool.self, forKey: .didSetUpLaunchAtLogin))
            ?? d.didSetUpLaunchAtLogin
    }
}
