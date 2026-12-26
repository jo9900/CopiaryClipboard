import Foundation

enum TextTransform: CaseIterable {
    case trimmed, singleLine, uppercase, lowercase

    func apply(to text: String) -> String {
        switch self {
        case .trimmed: return text.trimmingCharacters(in: .whitespacesAndNewlines)
        case .singleLine:
            return text.components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }.joined(separator: " ")
        case .uppercase: return text.localizedUppercase
        case .lowercase: return text.localizedLowercase
        }
    }
}
