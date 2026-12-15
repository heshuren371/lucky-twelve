import AppKit
import LuckyTwelveCore

enum BoardArtwork3D {
    // Painted at 100 px per world unit, with the same bounds as PinballTable3D.
    static let pixelWidth = 1160
    static let pixelHeight = 1035
    static let scale: CGFloat = 100
    static let left: Double = Double(PinballTable3D.left)

    static let image: NSImage = makeImage()

    private static func px(_ x: Double) -> CGFloat {
        CGFloat(x - left) * scale
    }

    private static func py(_ y: Double) -> CGFloat {
        CGFloat(y) * scale
    }

    private static func point(_ x: Double, _ y: Double) -> CGPoint {
        CGPoint(x: px(x), y: py(y))
    }

    private static func color(_ hex: UInt32) -> NSColor {
        NSColor(
            calibratedRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }

    private static func disc(centerX: Double, centerY: Double, radiusX: Double, radiusY: Double, fill: NSColor, outline: NSColor, lineWidth: CGFloat) {
        let rect = CGRect(
            x: px(centerX) - CGFloat(radiusX) * scale,
            y: py(centerY) - CGFloat(radiusY) * scale,
            width: CGFloat(radiusX) * scale * 2,
            height: CGFloat(radiusY) * scale * 2
        )
        let path = NSBezierPath(ovalIn: rect)
        fill.setFill()
        path.fill()
        outline.setStroke()
        path.lineWidth = lineWidth
        path.stroke()
    }

    private static func star(centerX: Double, centerY: Double, radius: Double) -> NSBezierPath {
        let path = NSBezierPath()
        let center = point(centerX, centerY)
        let rOuter = CGFloat(radius) * scale
        let rInner = rOuter * 0.42
        for i in 0..<10 {
            let angle = -CGFloat.pi / 2 + CGFloat(i) * CGFloat.pi / 5
            let r = i % 2 == 0 ? rOuter : rInner
            let p = CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
            if i == 0 { path.move(to: p) } else { path.line(to: p) }
        }
        path.close()
        return path
    }

    private static func drawStar(_ x: Double, _ y: Double, _ r: Double, rotation: Double = 0) {
        let path = star(centerX: x, centerY: y, radius: r)
        if abs(rotation) > 0.001 { path.transform(using: AffineTransform(rotationByRadians: CGFloat(rotation))) }
        color(0xF6E9C8).setFill()
        path.fill()
        color(0x26323A).setStroke()
        path.lineWidth = 4
        path.stroke()
    }

    private static func drawText(_ string: String, centerX: Double, centerY: Double, font: NSFont, fill: NSColor, stroke: NSColor? = nil, strokeWidth: CGFloat = 0) {
        var attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: fill]
        if let stroke, strokeWidth != 0 {
            attrs[.strokeColor] = stroke
            attrs[.strokeWidth] = NSNumber(value: Double(strokeWidth))
        }
        let text = NSAttributedString(string: string, attributes: attrs)
        let size = text.size()
        text.draw(at: NSPoint(x: px(centerX) - size.width / 2, y: py(centerY) - size.height / 2))
    }

