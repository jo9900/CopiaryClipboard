import AppKit
import Combine

@MainActor
final class ShortcutManager: NSObject, ObservableObject {
    @Published private(set) var shortcut: Shortcut
    @Published private(set) var isRegistered = false
    @Published private(set) var isRecording = false
    @Published private(set) var issue: String?

    private let defaults: UserDefaults
    private let hotKey: GlobalHotKey
    private var keyMonitor: Any?
    private static let key = "openShortcut"

    init(defaults: UserDefaults = .standard, action: @escaping () -> Void) {
        self.defaults = defaults
        shortcut = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) } ?? .standard
        hotKey = GlobalHotKey(action: action)
        super.init()
        isRegistered = hotKey.register(shortcut)
    }

    func startRecording() {
        guard !isRecording else { return }
        issue = nil
        isRecording = true
        // The current shortcut must reach the recorder instead of opening the panel.
        hotKey.unregister()
        isRegistered = false
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.record(event)
            return nil
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(cancelRecording), name: NSWindow.didResignKeyNotification, object: nil)
    }

    @objc func cancelRecording() {
        guard isRecording else { return }
        stopRecording()
        isRegistered = hotKey.register(shortcut)
    }

    func restoreDefault() {
        stopRecording()
        use(.standard)
    }

    func shutdown() {
        stopRecording()
        hotKey.shutdown()
    }

    private func record(_ event: NSEvent) {
        let flags = event.modifierFlags
        if event.keyCode == 53, flags.intersection([.command, .option, .control, .shift]).isEmpty { return cancelRecording() }
        guard let candidate = Shortcut(keyCode: event.keyCode, flags: flags,
                                       characters: event.characters(byApplyingModifiers: [])) else {
            issue = String(localized: "Use ⌘ or ⌃ together with another modifier key.")
            return
        }
        stopRecording()
        use(candidate)
    }

    private func use(_ candidate: Shortcut) {
        if hotKey.register(candidate) {
            shortcut = candidate
            isRegistered = true
            issue = nil
            defaults.set(try? JSONEncoder().encode(candidate), forKey: Self.key)
        } else {
            isRegistered = hotKey.register(shortcut)
            issue = String(localized: "That shortcut is unavailable. Try another one.")
        }
    }

    private func stopRecording() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        NotificationCenter.default.removeObserver(self)
        isRecording = false
    }
}
