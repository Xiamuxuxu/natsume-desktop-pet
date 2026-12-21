import AppKit
import ImageIO

/// The face, collar, bell and markings come from drawing 019. Each paw
/// follows its own ground contact, independent of the source frame numbers.
@MainActor final class StrollCat {
    private let body: CGImage
    private let silhouette: CGPath
    private let pom: CGPath
    private let belly: CGPath
    private let flank: CGPath

    private static func color(_ rgb: Int, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat(rgb >> 16)/255, green: CGFloat((rgb >> 8)&255)/255,
                blue: CGFloat(rgb&255)/255, alpha: alpha)
    }
    private let outline = color(0x514a47,0.73)
    private let cream = color(0xf5f4ef)
    private let shade = color(0xc7c1c3)
    private let farCream = color(0xe5e3df)
    private let farShade = color(0xc1bcbf)
    private let crease = color(0x675854,0.65)

    init?(folder: URL) {
        let url = folder.appendingPathComponent("019.png")
        guard let source = CGImageSourceCreateWithURL(url as CFURL,nil),
              let pixels = CGImageSourceCreateImageAtIndex(source,0,[kCGImageSourceShouldCacheImmediately:true] as CFDictionary),
              let cat = pixels.cropping(to:CGRect(x:210,y:390,width:230,height:184)) else {return nil}
        body = cat

        // Stop just inside the lower contour of the coat, above the old paws.
        let mask = CGMutablePath()
        mask.move(to:CGPoint(x:210,y:390))
        mask.addLine(to:CGPoint(x:409,y:390))
        mask.addLine(to:CGPoint(x:399.3,y:453.4))
        mask.addCurve(to:CGPoint(x:415.7,y:482),control1:CGPoint(x:406.8,y:460.7),control2:CGPoint(x:413.5,y:471))
        mask.addLine(to:CGPoint(x:440,y:482))
        mask.addLine(to:CGPoint(x:440,y:519))
        mask.addLine(to:CGPoint(x:413.7,y:519))
        mask.addCurve(to:CGPoint(x:278,y:537),control1:CGPoint(x:386,y:534),control2:CGPoint(x:318,y:529))
        mask.addLine(to:CGPoint(x:210,y:537))
        mask.closeSubpath()
        silhouette = mask

        let tail = CGMutablePath()
        tail.move(to:CGPoint(x:397,y:453))
        tail.addLine(to:CGPoint(x:404,y:433))
        tail.addLine(to:CGPoint(x:440,y:433))
        tail.addLine(to:CGPoint(x:440,y:483))
        tail.addLine(to:CGPoint(x:413,y:483))
        tail.closeSubpath()
        pom = tail

        let base = CGMutablePath()
        base.move(to:CGPoint(x:269.2,y:525))
        base.addCurve(to:CGPoint(x:342,y:550.2),control1:CGPoint(x:279,y:544),control2:CGPoint(x:307,y:550.2))
        base.addCurve(to:CGPoint(x:416,y:512),control1:CGPoint(x:386,y:550.2),control2:CGPoint(x:410.7,y:539.8))
        belly = base

        let fill = CGMutablePath()
        fill.move(to:CGPoint(x:269.4,y:523.8))
        fill.addCurve(to:CGPoint(x:345,y:540.5),control1:CGPoint(x:282,y:537),control2:CGPoint(x:318,y:541))
        fill.addCurve(to:CGPoint(x:415.8,y:509),control1:CGPoint(x:383,y:540),control2:CGPoint(x:411,y:533))
        fill.addQuadCurve(to:CGPoint(x:269.4,y:523.8),control:CGPoint(x:357,y:502))
        flank = fill
    }

    private func paint(_ c: CGContext, clippedTo mask: CGPath) {
        c.saveGState()
        c.addPath(mask)
        c.clip()
        c.translateBy(x:210,y:574)
        c.scaleBy(x:1,y:-1)
        c.draw(body,in:CGRect(x:0,y:0,width:230,height:184))
        c.restoreGState()
    }

    /// Positive X points backwards on this leftgoing walk. During stance the
    /// local toe advances by exactly the distance travelled by the torso.
    private func paw(_ c:CGContext, phase:CGFloat, front:Bool, near:Bool, dx:CGFloat, dy:CGFloat) {
        let p = phase-floor(phase)
        let duty: CGFloat = 0.565
        let t = max(0,(p-duty)/(1-duty))
        let reach = (p-duty/2 - t*t*(3-2*t))*Self.stride
        let lift = pow(sin(.pi*t),2)
        let x: CGFloat = (front ? 302 : 389) + (near ? 0 : -6)
        let ankleX = x + reach
        let ankleY: CGFloat = (near ? 567 : 559) - (front ? 10.5 : 9)*lift
        let shoulderX: CGFloat = x + (front ? 3 : 1) + dx
        let shoulderY: CGFloat = (front ? 533 : 536) + dy
        let bend: CGFloat = (front ? -8.4 : 10.5)*(0.26+0.74*lift)
        let kneeX = shoulderX + (ankleX-shoulderX)*0.53 + bend
        let kneeY = shoulderY + (ankleY-shoulderY)*0.45
        let left = shoulderX - (front ? 13 : 16)
        let right = shoulderX + (front ? 13 : 15.6)
        let endY = shoulderY + (front ? 5.2 : -7.7)
        let ink:CGColor = front ? (near ? cream : farCream) : (near ? shade : farShade)
        let leg = CGMutablePath()
        leg.move(to:CGPoint(x:left,y:shoulderY))
        leg.addCurve(to:CGPoint(x:ankleX-6.8,y:ankleY-5.6),
                     control1:CGPoint(x:left + (front ? -0.8 : 1.9),y:shoulderY+6),
                     control2:CGPoint(x:kneeX-6.7,y:kneeY+4))
        leg.addCurve(to:CGPoint(x:ankleX-7.4,y:ankleY-1.9),
                     control1:CGPoint(x:ankleX-7,y:ankleY-4.5),
                     control2:CGPoint(x:ankleX-9.7,y:ankleY-3.6))
        leg.addCurve(to:CGPoint(x:ankleX+5.4,y:ankleY-2.2),
                     control1:CGPoint(x:ankleX-4.7,y:ankleY+0.8),
                     control2:CGPoint(x:ankleX+1.7,y:ankleY+0.4))
        leg.addCurve(to:CGPoint(x:right,y:endY),
                     control1:CGPoint(x:ankleX+10,y:ankleY-5.1),
                     control2:CGPoint(x:kneeX+13.2,y:kneeY+3))
        c.addPath(leg)
        c.setFillColor(ink)
        c.setStrokeColor(outline)
        c.setLineWidth(1.22)
        c.drawPath(using:.fillStroke)
        c.setStrokeColor(crease)
        c.setLineWidth(0.86)
        for i in [CGFloat(-4.1),-0.7] {
            c.move(to:CGPoint(x:ankleX+i,y:ankleY-0.8))
            c.addQuadCurve(to:CGPoint(x:ankleX+i+1.2,y:ankleY-4.0),control:CGPoint(x:ankleX+i,y:ankleY-2.9))
        }
        c.strokePath()
    }

    private static let stride: CGFloat = 84
    func draw(in c: CGContext, distance: CGFloat) {
        c.saveGState()
        defer {c.restoreGState()}
        c.setLineCap(.round)
        c.setLineJoin(.round)
        c.interpolationQuality = .high
        let phase = (distance-397)/Self.stride+0.43
        let a = 2*CGFloat.pi*phase
        let dx = 0.55*sin(a-0.3)
        let dy = 1.24*cos(2*a-0.36)
        let pitch = 0.013*sin(a+0.32)
        // Hind feet lead the front feet on the same side. The opposite
        // pair lands half a cycle later, with a short double support.
        paw(c,phase:phase+0.5,front:true,near:false,dx:dx,dy:dy)
        paw(c,phase:phase+0.71,front:false,near:false,dx:dx,dy:dy)
        c.saveGState()
        c.translateBy(x:340+dx,y:505+dy)
        c.rotate(by:pitch)
        c.translateBy(x:-340,y:-505)
        c.saveGState()
        c.translateBy(x:403,y:470)
        c.rotate(by:0.21*sin(a-0.93))
        c.translateBy(x:-403,y:-470)
        paint(c,clippedTo:pom)
        c.restoreGState()
        paint(c,clippedTo:silhouette)
        c.addPath(belly)
        c.setFillColor(shade)
        c.setStrokeColor(outline)
        c.setLineWidth(1.5)
        c.drawPath(using:.fillStroke)
        c.restoreGState()
        paw(c,phase:phase+0.21,front:false,near:true,dx:dx,dy:dy+50*pitch)
        c.saveGState()
        c.translateBy(x:340+dx,y:505+dy)
        c.rotate(by:pitch)
        c.translateBy(x:-340,y:-505)
        c.addPath(flank)
        c.setFillColor(cream)
        c.fillPath()
        c.restoreGState()
        paw(c,phase:phase,front:true,near:true,dx:dx,dy:dy-35*pitch)
    }
}
