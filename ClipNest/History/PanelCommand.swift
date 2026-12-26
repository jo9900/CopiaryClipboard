import AppKit

/// Keyboard commands of the history panel, separate from event handling so they can be tested.
enum PanelCommand: Equatable {
    case escape, move(Int), copySelected, copyNumber(Int)
    case togglePin, togglePreview, openLink, delete, settings, close

    // Physical number keys, so quick copy also works on layouts where digits need Shift.
    private static let numberKeys: [UInt16: Int] = [
        18: 1, 19: 2, 20: 3, 21: 4, 23: 5, 22: 6, 26: 7, 28: 8, 25: 9,
        83: 1, 84: 2, 85: 3, 86: 4, 87: 5, 88: 6, 89: 7, 91: 8, 92: 9
    ]

    init?(keyCode: UInt16, characters: String?, flags: NSEvent.ModifierFlags) {
        switch flags.intersection([.command, .option, .control, .shift]) {
        case []:
            switch keyCode {
            case 53: self = .escape
            case 125: self = .move(1)
            case 126: self = .move(-1)
            case 36, 76: self = .copySelected
            default: return nil
            }
        case .command:
            if let number = Self.numberKeys[keyCode] {
                self = .copyNumber(number)
                return
            }
            if keyCode == 51 {
                self = .delete
                return
            }
            switch characters?.lowercased() {
            case "p": self = .togglePin
            case "y": self = .togglePreview
            case "o": self = .openLink
            case ",": self = .settings
            case "w": self = .close
            default: return nil
            }
        default: return nil
        }
    }
}
