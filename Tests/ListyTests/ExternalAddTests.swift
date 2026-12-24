import XCTest

final class ExternalAddTests: XCTestCase {

    func testParsesAddURL() {
        let url = URL(string: "listy://add?text=buy%20milk")!
        XCTAssertEqual(ExternalAdd.parse(url: url), ExternalAdd(text: "buy milk", listName: nil))
    }

    func testParsesAddURLWithList() {
        let url = URL(string: "listy://add?list=Errands&text=buy%20milk")!
        XCTAssertEqual(ExternalAdd.parse(url: url), ExternalAdd(text: "buy milk", listName: "Errands"))
    }

    func testKeepsSurroundingSpaceForTheCaptureRuleToTrim() {
        let url = URL(string: "listy://add?text=%20buy%20")!
        XCTAssertEqual(ExternalAdd.parse(url: url)?.text, " buy ")
    }

    func testPlusIsNotASpace() {
        let url = URL(string: "listy://add?text=buy+milk")!
        XCTAssertEqual(ExternalAdd.parse(url: url)?.text, "buy+milk")
    }

    func testSchemeAndHostAreCaseInsensitive() {
        let url = URL(string: "LISTY://ADD?text=Hi")!
        XCTAssertEqual(ExternalAdd.parse(url: url), ExternalAdd(text: "Hi", listName: nil))
    }

    func testPathFormIsAnAddCommand() {
        let url = URL(string: "listy:///add?text=Hi")!
        XCTAssertEqual(ExternalAdd.parse(url: url)?.text, "Hi")
    }

    func testEmptyListMeansTheActiveList() {
        let url = URL(string: "listy://add?text=hi&list=%20")!
        XCTAssertNil(ExternalAdd.parse(url: url)?.listName)
    }

    func testTrimsTheListName() {
        let url = URL(string: "listy://add?text=hi&list=%20Inbox%20")!
        XCTAssertEqual(ExternalAdd.parse(url: url)?.listName, "Inbox")
    }

    func testRejectsBlankOrMissingText() {
        XCTAssertNil(ExternalAdd.parse(url: URL(string: "listy://add?text=%20")!))
        XCTAssertNil(ExternalAdd.parse(url: URL(string: "listy://add")!))
        XCTAssertNil(ExternalAdd.parse(url: URL(string: "listy://add?list=Inbox")!))
    }

    func testRejectsOtherURLs() {
        XCTAssertNil(ExternalAdd.parse(url: URL(string: "listy://open?text=hi")!))
        XCTAssertNil(ExternalAdd.parse(url: URL(string: "listy://add/extra?text=hi")!))
        XCTAssertNil(ExternalAdd.parse(url: URL(string: "https://example.com/add?text=hi")!))
    }

    func testParsesNotificationUserInfo() {
        let info: [AnyHashable: Any] = ["text": " buy milk ", "list": " Inbox ", "other": 1]
        XCTAssertEqual(ExternalAdd.parse(userInfo: info), ExternalAdd(text: " buy milk ", listName: "Inbox"))
    }

    func testNotificationWithoutTextIsNil() {
        XCTAssertNil(ExternalAdd.parse(userInfo: ["list": "Inbox"]))
        XCTAssertNil(ExternalAdd.parse(userInfo: ["text": "  "]))
        XCTAssertNil(ExternalAdd.parse(userInfo: nil))
    }

    func testNotificationIgnoresANonStringList() {
        let info: [AnyHashable: Any] = ["text": "hi", "list": 3]
        XCTAssertEqual(ExternalAdd.parse(userInfo: info), ExternalAdd(text: "hi", listName: nil))
    }
}
