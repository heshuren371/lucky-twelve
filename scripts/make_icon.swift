import AppKit
import CoreGraphics

let W = 1024
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: W,
    pixelsHigh: W,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!
let context = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = context
context.imageInterpolation = .high

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        calibratedRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

let bounds = NSRect(x: 48, y: 48, width: 928, height: 928)
let tile = NSBezierPath(roundedRect: bounds, xRadius: 204, yRadius: 204)
let gradient = NSGradient(colors: [color(0x1B4B3F), color(0x0B2822), color(0x04120F)])!
gradient.draw(in: tile, angle: -90)

// Top bevel
let bevel = NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 5), xRadius: 198, yRadius: 198)
color(0xFFF1D0, 0.22).setStroke()
bevel.lineWidth = 4
bevel.stroke()

// Inner dark field
let fieldRect = NSRect(x: 149, y: 149, width: 726, height: 726)
let field = NSBezierPath(ovalIn: fieldRect)
color(0x061A16, 0.92).setFill()
field.fill()
color(0xFFC659, 0.38).setStroke()
field.lineWidth = 4
field.stroke()

// Darker inner ring
let innerRing = NSBezierPath(ovalIn: NSRect(x: 197, y: 197, width: 630, height: 630))
color(0xFFF1D0, 0.09).setStroke()
innerRing.lineWidth = 2
innerRing.stroke()

// Twelve lamps ring
let center = NSPoint(x: 512, y: 512)
let lampRadius: CGFloat = 322
for index in 0..<12 {
    let angle = CGFloat(index) / 12 * .pi * 2 - .pi / 2
    let p = NSPoint(x: center.x + cos(angle) * lampRadius, y: center.y + sin(angle) * lampRadius)
    let isCoral = index % 3 == 0
    let c = isCoral ? color(0xFF6748) : color(0xFFC659)

    c.withAlphaComponent(0.10).setFill()
    NSBezierPath(ovalIn: NSRect(x: p.x - 42, y: p.y - 42, width: 84, height: 84)).fill()
    c.withAlphaComponent(0.18).setFill()
    NSBezierPath(ovalIn: NSRect(x: p.x - 31, y: p.y - 31, width: 62, height: 62)).fill()

    c.setFill()
    NSBezierPath(ovalIn: NSRect(x: p.x - 21, y: p.y - 21, width: 42, height: 42)).fill()
    color(0xFFF8DF, 0.72).setFill()
    NSBezierPath(ovalIn: NSRect(x: p.x - 11, y: p.y - 13, width: 12, height: 9)).fill()
}

// Large central numerals.
let font = NSFont(name: "AvenirNextCondensed-Heavy", size: 430)
    ?? NSFont.systemFont(ofSize: 430, weight: .black)
let text = NSAttributedString(
    string: "12",
    attributes: [
        .font: font,
        .foregroundColor: color(0xF7E9C9),
        .kern: -18
    ]
)
let ts = text.size()
text.draw(at: NSPoint(x: center.x - ts.width / 2, y: center.y - ts.height / 2 - 20))

// A tiny orbit line and steel ball.
let ballCenter = NSPoint(x: 734, y: 282)
for i in 0..<7 {
    let t = CGFloat(i) / 7
    let p = NSPoint(x: ballCenter.x - 30 - 92 * t, y: ballCenter.y + 28 + 90 * t)
    let r = 15 * (1 - t) + 3
    color(0xFFC659, 0.28 * (1 - t)).setFill()
    NSBezierPath(ovalIn: NSRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)).fill()
}
let ballRect = NSRect(x: ballCenter.x - 31, y: ballCenter.y - 31, width: 62, height: 62)
let steel = NSGradient(colors: [color(0xFFFFFF), color(0xD6E0DC), color(0x7C8B85), color(0x34433E)])!
let ball = NSBezierPath(ovalIn: ballRect)
steel.draw(in: ball, relativeCenterPosition: NSPoint(x: -0.25, y: 0.25))
color(0x020704, 0.75).setStroke()
ball.lineWidth = 4
ball.stroke()
color(0xFFFFFF, 0.8).setFill()
NSBezierPath(ovalIn: NSRect(x: ballCenter.x - 17, y: ballCenter.y + 8, width: 13, height: 9)).fill()

NSGraphicsContext.restoreGraphicsState()

let png = rep.representation(using: .png, properties: [:])!
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let output = root.appendingPathComponent("build/icon-1024.png")
try png.write(to: output)
print("wrote", output.path)
