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
let caption = listing.captions[index]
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
let title = text(caption.title, size: 100, weight: .bold, color: ink, spacing: 1.05)
let body = text(caption.text, size: 46, weight: .regular, color: ink.withAlphaComponent(0.75), spacing: 1.2)
func height(_ string: NSAttributedString) -> CGFloat {
    ceil(string.boundingRect(with: NSSize(width: width, height: 2000), options: [.usesLineFragmentOrigin, .usesFontLeading]).height)
}
let titleHeight = height(title), bodyHeight = height(body), gap: CGFloat = 44
let bottom = (canvas.height - titleHeight - gap - bodyHeight) / 2
title.draw(with: NSRect(x: 150, y: bottom + bodyHeight + gap, width: width, height: titleHeight), options: [.usesLineFragmentOrigin, .usesFontLeading])
body.draw(with: NSRect(x: 150, y: bottom, width: width, height: bodyHeight), options: [.usesLineFragmentOrigin, .usesFontLeading])

let output = NSBitmapImageRep(cgImage: context.makeImage()!)
try output.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: arguments[4]))
