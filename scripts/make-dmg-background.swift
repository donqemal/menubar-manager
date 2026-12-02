// Draws the DMG window background: an arrow from the app (left) to Applications (right).
// Run: swift scripts/make-dmg-background.swift <out.png> <scale>   (scale 1 or 2, window is 640x400pt)
// Icon centers (160,190) and (480,190) must match the Finder layout in scripts/release.sh.
import AppKit

let out = CommandLine.arguments[1], scale = CGFloat(Double(CommandLine.arguments[2])!)
let w: CGFloat = 640, h: CGFloat = 400
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(w * scale), pixelsHigh: Int(h * scale),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = NSSize(width: w, height: h) // points, so Finder shows the 2x image at 640x400
NSGraphicsContext.current = NSGraphicsContext(cgContext: NSGraphicsContext(bitmapImageRep: rep)!.cgContext, flipped: true)
let flip = NSAffineTransform(); flip.translateX(by: 0, yBy: h); flip.scaleX(by: 1, yBy: -1); flip.concat()

NSGradient(colors: [NSColor(white: 0.99, alpha: 1), NSColor(red: 0.92, green: 0.93, blue: 0.98, alpha: 1)])!
    .draw(in: NSRect(x: 0, y: 0, width: w, height: h), angle: -90)

// Arrow between the two icons, in the app icon's indigo.
let indigo = NSColor(red: 0.30, green: 0.38, blue: 0.92, alpha: 1)
let shaft = NSBezierPath()
shaft.move(to: NSPoint(x: 262, y: 190)); shaft.line(to: NSPoint(x: 368, y: 190))
shaft.lineWidth = 6; shaft.lineCapStyle = .round
indigo.setStroke(); shaft.stroke()
let head = NSBezierPath()
head.move(to: NSPoint(x: 382, y: 190)); head.line(to: NSPoint(x: 360, y: 174)); head.line(to: NSPoint(x: 360, y: 206)); head.close()
indigo.setFill(); head.fill()

let style = NSMutableParagraphStyle(); style.alignment = .center
func text(_ s: String, y: CGFloat, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
    (s as NSString).draw(in: NSRect(x: 0, y: y, width: w, height: size * 1.5), withAttributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color, .paragraphStyle: style])
}
text("Menubar Manager", y: 44, size: 22, weight: .semibold, color: NSColor(white: 0.15, alpha: 1))
text("Drag the app into Applications to install", y: 318, size: 13, weight: .regular, color: NSColor(white: 0.45, alpha: 1))

NSGraphicsContext.current?.flushGraphics()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
