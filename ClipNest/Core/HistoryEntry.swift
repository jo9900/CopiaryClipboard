import Foundation

struct HistoryEntry: Codable, Identifiable, Equatable {
    enum Kind { case text, link, color }

    let id: UUID
    let text: String
    let copiedAt: Date
    var isPinned: Bool

    init(text: String, copiedAt: Date = Date(), id: UUID = UUID(), isPinned: Bool = false) {
        self.id = id
        self.text = text
        self.copiedAt = copiedAt
        self.isPinned = isPinned
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        text = try values.decode(String.self, forKey: .text)
        copiedAt = try values.decode(Date.self, forKey: .copiedAt)
        // History written before version 1.1 has no pin flag.
        isPinned = try values.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
    }

    var preview: String { Self.singleLine(text.drop(while: \.isWhitespace).prefix(240)) }

    /// The part of the text around a search match, so a match deep inside a long clip is visible.
    func snippet(matching query: String) -> String {
        guard !query.isEmpty, let match = text.localizedStandardRange(of: query),
              text.index(text.startIndex, offsetBy: 60, limitedBy: match.lowerBound) != nil else { return preview }
        let start = text.index(match.lowerBound, offsetBy: -30, limitedBy: text.startIndex) ?? text.startIndex
        return "…" + Self.singleLine(text[start...].prefix(240))
    }

    var kind: Kind {
        if link != nil { return .link }
        return color == nil ? .text : .color
    }

    /// A web address, only when it is the whole clip. URL parsing alone also accepts text after an address.
    var link: URL? {
        guard text.utf8.count < 8_192 else { return nil }
        let candidate = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !candidate.contains(where: \.isWhitespace),
              let url = URL(string: candidate), let scheme = url.scheme?.lowercased(),
              ["https", "http"].contains(scheme), url.host?.isEmpty == false else { return nil }
        return url
    }

    /// Red, green, blue, and opacity from 0 to 1 for a hex color such as #0F9D8A.
    var color: [Double]? {
        guard text.utf8.count < 32 else { return nil }
        let candidate = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard candidate.hasPrefix("#") else { return nil }
        var digits = String(candidate.dropFirst())
        guard digits.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { return nil }
        if digits.count == 3 {
            // A three-digit number is more likely an issue reference than a color.
            guard digits.contains(where: \.isLetter) else { return nil }
            digits = digits.map { "\($0)\($0)" }.joined()
        }
        if digits.count == 6 { digits += "FF" }
        guard digits.count == 8, let value = UInt32(digits, radix: 16) else { return nil }
        return [24, 16, 8, 0].map { Double((value >> $0) & 0xFF) / 255 }
    }

    private static func singleLine(_ text: Substring) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
