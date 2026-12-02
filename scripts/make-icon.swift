// Draws the app icon: a menu bar whose left icons fade away next to the toggle circle.
// Run: swiftc scripts/make-icon.swift -o /tmp/make-icon && /tmp/make-icon /tmp/AppIcon.png
//   mkdir /tmp/AppIcon.iconset && for s in 16 32 128 256 512; do
//     sips -z $s $s /tmp/AppIcon.png --out /tmp/AppIcon.iconset/icon_${s}x${s}.png
//     sips -z $((s*2)) $((s*2)) /tmp/AppIcon.png --out /tmp/AppIcon.iconset/icon_${s}x${s}@2x.png; done
//   iconutil -c icns /tmp/AppIcon.iconset -o AppIcon.icns
import AppKit

let size: CGFloat = 1024
let image = NSImage(size: NSSize(width: size, height: size), flipped: true) { _ in
    // macOS icon grid: 824pt body centered, ~185pt corner radius.
    let body = NSRect(x: 100, y: 100, width: 824, height: 824)
    let shape = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)
    NSGraphicsContext.current?.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
    shadow.shadowBlurRadius = 24
    shadow.shadowOffset = NSSize(width: 0, height: -10)
    shadow.set()
    NSColor.black.setFill()
    shape.fill()
    NSGraphicsContext.current?.restoreGraphicsState()
    NSGradient(colors: [NSColor(red: 0.36, green: 0.55, blue: 1, alpha: 1),
                        NSColor(red: 0.24, green: 0.22, blue: 0.82, alpha: 1)])!.draw(in: shape, angle: 90)

    // Menu bar strip, centered.
    let bar = NSRect(x: 160, y: 412, width: 704, height: 200)
    NSColor.white.withAlphaComponent(0.2).setFill()
    NSBezierPath(roundedRect: bar, xRadius: 100, yRadius: 100).fill()

    // Other apps' icons, fading out toward the left (= being hidden).
    for (i, alpha) in [0.1, 0.28, 0.55].enumerated() {
        NSColor.white.withAlphaComponent(alpha).setFill()
        let x = bar.minX + 70 + CGFloat(i) * 135
        NSBezierPath(roundedRect: NSRect(x: x, y: bar.midY - 40, width: 95, height: 80), xRadius: 22, yRadius: 22).fill()
    }

    // The toggle circle, the app's default menu bar icon.
    let ring = NSBezierPath(ovalIn: NSRect(x: bar.maxX - 190, y: bar.midY - 60, width: 120, height: 120))
    ring.lineWidth = 30
    NSColor.white.setStroke()
    ring.stroke()
    return true
}
let rep = NSBitmapImageRep(data: image.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
