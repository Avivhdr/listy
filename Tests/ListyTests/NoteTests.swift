import XCTest

// The pure Model/ sources are compiled directly into this test bundle,
// so the types are referenced without importing the app module.

final class NoteTests: XCTestCase {

    func testDefaultInitFillsId() {
        let note = Note(text: "call the bank")
        XCTAssertFalse(note.id.isEmpty)
        XCTAssertEqual(note.text, "call the bank")
    }

    func testRoundTripPreservesValues() throws {
        let original = Note(id: "n1", text: "reply to Sam")
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(Note.self, from: data)
        XCTAssertEqual(decoded, original)
    }

    func testEncodeDoesNotWriteDone() throws {
        let data = try JSONEncoder().encode(Note(id: "n1", text: "x"))
        let obj = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        XCTAssertNil(obj["done"])
        XCTAssertEqual(obj["id"] as? String, "n1")
        XCTAssertEqual(obj["text"] as? String, "x")
    }

    func testLegacyDoneKeyIsIgnoredAndNoteStillLoads() throws {
        let json = Data(#"{"id":"n1","text":"x","done":true}"#.utf8)
        let decoded = try JSONDecoder().decode(Note.self, from: json)
        XCTAssertEqual(decoded.id, "n1")
        XCTAssertEqual(decoded.text, "x")
    }

    func testMissingIdIsRegeneratedNonEmpty() throws {
        let json = Data(#"{"text":"x","done":true}"#.utf8)
        let decoded = try JSONDecoder().decode(Note.self, from: json)
        XCTAssertFalse(decoded.id.isEmpty)
        XCTAssertEqual(decoded.text, "x")
    }
}
