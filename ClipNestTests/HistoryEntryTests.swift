import XCTest
@testable import ClipNest

final class HistoryEntryTests: XCTestCase {
    func testOnlyAWholeWebAddressIsALink() {
        XCTAssertEqual(HistoryEntry(text: " https://example.com/a?b=c\n").link?.absoluteString, "https://example.com/a?b=c")
        for text in ["https://example.com and more text", "https://example.com\nhttps://example.org",
                     "file:///etc/passwd", "javascript:alert(1)", "https://", "example.com"] {
            XCTAssertNil(HistoryEntry(text: text).link, text)
        }
    }

    func testHexColors() throws {
        XCTAssertEqual(HistoryEntry(text: "#FF0000").color, [1, 0, 0, 1])
        XCTAssertEqual(HistoryEntry(text: " #0f0 ").color, [0, 1, 0, 1])
        XCTAssertEqual(HistoryEntry(text: "#fff").color, [1, 1, 1, 1])
        XCTAssertEqual(try XCTUnwrap(HistoryEntry(text: "#00000080").color?.last), 0.5, accuracy: 0.01)
        for text in ["#123", "#12", "FF0000", "#GGGGGG", "#FF0000 is red"] {
            XCTAssertNil(HistoryEntry(text: text).color, text)
        }
    }

    func testPreviewSkipsLeadingSpaceAndSnippetShowsDeepMatch() {
        XCTAssertEqual(HistoryEntry(text: String(repeating: "\n", count: 500) + "hello\n  world").preview, "hello world")
        let entry = HistoryEntry(text: String(repeating: "word ", count: 200) + "Needle end")
        XCTAssertFalse(entry.preview.contains("Needle"))
        XCTAssertTrue(entry.snippet(matching: "needle").hasPrefix("…"))
        XCTAssertTrue(entry.snippet(matching: "needle").contains("Needle end"))
        XCTAssertEqual(entry.snippet(matching: "word"), entry.preview)
        XCTAssertEqual(entry.snippet(matching: ""), entry.preview)
    }

    func testTransforms() {
        let text = "  Hello \n\n\tWorld  "
        XCTAssertEqual(TextTransform.trimmed.apply(to: text), "Hello \n\n\tWorld")
        XCTAssertEqual(TextTransform.singleLine.apply(to: text), "Hello World")
        XCTAssertEqual(TextTransform.uppercase.apply(to: "abc"), "ABC")
        XCTAssertEqual(TextTransform.lowercase.apply(to: "ABC"), "abc")
    }

    func testHighlightKeepsTheText() {
        let result = HistoryRow.highlight("cafe", in: "A Caf\u{e9}, a cafe")
        XCTAssertEqual(String(result.characters), "A Caf\u{e9}, a cafe")
        XCTAssertEqual(result.runs.filter { $0.backgroundColor != nil }.count, 2)
    }
}
