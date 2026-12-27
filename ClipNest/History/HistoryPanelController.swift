import AppKit
import SwiftUI

@MainActor
final class HistoryPanelController: NSObject, NSWindowDelegate {
    private let store: HistoryStore
    private let monitor: ClipboardMonitor
    let selection = HistorySelection()
    private let panel: NSPanel
    private var keyboardMonitor: Any?
    private var previousApp: NSRunningApplication?
    var showSettings: (() -> Void)?
    var shortcutAvailable: () -> Bool = { true }

    init(store: HistoryStore, monitor: ClipboardMonitor) {
        self.store = store
        self.monitor = monitor
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 560, height: 520),
                        styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        super.init()
        panel.title = "Copiary Clipboard"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovable = false
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        keyboardMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.panel else { return event }
            if let editor = self.panel.firstResponder as? NSTextView, editor.hasMarkedText() { return event }
            guard let command = PanelCommand(keyCode: event.keyCode,
                                             characters: event.characters(byApplyingModifiers: .command),
                                             flags: event.modifierFlags) else { return event }
            return self.perform(command) ? nil : event
        }
    }

    /// Returns false when the key should keep its usual behavior.
    @discardableResult
    func perform(_ command: PanelCommand) -> Bool {
        let results = selection.results(in: store.entries)
        let selected = selection.selected(among: results)
        switch command {
        case .escape:
            if selection.isPreviewing { selection.isPreviewing = false } else { dismiss() }
        case .move(let offset): selection.move(offset, in: store.entries)
        case .copySelected:
            guard let selected else { return false }
            copy(selected)
        case .copyNumber(let number):
            guard results.indices.contains(number - 1) else { return true }
            copy(results[number - 1])
        case .togglePin: if let selected { togglePin(selected) }
        case .togglePreview: if selected != nil { selection.isPreviewing.toggle() }
        case .openLink: if let selected { openLink(selected) }
        case .delete:
            // In a search, Command-Delete keeps its text editing meaning.
            guard selection.query.isEmpty else { return false }
            if let selected { remove(selected) }
        case .settings: openSettings()
        case .close: dismiss()
        }
        return true
    }

    func toggle() {
        if panel.isVisible { dismiss() } else { show() }
    }

    func show() {
        let frontmost = NSWorkspace.shared.frontmostApplication
        if frontmost?.processIdentifier != ProcessInfo.processInfo.processIdentifier { previousApp = frontmost }
        // Include a copy made since the last timed check, before this app becomes frontmost.
        monitor.poll()
        selection.reset()
        panel.contentView = NSHostingView(rootView: HistoryPanelView(
            store: store, monitor: monitor, selection: selection, shortcutAvailable: shortcutAvailable(),
            actions: EntryActions(
                copy: { [weak self] in self?.copy($0, as: $1) }, togglePin: { [weak self] in self?.togglePin($0) },
                preview: { [weak self] in self?.preview($0) }, openLink: { [weak self] in self?.openLink($0) },
                remove: { [weak self] in self?.remove($0) }
            ),
            clear: { [weak self] in self?.monitor.clearHistory(keepingPinned: $0) },
            settings: { [weak self] in self?.openSettings() }, dismiss: { [weak self] in self?.dismiss() }
        ))
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        if let frame = screen?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: frame.midX - panel.frame.width / 2,
                                         y: frame.midY - panel.frame.height / 2))
        }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func dismiss(restoreFocus: Bool = true) {
        guard panel.isVisible else { return }
        // orderOut synchronously resigns key status; keep the restoration target outside that callback.
        let application = previousApp
        previousApp = nil
        panel.orderOut(nil)
        if restoreFocus { application?.activate(options: []) }
    }

    func shutdown() {
        if let keyboardMonitor { NSEvent.removeMonitor(keyboardMonitor) }
        keyboardMonitor = nil
    }

    func windowDidResignKey(_ notification: Notification) {
        dismiss(restoreFocus: false)
    }

    func preview(_ entry: HistoryEntry) {
        selection.selectedID = entry.id
        selection.isPreviewing = true
    }

    #if DEBUG
    /// Keeps the pointer and keys typed while the panel takes focus from changing a rendered image.
    func ignoreInput() {
        panel.ignoresMouseEvents = true
        shutdown()
        keyboardMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { _ in nil }
    }

    var isReadyForImage: Bool { panel.isKeyWindow && panel.firstResponder is NSTextView }

    /// Draws the panel's own view into a PNG. Nothing on the screen is captured.
    func writeImage(to file: FileHandle, scale: Int = 3) {
        guard let view = panel.contentView,
              let image = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: Int(view.bounds.width) * scale,
                pixelsHigh: Int(view.bounds.height) * scale, bitsPerSample: 8, samplesPerPixel: 4,
                hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        image.size = view.bounds.size
        // Leaves out the text caret and the selection in the search field.
        if let editor = panel.firstResponder as? NSTextView {
            editor.insertionPointColor = .clear
            editor.setSelectedRange(NSRange(location: (editor.string as NSString).length, length: 0))
        }
        view.layoutSubtreeIfNeeded()
        view.cacheDisplay(in: view.bounds, to: image)
        if let data = image.representation(using: .png, properties: [:]) { file.write(data) }
    }
    #endif

    private func copy(_ entry: HistoryEntry, as transform: TextTransform? = nil) {
        if monitor.copy(entry, as: transform) { dismiss() }
    }

    private func togglePin(_ entry: HistoryEntry) {
        guard store.togglePin(entry.id) else { return NSSound.beep() }
        selection.selectedID = entry.id
    }

    private func openLink(_ entry: HistoryEntry) {
        guard let link = entry.link else { return NSSound.beep() }
        dismiss(restoreFocus: false)
        NSWorkspace.shared.open(link)
    }

    private func remove(_ entry: HistoryEntry) {
        selection.prepareToRemove(entry.id, in: store.entries)
        store.remove(entry.id)
    }

    private func openSettings() {
        dismiss(restoreFocus: false)
        showSettings?()
    }
}
