import AppKit

// Places a panel image rendered by the app beside a localized caption, on a 2880 x 1800 App Store canvas.
// Usage: store-screenshot listing.json <caption index> panel.png output.png light|dark
struct Listing: Decodable {
    struct Caption: Decodable { let title: String; let text: String }
    let ui: String
    let captions: [Caption]
}

let arguments = CommandLine.arguments
guard arguments.count == 6, let index = Int(arguments[2]),
      let listing = try? JSONDecoder().decode(Listing.self, from: Data(contentsOf: URL(fileURLWithPath: arguments[1]))),
      listing.captions.indices.contains(index), let panel = NSImage(contentsOfFile: arguments[3]) else {
    fatalError("Usage: store-screenshot listing.json <caption index> panel.png output.png light|dark")
}
let dark = arguments[5] == "dark"
let content = listing.captions[index]
let canvas = NSSize(width: 2880, height: 1800)
let context = CGContext(data: nil, width: 2880, height: 1800, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)

(dark ? NSColor(srgbRed: 0.05, green: 0.13, blue: 0.12, alpha: 1)
      : NSColor(srgbRed: 0.89, green: 0.94, blue: 0.93, alpha: 1)).setFill()
NSRect(origin: .zero, size: canvas).fill()

let size = NSSize(width: 1624, height: 1624 * panel.size.height / panel.size.width)
let frame = NSRect(x: canvas.width - size.width - 130, y: (canvas.height - size.height) / 2, width: size.width, height: size.height)
let outline = NSBezierPath(roundedRect: frame, xRadius: 34, yRadius: 34)
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(dark ? 0.5 : 0.2)
shadow.shadowBlurRadius = 70
shadow.shadowOffset = NSSize(width: 0, height: -24)
shadow.set()
(dark ? NSColor.black : NSColor.white).setFill()
outline.fill()
NSGraphicsContext.restoreGraphicsState()
NSGraphicsContext.saveGraphicsState()
outline.addClip()
NSGraphicsContext.current?.imageInterpolation = .high
panel.draw(in: frame)
NSGraphicsContext.restoreGraphicsState()

func text(_ string: String, size: CGFloat, weight: NSFont.Weight, color: NSColor, spacing: CGFloat) -> NSAttributedString {
    let paragraph = NSMutableParagraphStyle()
    paragraph.lineHeightMultiple = spacing
    // The language picks the right Han glyph variants for Chinese and Japanese.
    return NSAttributedString(string: string, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color, .paragraphStyle: paragraph,
        NSAttributedString.Key(kCTLanguageAttributeName as String): listing.ui
    ])
}
let width: CGFloat = 860
let ink = dark ? NSColor(srgbRed: 0.93, green: 0.97, blue: 0.96, alpha: 1) : NSColor(srgbRed: 0.06, green: 0.16, blue: 0.15, alpha: 1)

/// Places where a line may end. Japanese only breaks before a new phrase, Chinese only between words.
func breakPoints(_ string: String) -> [String.Index] {
    let closing = CharacterSet(charactersIn: "，。、！？；：,.!?;:）)」")
    func isClosing(_ character: Character) -> Bool { character.unicodeScalars.allSatisfy(closing.contains) }
    guard ["zh-Hans", "zh-Hant", "ja"].contains(listing.ui) else {
        return string.indices.filter { string[$0] == " " }.map { string.index(after: $0) }
    }
    let tokens = CFStringTokenizerCreate(nil, string as CFString, CFRange(location: 0, length: string.utf16.count),
                                         kCFStringTokenizerUnitWordBoundary, Locale(identifier: listing.ui) as CFLocale)
    var points: [String.Index] = []
    while !CFStringTokenizerAdvanceToNextToken(tokens).isEmpty {
        let start = String.Index(utf16Offset: CFStringTokenizerGetCurrentTokenRange(tokens).location, in: string)
        guard start > string.startIndex, !isClosing(string[start]), string[start] != " " else { continue }
        let previous = string[string.index(before: start)]
        let startsPhrase = ("\u{3041}"..."\u{309F}").contains(previous) && !("\u{3041}"..."\u{309F}").contains(string[start])
        if listing.ui != "ja" || isClosing(previous) || startsPhrase { points.append(start) }
    }
    return points
}

/// Uses as few lines as fit, and among those prefers breaks after punctuation and lines of similar length.
func balanced(_ string: String, measure: (String) -> CGFloat) -> String {
    let points = breakPoints(string) + [string.endIndex]
    var best: (lines: Int, cost: CGFloat, text: String)?
    func search(from start: String.Index, lines: [String], cost: CGFloat) {
        for end in points where end > start {
            let line = string[start..<end].trimmingCharacters(in: .whitespaces)
            let lineWidth = measure(line)
            guard lineWidth <= width else { break }
            var total = cost + pow(1 - lineWidth / width, 2)
            if end < string.endIndex {
                if let last = line.last, "，。、！？；：,.!?;:".contains(last) { total -= 0.3 }
                if let word = line.split(separator: " ").last, listing.ui.hasPrefix("zh") == false, word.count <= 2 { total += 0.1 }
                search(from: end, lines: lines + [line], cost: total)
                continue
            }
            // Avoids a short word alone on the last line.
            if !lines.isEmpty, !line.contains(" "), lineWidth < width * 0.4 { total += 0.2 }
            if best.map({ (lines.count + 1, total) < ($0.lines, $0.cost) }) ?? true {
                best = (lines.count + 1, total, (lines + [line]).joined(separator: "\n"))
            }
        }
    }
    search(from: string.startIndex, lines: [], cost: 0)
    guard let best else { fatalError("Caption has a word wider than the text column: \(string)") }
    return best.text
}

func caption(_ string: String, size: CGFloat, weight: NSFont.Weight, color: NSColor, spacing: CGFloat) -> NSAttributedString {
    let lines = balanced(string) { text($0, size: size, weight: weight, color: color, spacing: spacing).size().width }
    return text(lines, size: size, weight: weight, color: color, spacing: spacing)
}
let title = caption(content.title, size: 100, weight: .bold, color: ink, spacing: 1.05)
let body = caption(content.text, size: 46, weight: .regular, color: ink.withAlphaComponent(0.75), spacing: 1.2)
func height(_ string: NSAttributedString) -> CGFloat {
    ceil(string.boundingRect(with: NSSize(width: width, height: 2000), options: [.usesLineFragmentOrigin, .usesFontLeading]).height)
}
let titleHeight = height(title), bodyHeight = height(body), gap: CGFloat = 44
let bottom = (canvas.height - titleHeight - gap - bodyHeight) / 2
title.draw(with: NSRect(x: 150, y: bottom + bodyHeight + gap, width: width, height: titleHeight), options: [.usesLineFragmentOrigin, .usesFontLeading])
body.draw(with: NSRect(x: 150, y: bottom, width: width, height: bodyHeight), options: [.usesLineFragmentOrigin, .usesFontLeading])

let output = NSBitmapImageRep(cgImage: context.makeImage()!)
try output.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: arguments[4]))
