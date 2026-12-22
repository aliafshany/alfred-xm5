// Draws workflow/icon.png (512 x 512): plain headphones on a dark tile.
import AppKit
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 512, pixelsHigh: 512, bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let tile = NSBezierPath(roundedRect: NSRect(x: 24, y: 24, width: 464, height: 464), xRadius: 104, yRadius: 104)
NSGradient(starting: NSColor(white: 0.30, alpha: 1), ending: NSColor(white: 0.12, alpha: 1))!.draw(in: tile, angle: -90)
NSColor(white: 0.96, alpha: 1).set()
let band = NSBezierPath()
band.appendArc(withCenter: NSPoint(x: 256, y: 238), radius: 128, startAngle: 0, endAngle: 180)
band.lineWidth = 26
band.stroke()
for x in [100.0, 344.0] {
    NSBezierPath(roundedRect: NSRect(x: x, y: 122, width: 68, height: 132), xRadius: 32, yRadius: 32).fill()
}
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
