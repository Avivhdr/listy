import Foundation

// =============================================
// StateStore
// =============================================
//
// A thin, injectable persistence layer for `PersistedState`. It encodes the state to JSON and
// keeps it under a single key. The backing store is abstracted behind `StateStorage` so tests
// can drive the full save/load path with an in-memory double, never touching real defaults.

/// Minimal key–value backing used by `StateStore`. `UserDefaults` conforms out of the box.
protocol StateStorage: AnyObject {
    func data(forKey key: String) -> Data?
    func setData(_ data: Data?, forKey key: String)
}

extension UserDefaults: StateStorage {
    func setData(_ data: Data?, forKey key: String) { set(data, forKey: key) }
}

final class StateStore {
    /// Versioned so a future incompatible format can migrate under a new key.
    static let defaultKey = "listy.state.v1"

    private let storage: StateStorage
    private let key: String

    init(storage: StateStorage = UserDefaults.standard, key: String = StateStore.defaultKey) {
        self.storage = storage
        self.key = key
    }

    /// Reads persisted state, falling back to defaults for missing or corrupt data. The result
    /// is always normalized, so callers can use it without re-validating.
    func load() -> PersistedState {
        guard let data = storage.data(forKey: key),
              let decoded = try? JSONDecoder().decode(PersistedState.self, from: data) else {
            return .default
        }
        return decoded.normalized()
    }

    /// Writes the given state, normalizing first so nothing invalid is ever stored.
    func save(_ state: PersistedState) {
        guard let data = try? JSONEncoder().encode(state.normalized()) else { return }
        storage.setData(data, forKey: key)
    }
}