    private static func makeImage() -> NSImage {
        let w = pixelWidth, h = pixelHeight
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: w,
            pixelsHigh: h,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.imageInterpolation = .high

        // Same rounded-square field outline as the physics boundary.
        let clip = NSBezierPath(
            roundedRect: NSRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h)),
            xRadius: 100,
            yRadius: 100
        )
        clip.addClip()

        // Warm yellow pin-board face.
        let bg = NSGradient(
            starting: color(0xF1C837),
            ending: color(0xEDBC1F)
        )!
        bg.draw(in: NSRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h)), angle: -90)

        // Pink lower apron with tiny printed stars.
        color(0xE9A7C1).setFill()
        NSRect(x: 0, y: 0, width: CGFloat(w), height: 176).fill()

        // Faint star and dot confetti on yellow field.
        drawStar(3.60, 7.70, 0.46)
        drawStar(-4.18, 7.55, 0.30)
        drawStar(-3.20, 6.85, 0.23)
        drawStar(2.75, 6.58, 0.26)
        drawStar(4.42, 6.10, 0.24)
        drawStar(-4.12, 4.80, 0.32)
        drawStar(3.62, 3.36, 0.35)
        drawStar(2.98, 2.70, 0.22)
        drawStar(-3.07, 2.95, 0.22)
        drawStar(-1.78, 7.28, 0.22)
        drawStar(0.43, 7.25, 0.20)

        // The two big printed side discs (pink left, cyan right).
        disc(centerX: -3.50, centerY: 4.30, radiusX: 1.11, radiusY: 0.95, fill: color(0xE5A3B8), outline: color(0x242E35), lineWidth: 7)
        disc(centerX: 4.37, centerY: 4.27, radiusX: 0.93, radiusY: 0.91, fill: color(0x58B6B6), outline: color(0x242E35), lineWidth: 7)
        // Little highlights on the discs.
        color(0xFFF3E4).setFill()
        NSBezierPath(ovalIn: CGRect(x: px(-4.20), y: py(4.85), width: 26, height: 21)).fill()
        NSBezierPath(ovalIn: CGRect(x: px(3.98), y: py(4.72), width: 22, height: 18)).fill()

        // The big cloud mascot in the centre.
        let cloudParts: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (px(-2.15), py(4.36), 1.05, 1.05),
            (px(2.62), py(4.27), 1.05, 1.06),
            (px(-1.43), py(5.32), 1.12, 0.98),
            (px(1.56), py(5.36), 1.25, 1.02),
            (px(0.10), py(4.41), 2.49, 1.70),
            (px(-1.05), py(3.60), 1.20, 0.92),
            (px(1.28), py(3.55), 1.25, 0.88)
        ]
        let cloud = NSBezierPath()
        for part in cloudParts {
            cloud.appendOval(in: NSRect(x: part.0 - part.2 * scale, y: part.1 - part.3 * scale, width: part.2 * scale * 2, height: part.3 * scale * 2))
        }
        color(0x222E36).setStroke()
        cloud.lineWidth = 18
        cloud.stroke()
        color(0xF7E7DC).setFill()
        cloud.fill()

        // Cyan hat.
        let hat = NSBezierPath(roundedRect: CGRect(x: px(-1.35), y: py(5.63), width: 2.93 * scale, height: 0.53 * scale), xRadius: 28, yRadius: 28)
        color(0x232F39).setStroke(); hat.lineWidth = 13; hat.stroke()
        color(0x55B7BC).setFill(); hat.fill()
        let brim = NSBezierPath(roundedRect: CGRect(x: px(-1.50), y: py(5.50), width: 3.23 * scale, height: 0.29 * scale), xRadius: 14, yRadius: 14)
        color(0x232F39).setStroke(); brim.lineWidth = 12; brim.stroke()
        color(0x55B7BC).setFill(); brim.fill()
        drawStar(0.25, 6.25, 0.20)

        // Little antennae.
        color(0x28333A).setStroke()
        for (x1, x2) in [(-0.66, -1.10), (1.57, 1.95)] {
            let p = NSBezierPath()
            p.move(to: point(x1, 6.00))
            p.line(to: point(x2, 6.46))
            p.lineWidth = 8
            p.stroke()
            color(0xF0A6BF).setFill()
            NSBezierPath(ovalIn: CGRect(x: px(x2) - 16, y: py(6.46) - 16, width: 32, height: 32)).fill()
        }

        // Cloud face.
        for eyeX in [-0.70, 1.22] {
            let eye = NSBezierPath(ovalIn: CGRect(x: px(eyeX) - 19, y: py(4.90) - 24, width: 38, height: 48))
            color(0x263039).setFill(); eye.fill()
            let glint = NSBezierPath(ovalIn: CGRect(x: px(eyeX) - 6, y: py(4.90) + 4, width: 9, height: 12))
            color(0xFFF7EA).setFill(); glint.fill()
        }
        for cheekX in [-1.45, 2.00] {
            let cheek = NSBezierPath(ovalIn: CGRect(x: px(cheekX) - 35, y: py(4.50) - 13, width: 70, height: 26))
            color(0xE88CA8).setFill(); cheek.fill()
        }
        let smile = NSBezierPath()
        smile.move(to: point(-0.24, 4.58))
        smile.curve(to: point(0.36, 4.56), controlPoint1: point(-0.04, 4.34), controlPoint2: point(0.20, 4.34))
        color(0x263039).setStroke(); smile.lineWidth = 8; smile.stroke()
        color(0x263039).setFill()
        NSBezierPath(ovalIn: CGRect(x: px(0.10) - 10, y: py(4.68) - 10, width: 20, height: 20)).fill()

        // Two small cloud characters in the pink apron.
        let smallClouds: [(Double, Double, UInt32)] = [(-3.34, 1.55, 0x55B7BC), (1.65, 1.40, 0x55B7BB)]
        for (cx, size, hatColor) in smallClouds {
            let puff = NSBezierPath(ovalIn: CGRect(x: px(cx) - CGFloat(size) * scale / 2, y: py(0.62) - CGFloat(size) * scale * 0.35, width: CGFloat(size) * scale, height: CGFloat(size) * scale * 0.7))
            color(0xF7E7DC).setFill(); puff.fill()
            let hat2 = NSBezierPath(roundedRect: CGRect(x: px(cx) - CGFloat(size) * scale * 0.30, y: py(0.92) - 17, width: CGFloat(size) * scale * 0.60, height: 36), xRadius: 16, yRadius: 16)
            color(hatColor).setFill(); hat2.fill()
            for ex in [-0.22, 0.22] {
                color(0x263039).setFill()
                NSBezierPath(ovalIn: CGRect(x: px(cx + Double(ex)) - 7, y: py(0.68) - 8, width: 14, height: 16)).fill()
            }
        }

        // Main title, close to the photo's sticker lettering.
        let titleFont = NSFont(name: "PingFangSC-Heavy", size: 104) ?? NSFont.boldSystemFont(ofSize: 104)
        drawText("弹珠机大师", centerX: 0.12, centerY: 8.40, font: titleFont, fill: color(0xF8EFE0), stroke: color(0x23313A), strokeWidth: -6)
        let subFont = NSFont(name: "AvenirNextCondensed-Heavy", size: 41) ?? NSFont.boldSystemFont(ofSize: 41)
        drawText("MARBLE MASTER", centerX: 0.12, centerY: 7.87, font: subFont, fill: color(0x263039))
        color(0xF5E7C4).setStroke()
        let underline = NSBezierPath()
        underline.move(to: point(-3.15, 7.66)); underline.line(to: point(3.35, 7.66)); underline.lineWidth = 4; underline.stroke()

        NSGraphicsContext.restoreGraphicsState()

        let result = NSImage(size: NSSize(width: w, height: h))
        result.addRepresentation(rep)
        return result
    }
}
