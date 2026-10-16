import XCTest

// The pure Model/ sources are compiled directly into this test bundle,
// so the types are referenced without importing the app module.

/// In-memory `StateStorage` double so the full save/load path runs without touching
/// real `UserDefaults`.
private final class InMemoryStorage: StateStorage {
    var store: [String: Data] = [:]
    func data(forKey key: String) -> Data? { store[key] }
    func setData(_ data: Data?, forKey key: String) { store[key] = data }
}

final class StateStoreTests: XCTestCase {

    func testLoadWithoutSavedDataReturnsDefault() {
        let store = StateStore(storage: InMemoryStorage(), key: "test.state")
        XCTAssertEqual(store.load(), PersistedState.default)
    }

    func testSaveThenLoadRoundTrips() {
        let storage = InMemoryStorage()
        let store = StateStore(storage: storage, key: "test.state")
        let state = PersistedState(
            lists: [PersistedNoteList(id: "A", name: "Inbox", accent: "📥", notes: [Note(id: "n", text: "milk")])],
            activeListID: "A",
            draft: "half a tho",
            soundsEnabled: false
        )
        store.save(state)
        XCTAssertEqual(store.load(), state)
    }

    func testSaveNormalizesBeforeWriting() {
        let storage = InMemoryStorage()
        let store = StateStore(storage: storage, key: "test.state")
        store.save(PersistedState(lists: [PersistedNoteList(id: "A", name: "x", accent: nil,
                                                            notes: [Note(id: "n", text: "   ")])]))
        XCTAssertEqual(store.load().lists.first?.notes, [])
    }

    func testDefaultKeyIsListys() {
        XCTAssertEqual(StateStore.defaultKey, "listy.state.v1")
    }

    func testLoadWithCorruptDataReturnsDefault() {
        let storage = InMemoryStorage()
        storage.store["test.state"] = Data("this is not json".utf8)
        let store = StateStore(storage: storage, key: "test.state")
        XCTAssertEqual(store.load(), PersistedState.default)
    }

    func testSaveWritesUnderTheGivenKey() {
        let storage = InMemoryStorage()
        let store = StateStore(storage: storage, key: "test.state")
        store.save(.default)
        XCTAssertNotNil(storage.store["test.state"])
    }
}
