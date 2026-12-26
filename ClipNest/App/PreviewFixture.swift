#if DEBUG
import AppKit

/// Isolated content for UI review and screenshots; never reads the general clipboard.
@MainActor
final class PreviewFixture {
    let store: HistoryStore
    let monitor: ClipboardMonitor
    let defaults: UserDefaults
    private let pasteboard = NSPasteboard.withUniqueName()
    private let suite = "com.jo9900.ClipNest.Preview"
    private let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    init() {
        if ProcessInfo.processInfo.environment["CLIPNEST_PREVIEW_APPEARANCE"] == "light" {
            NSApp.appearance = NSAppearance(named: .aqua)
        }
        store = HistoryStore(fileURL: directory.appendingPathComponent("history.json"))
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        monitor = ClipboardMonitor(store: store, pasteboard: pasteboard, defaults: defaults)
        if ProcessInfo.processInfo.environment["CLIPNEST_PREVIEW"] != "empty" {
            monitor.enable()
            let samples = [
                "Best regards,\nThe Copiary Team",
                "#0F9D8A",
                "Design is how it works.",
                "Caf\u{e9} cr\u{e8}me, d\u{e9}j\u{e0} vu.",
                "let idea = \"Keep it simple.\"",
                "https://developer.apple.com/swift/",
                "A place for the things you want to come back to."
            ]
            for (index, text) in samples.enumerated() {
                store.add(text, at: Date().addingTimeInterval(Double(index - samples.count) * 60))
            }
            store.recent.last.map { _ = store.togglePin($0.id) }
        }
    }

    func cleanUp() {
        monitor.stop()
        pasteboard.releaseGlobally()
        UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: directory)
    }
}
#endif
