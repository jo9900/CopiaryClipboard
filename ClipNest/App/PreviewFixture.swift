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

    /// Store listing content from docs/store, passed as JSON so the sandboxed app needs no file access.
    private struct Listing: Decodable {
        let sampleClips: [String]
        let samplePins: [String]
        let sampleQuery: String
        let searchClips: [String]
        let previewClip: String
    }

    private let listing = ProcessInfo.processInfo.environment["CLIPNEST_PREVIEW_LISTING"]
        .flatMap { try? JSONDecoder().decode(Listing.self, from: Data($0.utf8)) }

    var query: String { listing?.sampleQuery ?? "copiary" }

    init() {
        switch ProcessInfo.processInfo.environment["CLIPNEST_PREVIEW_APPEARANCE"] {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        default: break
        }
        store = HistoryStore(fileURL: directory.appendingPathComponent("history.json"))
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        monitor = ClipboardMonitor(store: store, pasteboard: pasteboard, defaults: defaults)
        if ProcessInfo.processInfo.environment["CLIPNEST_PREVIEW"] != "empty" {
            monitor.enable()
            if let listing {
                for text in listing.samplePins {
                    store.add(text)
                    if let entry = store.recent.first { store.togglePin(entry.id) }
                }
                let mode = ProcessInfo.processInfo.environment["CLIPNEST_PREVIEW"]
                if mode == "search" { listing.searchClips.reversed().forEach { store.add($0) } }
                listing.sampleClips.reversed().forEach { store.add($0) }
                if mode == "detail" { store.add(listing.previewClip) }
                return
            }
            let samples = [
                String(repeating: "An early sentence. ", count: 20) + "Copiary shows the part that matches.",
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
            store.entries.first { $0.text.hasPrefix("Best") }.map { _ = store.togglePin($0.id) }
            if ProcessInfo.processInfo.environment["CLIPNEST_PREVIEW"] == "many" {
                for index in 1...25 { store.add(String(repeating: "Long clip \(index) with several words. ", count: index)) }
            }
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
