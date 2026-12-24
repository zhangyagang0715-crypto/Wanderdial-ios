import AppKit
import Foundation

// Draws the 1024x1024 app icon (teal dial, orange ring) so the repository
// only needs text files; the CI workflow runs this before building.
let size: CGFloat = 1024
let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()

NSColor(red: 0.04, green: 0.32, blue: 0.34, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: size, height: size).fill()

let center = NSPoint(x: size / 2, y: size / 2)
let orange = NSColor(red: 0.96, green: 0.45, blue: 0.12, alpha: 1)

orange.setStroke()
let ring = NSBezierPath(ovalIn: NSRect(x: center.x - 300, y: center.y - 300, width: 600, height: 600))
ring.lineWidth = 36
ring.stroke()

orange.setFill()
NSBezierPath(ovalIn: NSRect(x: center.x - 60, y: center.y - 60, width: 120, height: 120)).fill()

NSColor.white.setStroke()
let needle = NSBezierPath()
needle.move(to: center)
needle.line(to: NSPoint(x: center.x, y: center.y + 212))
needle.lineWidth = 28
needle.lineCapStyle = .round
needle.stroke()

for i in 0..<12 {
    let angle = CGFloat(i) * .pi / 6
    let tick = NSBezierPath()
    tick.move(to: NSPoint(x: center.x + cos(angle) * 255, y: center.y + sin(angle) * 255))
    tick.line(to: NSPoint(x: center.x + cos(angle) * 285, y: center.y + sin(angle) * 285))
    tick.lineWidth = 14
    tick.lineCapStyle = .round
    tick.stroke()
}

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiff),
      let png = bitmap.representation(using: .png, properties: [:])
else {
    fatalError("Could not render icon")
}

let output = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "WanderDial/Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png"
try png.write(to: URL(fileURLWithPath: output))
print("Wrote \(output)")
