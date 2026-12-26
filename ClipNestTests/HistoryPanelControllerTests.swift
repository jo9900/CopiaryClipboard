import AppKit
import XCTest
@testable import ClipNest

@MainActor
final class HistoryPanelControllerTests: XCTestCase {
    func testCommandsActOnTheVisibleList() throws {
        let suite = "ClipNestTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        let store = HistoryStore(fileURL: directory.appendingPathComponent("history.json"))
        let pasteboard = NSPasteboard.withUniqueName()
        let panel = HistoryPanelController(
            store: store, monitor: ClipboardMonitor(store: store, pasteboard: pasteboard, defaults: defaults))
        defer {
            panel.shutdown()
            pasteboard.releaseGlobally()
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: directory)
        }
        XCTAssertFalse(panel.perform(.copySelected))
        for text in ["one", "two", "three"] { store.add(text) }

        panel.perform(.copyNumber(2))
        XCTAssertEqual(pasteboard.string(forType: .string), "two")
        XCTAssertTrue(panel.perform(.copyNumber(9)))
        XCTAssertEqual(pasteboard.string(forType: .string), "two")

        panel.perform(.move(2))
        panel.perform(.togglePin)
        XCTAssertEqual(store.entries.map(\.text), ["one", "three", "two"])
        panel.perform(.copyNumber(1))
        XCTAssertEqual(pasteboard.string(forType: .string), "one")

        panel.perform(.togglePreview)
        XCTAssertTrue(panel.selection.isPreviewing)
        panel.perform(.escape)
        XCTAssertFalse(panel.selection.isPreviewing)

        // Numbers follow the search results, and Command-Delete then edits the search text.
        panel.selection.query = "t"
        XCTAssertFalse(panel.perform(.delete))
        XCTAssertEqual(store.entries.count, 3)
        panel.perform(.copyNumber(2))
        XCTAssertEqual(pasteboard.string(forType: .string), "two")

        panel.selection.query = ""
        panel.perform(.delete)
        XCTAssertEqual(store.entries.map(\.text), ["one", "two"])
        panel.perform(.copySelected)
        XCTAssertEqual(pasteboard.string(forType: .string), "two")
    }
}
