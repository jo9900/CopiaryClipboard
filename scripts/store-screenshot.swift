import AppKit

// Places a panel image rendered by the app beside its shortcut and a localized headline,
// on a 2880 x 1800 App Store canvas.
// Usage: store-screenshot listing.json <scene index> panel.png output.png
struct Listing: Decodable {
    let ui: String
    let headlines: [String]
}

struct Scene {
    let keys: [String]
    let background, ink, key, keyInk, keyEdge: Int
}

let scenes = [
    Scene(keys: ["⌥", "⌘", "V"], background: 0x04695F, ink: 0xFFFFFF, key: 0xFBF7EC, keyInk: 0x10302C, keyEdge: 0xCFC6AE),
    Scene(keys: ["⌘", "1"], background: 0xFFC42E, ink: 0x1A1503, key: 0x1A1503, keyInk: 0xFFFFFF, keyEdge: 0x000000),
    Scene(keys: ["⌘", "Y"], background: 0x0C0D0D, ink: 0xF5F5F2, key: 0x2ED3BD, keyInk: 0x04201C, keyEdge: 0x158474)
]

func color(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

let arguments = CommandLine.arguments
guard arguments.count == 5, let index = Int(arguments[2]), scenes.indices.contains(index),
      let listing = try? JSONDecoder().decode(Listing.self, from: Data(contentsOf: URL(fileURLWithPath: arguments[1]))),
      listing.headlines.indices.contains(index), let panel = NSImage(contentsOfFile: arguments[3]) else {
    fatalError("Usage: store-screenshot listing.json <scene index> panel.png output.png")
}
let scene = scenes[index]
let canvas = NSSize(width: 2880, height: 1800)
let margin: CGFloat = 130
let context = CGContext(data: nil, width: 2880, height: 1800, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
NSGraphicsContext.current?.imageInterpolation = .high
color(scene.background).setFill()
NSRect(origin: .zero, size: canvas).fill()

// Panel, with the same margin on three sides.
let height = canvas.height - margin * 2
let width = height * panel.size.width / panel.size.height
let frame = NSRect(x: canvas.width - margin - width, y: margin, width: width, height: height)
let outline = NSBezierPath(roundedRect: frame, xRadius: 38, yRadius: 38)
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
shadow.shadowBlurRadius = 90
shadow.shadowOffset = NSSize(width: 0, height: -30)
shadow.set()
NSColor.black.setFill()
outline.fill()
NSGraphicsContext.restoreGraphicsState()
NSGraphicsContext.saveGraphicsState()
outline.addClip()
panel.draw(in: frame)
NSGraphicsContext.restoreGraphicsState()

// Keycaps, level with the top of the panel. Glyphs are centered by their drawn shape.
let side: CGFloat = 236, depth: CGFloat = 18
for (position, key) in scene.keys.enumerated() {
    let cap = NSRect(x: margin + CGFloat(position) * (side + 26), y: canvas.height - margin - side, width: side, height: side)
    color(scene.keyEdge).setFill()
    NSBezierPath(roundedRect: cap.offsetBy(dx: 0, dy: -depth), xRadius: 46, yRadius: 46).fill()
    color(scene.key).setFill()
    NSBezierPath(roundedRect: cap, xRadius: 46, yRadius: 46).fill()
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: key, attributes: [
        .font: NSFont.systemFont(ofSize: 124, weight: .medium), .foregroundColor: color(scene.keyInk)
    ]))
    let glyph = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    context.textPosition = CGPoint(x: cap.midX - glyph.midX, y: cap.midY - glyph.midY)
    CTLineDraw(line, context)
}

// Headline, its last baseline level with the bottom of the panel. One size for all scenes of a language,
// smaller only if one of its lines is too wide.
let available = frame.minX - margin - 70
func layout(_ headline: String, _ size: CGFloat) -> [CTLine] {
    headline.components(separatedBy: "\n").map {
        CTLineCreateWithAttributedString(NSAttributedString(string: $0, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: .bold), .foregroundColor: color(scene.ink), .kern: -size * 0.015,
            // The language picks the right Han glyph variants for Chinese and Japanese.
            NSAttributedString.Key(kCTLanguageAttributeName as String): listing.ui
        ]))
    }
}
var size: CGFloat = 122
while size > 80, listing.headlines.flatMap({ layout($0, size) })
    .contains(where: { CTLineGetTypographicBounds($0, nil, nil, nil) > available }) { size -= 2 }
let lines = layout(listing.headlines[index], size)
for (position, line) in lines.enumerated() {
    context.textPosition = CGPoint(x: margin - 4, y: margin + 6 + CGFloat(lines.count - 1 - position) * size * 1.2)
    CTLineDraw(line, context)
}

let output = NSBitmapImageRep(cgImage: context.makeImage()!)
try output.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: arguments[4]))
