import AppKit
import XCTest
@testable import ClipNest

final class PanelCommandTests: XCTestCase {
    func testKeysMapToCommands() {
        XCTAssertEqual(PanelCommand(keyCode: 53, characters: nil, flags: []), .escape)
        XCTAssertEqual(PanelCommand(keyCode: 125, characters: nil, flags: [.function, .numericPad]), .move(1))
        XCTAssertEqual(PanelCommand(keyCode: 36, characters: nil, flags: .capsLock), .copySelected)
        XCTAssertEqual(PanelCommand(keyCode: 22, characters: "6", flags: .command), .copyNumber(6))
        XCTAssertEqual(PanelCommand(keyCode: 23, characters: "5", flags: .command), .copyNumber(5))
        XCTAssertEqual(PanelCommand(keyCode: 35, characters: "P", flags: .command), .togglePin)
        XCTAssertEqual(PanelCommand(keyCode: 51, characters: nil, flags: .command), .delete)
        // Typing and text editing keys stay with the search field.
        XCTAssertNil(PanelCommand(keyCode: 35, characters: "p", flags: []))
        XCTAssertNil(PanelCommand(keyCode: 8, characters: "c", flags: .command))
        XCTAssertNil(PanelCommand(keyCode: 18, characters: "1", flags: [.command, .shift]))
        XCTAssertNil(PanelCommand(keyCode: 51, characters: nil, flags: []))
    }

    func testGlobalShortcutsNeedTwoModifiers() throws {
        let shortcut = try XCTUnwrap(Shortcut(keyCode: 9, flags: [.command, .option], characters: "v"))
        XCTAssertEqual(shortcut, .standard)
        XCTAssertEqual(shortcut.label, "\u{2325}\u{2318}V")
        XCTAssertEqual(try JSONDecoder().decode(Shortcut.self, from: JSONEncoder().encode(shortcut)), shortcut)
        XCTAssertEqual(Shortcut(keyCode: 49, flags: [.control, .shift], characters: " ")?.label, "\u{2303}\u{21E7}Space")
        XCTAssertNil(Shortcut(keyCode: 9, flags: .command, characters: "v"))
        XCTAssertNil(Shortcut(keyCode: 9, flags: [.option, .shift], characters: "v"))
        XCTAssertNil(Shortcut(keyCode: 9, flags: [.command, .option], characters: nil))
    }
}
