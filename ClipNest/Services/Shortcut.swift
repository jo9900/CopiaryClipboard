import AppKit
import Carbon

struct Shortcut: Codable, Equatable {
    let keyCode: UInt32
    /// Carbon modifier mask, as used by hotkey registration.
    let modifiers: UInt32
    let key: String

    static let standard = Shortcut(keyCode: UInt32(kVK_ANSI_V), modifiers: UInt32(cmdKey | optionKey), key: "V")

    private static let symbols: [(flag: NSEvent.ModifierFlags, mask: Int, symbol: String)] = [
        (.control, controlKey, "⌃"), (.option, optionKey, "⌥"), (.shift, shiftKey, "⇧"), (.command, cmdKey, "⌘")
    ]

    private static let specialKeys: [Int: String] = [
        kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
        kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12"
    ]

    init(keyCode: UInt32, modifiers: UInt32, key: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.key = key
    }

    /// Requires ⌘ or ⌃ plus another modifier, so a global shortcut cannot take over ⌘C, ⌘V, or typing.
    init?(keyCode: UInt16, flags: NSEvent.ModifierFlags, characters: String?) {
        let pressed = Self.symbols.filter { flags.contains($0.flag) }
        guard pressed.count >= 2, flags.contains(.command) || flags.contains(.control),
              let key = Self.specialKeys[Int(keyCode)] ?? characters?.uppercased(),
              !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        self.init(keyCode: UInt32(keyCode), modifiers: UInt32(pressed.reduce(0) { $0 | $1.mask }), key: key)
    }

    var label: String {
        Self.symbols.filter { Int(modifiers) & $0.mask != 0 }.map(\.symbol).joined() + key
    }
}
