import AppKit

private extension SIMD2 where Scalar == Double {
    var point: CGPoint { CGPoint(x: x, y: y) }
}

final class SpringDrawing {
    let art: CGImage
    let original: CGContext
    let expression: CGContext
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let ink = 0x49352e
    let dark = 0x3b2a25
    var g: CGContext!
    var catArea = CGRect.zero
    init?(url: URL) {
        guard let file = CGImageSourceCreateWithURL(url as CFURL, nil),
            let image = CGImageSourceCreateImageAtIndex(file, 0, nil),
            image.width == 546, image.height == 927
        else { return nil }
        art = image
        func plate() -> CGContext {
            CGContext(
                data: nil, width: 546, height: 927, bitsPerComponent: 8, bytesPerRow: 546 * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
        }
        original = plate()
        expression = plate()
        original.draw(image, in: CGRect(x: 0, y: 0, width: 546, height: 927))
    }
    convenience init?(bundle: Bundle) {
        guard let file = bundle.url(forResource: "spring-4", withExtension: "png", subdirectory: "Looks") else {
            return nil
        }
        self.init(url: file)
    }
    func color(_ hex: Int, _ alpha: Double = 1) -> CGColor {
        CGColor(
            red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255,
            alpha: alpha)
    }
    func place(_ p: InkPoint, _ angle: Double = 0, _ sx: Double = 1, _ sy: Double = 1, _ fn: () -> Void) {
        g.saveGState()
        g.translateBy(x: p.x, y: p.y)
        if angle != 0 { g.rotate(by: angle) }
        if sx != 1 || sy != 1 { g.scaleBy(x: sx, y: sy) }
        fn()
        g.restoreGState()
    }
    func patch(_ rect: [Double], _ image: CGImage? = nil) {
        g.saveGState()
        g.beginPath()
        g.move(to: CGPoint(x: rect[0], y: rect[1]))
        for j in Swift.stride(from: 2, to: rect.count, by: 2) { g.addLine(to: CGPoint(x: rect[j], y: rect[j + 1])) }
        g.closePath(); g.clip()
        g.translateBy(x: 0, y: 927)
        g.scaleBy(x: 1, y: -1)
        g.draw(image ?? art, in: CGRect(x: 0, y: 0, width: 546, height: 927))
        g.restoreGState()
    }
    func oval(
        _ center: InkPoint, _ rx: Double, _ ry: Double, _ fill: Int, _ edge: Int? = nil, _ width: Double = 3,
        _ opacity: Double = 1
    ) {
        let rect = CGRect(x: center.x - rx, y: center.y - ry, width: 2 * rx, height: 2 * ry)
        g.setFillColor(color(fill, opacity)); g.fillEllipse(in: rect)
        if let edge { g.setStrokeColor(color(edge)); g.setLineWidth(width); g.strokeEllipse(in: rect) }
    }
    func line(_ a: InkPoint, _ b: InkPoint, _ stroke: Int, _ width: Double, _ alpha: Double = 1) {
        g.setStrokeColor(color(stroke, alpha)); g.setLineWidth(width); g.beginPath(); g.move(to: a.point);
        g.addLine(to: b.point); g.strokePath()
    }
    func path(
        _ a: InkPoint, _ sections: [[Double]], _ fill: Int? = nil, _ stroke: Int? = nil, _ width: Double = 3,
        _ opacity: Double = 1
    ) {
        g.beginPath(); g.move(to: a.point)
        for s in sections {
            if s.count == 2 {
                g.addLine(to: CGPoint(x: s[0], y: s[1]))
            } else if s.count == 4 {
                g.addQuadCurve(to: CGPoint(x: s[2], y: s[3]), control: CGPoint(x: s[0], y: s[1]))
            } else {
                g.addCurve(
                    to: CGPoint(x: s[4], y: s[5]), control1: CGPoint(x: s[0], y: s[1]),
                    control2: CGPoint(x: s[2], y: s[3]))
            }
        }
        if let fill { g.closePath(); g.setFillColor(color(fill, opacity)) }
        if let stroke { g.setStrokeColor(color(stroke, opacity)); g.setLineWidth(width) }
        g.drawPath(using: fill == nil ? .stroke : (stroke == nil ? .fill : .fillStroke))
    }
    func polygon(_ p: [InkPoint], _ fill: Int, _ alpha: Double = 1) {
        g.setFillColor(color(fill, alpha)); g.beginPath(); g.move(to: p[0].point)
        for pt in p.dropFirst() { g.addLine(to: pt.point) }
        g.closePath(); g.fillPath()
    }
    func shade(_ a: InkPoint, _ b: InkPoint, _ from: Int, _ to: Int) {
        let stops = [color(from), color(to)] as CFArray
        let grad = CGGradient(colorsSpace: space, colors: stops, locations: nil)!
        g.drawLinearGradient(
            grad, start: a.point, end: b.point, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    // A single continuous outline is drawn through shoulder/elbow/cuff or hip/knee/ankle.
    // The two sides compress differently at the bend. Seam and fold shadows follow it.
    func cloth(
        _ a: InkPoint, _ b: InkPoint, _ c: InkPoint, _ widths: InkPoint, _ end: Double, _ light: Int, _ shadow: Int,
        _ crease: Int, arm: Bool = false
    ) {
        let first = b - a, last = c - b
        let u = first / max(0.01, lengthInk(first)), v = last / max(0.01, lengthInk(last))
        let x = xy(-u.y, u.x), z = xy(-v.y, v.x)
        let y = (x + z) / max(0.85, lengthInk(x + z))
        let al = a + x * widths.x, ar = a - x * widths.x
        let bl = b + y * widths.y, br = b - y * widths.y
        let cl = c + z * end, cr = c - z * end
        let path = CGMutablePath()
        func q(_ p: InkPoint, _ control: InkPoint) { path.addQuadCurve(to: p.point, control: control.point) }
        func l(_ p: InkPoint) { path.addLine(to: p.point) }
        path.move(to: al.point)
        q(bl - u * 13, lerpInk(al, bl, 0.48) + x * 4)
        q(bl + v * 9, bl + y * 5)
        l(bl + v * 17 - y * 2)
        q(cl - v * 24, lerpInk(bl, cl, 0.63) + z * 4)
        l(cl - v * 16 + z * 3); q(cl, cl - v * 7 + z * 2)
        q(cr, c + v * 4)
        l(cr - v * 12 - z * 2); l(cr - v * 20 + z * 2)
        q(br + v * 16, lerpInk(cr, br, 0.53) - z * 1.8)
        l(br + v * 6 + y * 3); q(br - u * 12, br - y * 3)
        q(ar, lerpInk(ar, br, 0.41) - x * 4)
        q(al, a - u * widths.x * 1.7)
        path.closeSubpath()
        g.saveGState(); g.addPath(path); g.clip()
        shade(bl + y * 7, br - y * 13, shadow, light)
        polygon([al - u * 36, bl + y * 15, cl + v * 3, cl - z * 11, bl - y * 12, al - x * 20 - u * 30], crease, 0.29)
        polygon([ar + x * 11, br + y * 12, br + y * 18 - u * 19, ar + x * 28], 0xffffff, 0.14)
        polygon([br + v * 7, b - y * 3 + v * 13, b + v * 4, br - u * 9], crease, 0.23)
        polygon([bl - u * 21, b + v * 4, bl + v * 4], crease, 0.27)
        polygon([cl - v * 16, c - v * 13 - z * 7, cl - v * 3], crease, 0.43)
        polygon([cr - v * 36, cr - v * 18, c - v * 12], crease, 0.20)
        line(bl - u * 16, b + v * 4, crease, 1.4, 0.63)
        line(br + v * 9, b + v * 13, crease, 1.5, 0.58)
        line(lerpInk(al, bl, 0.12) - x * 6, bl - y * 5 - u * 25, crease, 1.3, 0.49)
        if arm {
            polygon([cl - v * 31, cr - v * 31, cr + v * 3, cl + v * 3], 0x617d56, 0.13)
            line(cl - v * 28, cr - v * 28, 0x46553b, 2.3)
            for n in -3...3 { let p = c + z * (Double(n) * 7.3); line(p - v * 19, p - v * 5, 0x536048, 1.5, 0.67) }
        }
        g.restoreGState()
        g.addPath(path); g.setStrokeColor(color(ink)); g.setLineWidth(3.6); g.strokePath()
    }
    func face(_ pose: SpringPerformance) -> CGImage {
        if pose.lid <= 0 && pose.glance == 0 { return art }
        let a = original.data!.assumingMemoryBound(to: UInt32.self)
        let b = expression.data!.assumingMemoryBound(to: UInt32.self)
        memcpy(b, a, 546 * 927 * 4)
        let eyes = EyePair.bySprite["spring-4"]!
        for r in [eyes.left, eyes.right] {
            drawPetEye(
                a, b, 546, 927, Float(r.minX), Float(r.minY), Float(r.width), Float(r.height), 0.015,
                Float(pose.lid), Float(pose.glance), 0)
        }
        return expression.makeImage()!
    }
    func head(_ s: SpringPerformance) {
        let image = face(s)
        place(s.shoulder, s.lookDown * 0.072) {
            g.translateBy(x: -207, y: -342)
            // The head contour and original paint remain common to all eight actions.
            patch(
                [13, -2, 410, -2, 410, 287, 284, 312, 241, 320, 219, 338, 184, 315, 167, 302, 131, 304, 13, 288], image)
            if s.breeze > 0 {
                place(xy(354, 120), -0.38 * s.breeze) {
                    g.translateBy(x: -354, y: -120)
                    patch([351, 105, 402, 102, 413, 178, 383, 178, 368, 153])
                }
            }
        }
    }
}
