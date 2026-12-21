import AppKit

/// Positions in the 450 x 580 source art, with positive y towards the floor.
/// One complete stride is two footfalls. Distance, not the source frame
/// number, determines when the heel touches and the other foot lifts.
struct StrollStep {
    let home: Bool
    let distance: CGFloat
    let handoff: CGFloat
    let step: CGFloat
    let phase: CGFloat
    var direction: CGFloat { home ? 1 : -1 }
    var center: CGFloat { home ? 218 : 94 }

    init(home: Bool, age: TimeInterval) {
        self.home = home
        func travel(_ t: TimeInterval) -> CGFloat {
            let d = StrollRoute.distance(at:t)
            return home ? 474-d : d
        }
        // Meet the original head height and tail arc as the camera
        // settles on the first step and lowers onto the seated pose.
        let boundary = min(1,max(0,(abs(age-10.78)-0.68)/0.4))
        handoff = home ? boundary*boundary*(3-2*boundary) : 0
        distance = travel(age)
        let first = travel(home ? 9.46 : 0.56)
        step = travel(home ? 10.02 : 1.12)-first
        phase = (distance-first)/step
    }

    var bob: CGFloat {
        2.45*cos(2 * .pi * (phase-0.045)) - (home ? 3.5 + handoff*(phase>2 ? 6.5:2.9) : 1.5)
    }
    var swing: CGFloat { cos(.pi*(phase-0.055)) }
    var sway: CGFloat { 0.48*sin(phase * .pi) }
    var hip: CGPoint {
        CGPoint(x:center+sway, y:(home ? 431 : 448)+bob)
    }

    struct Foot {
        let ankle: CGPoint
        let angle: CGFloat
        let knee: CGPoint
        let flat: Bool
    }
    func foot(near:Bool) -> Foot {
        func ease(_ v: CGFloat) -> CGFloat {
            let u = min(1,max(0,v))
            return u*u*(3-2*u)
        }
        // Keep the same shoe planted until the other heel has landed.
        let stride = phase - (near == home ? 1 : 0)
        let t = stride - 2*floor(stride/2)
        let u = min(1,max(0,(t-1.115)/0.885))
        let rise = sin(.pi*u)
        let heel = 1-ease(t/0.17) + ease((t-1.66)/0.34)
        let toe = ease((t-0.89)/0.28)*(1-ease((t-1.25)/0.51))
        let roll = 0.42*toe - 0.19*heel
        let sole: CGFloat = home ? 26.5 : 19.5
        // Rotate about the heel at impact, then about the ball of the
        // supporting foot. During flat contact screen x is exactly fixed.
        let pivot: CGFloat = roll < 0 ? -14 : 26
        let forward = step*(0.535-t+2*ease(u)) + pivot*(1-cos(roll)) + sole*sin(roll)
        let lift = 18*rise*rise + pivot*sin(roll) - sole*(1-cos(roll))
        let ankle = CGPoint(x:center+direction*forward, y:567-sole-lift)
        let dx = ankle.x-hip.x, dy = ankle.y-hip.y
        let length = hypot(dx,dy)
        let bone: CGFloat = home ? 57.0 : 51.5
        // Two equal links, bending towards the leading edge. Use a soft
        // extension limit so that the knee cannot snap through at impact.
        let raw = bone*bone-0.25*length*length
        let bend = sqrt(12 + (raw + hypot(raw,38))*0.5)
        let knee = CGPoint(x:hip.x+dx*0.5+direction*dy*bend/length,
                           y:hip.y+dy*0.5-direction*dx*bend/length)
        return Foot(ankle:ankle,angle:direction*roll,knee:knee,flat:t>=0.17 && t<=0.89)
    }
}

/// Rigid pieces cut once from the user's actual side-view drawings.
/// All joints overlap inside the ink so no frame boundary is needed.
private struct StrollPiece {
    let image: CGImage
    let bounds: CGRect
    init(_ source:CGImage, _ points:[CGFloat], shade:CGFloat = 0) {
        let path = CGMutablePath()
        path.move(to:CGPoint(x:points[0],y:points[1]))
        for j in stride(from:2,to:points.count,by:2) {
            path.addLine(to:CGPoint(x:points[j],y:points[j+1]))
        }
        path.closeSubpath()
        let box = path.boundingBoxOfPath.integral
        let w = Int(box.width), h = Int(box.height)
        let c = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
                          space:CGColorSpace(name:CGColorSpace.sRGB)!,
                          bitmapInfo:CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        c.translateBy(x:-box.minX,y:box.maxY)
        c.scaleBy(x:1,y:-1)
        c.addPath(path)
        c.clip()
        c.translateBy(x:0,y:580)
        c.scaleBy(x:1,y:-1)
        c.draw(source,in:CGRect(x:0,y:0,width:450,height:580))
        if shade > 0 {
            c.setBlendMode(.sourceAtop)
            c.setFillColor(red:0.24,green:0.16,blue:0.11,alpha:shade)
            c.fill(CGRect(x:0,y:0,width:450,height:580))
        }
        image = c.makeImage()!
        bounds = box
    }

    func draw(_ c:CGContext, anchor:CGPoint = .zero, at point:CGPoint = .zero,
              angle:CGFloat = 0) {
        c.saveGState()
        c.translateBy(x:point.x,y:point.y)
        c.rotate(by:angle)
        c.scaleBy(x:1,y:-1)
        c.draw(image,in:CGRect(x:bounds.minX-anchor.x,y:anchor.y-bounds.maxY,width:bounds.width,height:bounds.height))
        c.restoreGState()
    }

}

private struct StrollLeg {
    let shoe: StrollPiece
    let ankle: CGPoint
    let level: CGFloat
    let fabric,shadow,edge: CGColor

    init(_ art:CGImage,home:Bool,near:Bool) {
        let tint:CGFloat = near ? 0 : 0.19
        if home {
            ankle = CGPoint(x:254,y:539)
            level = 0.45
            shoe = StrollPiece(art,[238,546,260,534,270,533,296,530,297,568,247,572,232,555],shade:tint)
        } else {
            ankle = CGPoint(x:60,y:543)
            level = -0.49
            shoe = StrollPiece(art,[51,535,71,549,73,563,62,572,14,552,16,531,49,535],shade:tint)
        }
        fabric = near ? CGColor(srgbRed:0.783,green:0.715,blue:0.636,alpha:1)
                      : CGColor(srgbRed:0.628,green:0.551,blue:0.478,alpha:1)
        shadow = CGColor(srgbRed:0.326,green:0.245,blue:0.187,alpha:0.29)
        edge = CGColor(srgbRed:0.294,green:0.217,blue:0.154,alpha:0.8)
    }

    func draw(_ c:CGContext, step:StrollStep, near:Bool) {
        let foot = step.foot(near:near)
        let a = foot.ankle, k = foot.knee
        let h = CGPoint(x:step.hip.x + (near ? -1:1)*step.direction*3,y:step.hip.y-7)
        let t = atan2(h.x-k.x,k.y-h.y), s = atan2(k.x-a.x,a.y-k.y)
        func point(_ p:CGPoint,_ angle:CGFloat,_ x:CGFloat,_ y:CGFloat) -> CGPoint {
            let u = x*step.direction
            return CGPoint(x:p.x+u*cos(angle)-y*sin(angle),y:p.y+u*sin(angle)+y*cos(angle))
        }
        func hip(_ x:CGFloat,_ y:CGFloat)->CGPoint { point(h,t,x,y) }
        func thigh(_ x:CGFloat,_ y:CGFloat)->CGPoint { point(k,t,x,y) }
        func shin(_ x:CGFloat,_ y:CGFloat)->CGPoint { point(k,s,x,y) }
        func cuff(_ x:CGFloat,_ y:CGFloat)->CGPoint {point(a,foot.angle,x,y)}
        let cloth = CGMutablePath()
        cloth.move(to:hip(-19,1))
        cloth.addQuadCurve(to:thigh(-14,-4),control:hip(-20,23))
        cloth.addQuadCurve(to:shin(-15,7),control:CGPoint(x:k.x-13*step.direction,y:k.y))
        cloth.addQuadCurve(to:cuff(-15,-3),control:shin(-17,20))
        cloth.addLine(to:cuff(-16,2))
        cloth.addQuadCurve(to:cuff(15,2),control:cuff(-1,7))
        cloth.addLine(to:cuff(14,-3))
        cloth.addQuadCurve(to:shin(15,10),control:shin(12,28))
        cloth.addQuadCurve(to:thigh(16,-9),control:CGPoint(x:k.x+18*step.direction,y:k.y))
        cloth.addQuadCurve(to:hip(19,2),control:hip(20,24))
        cloth.closeSubpath()
        c.saveGState()
        c.addPath(cloth)
        c.setLineJoin(.round)
        c.setFillColor(fabric)
        c.setStrokeColor(edge)
        c.setLineWidth(1.65)
        c.drawPath(using:.fillStroke)
        c.addPath(cloth)
        c.clip()
        c.setFillColor(shadow)
        c.move(to:hip(-22,0))
        c.addLine(to:hip(-12,0))
        c.addQuadCurve(to:thigh(-10,-6),control:hip(-16,23))
        c.addLine(to:shin(-2,8))
        c.addLine(to:shin(-12,3))
        c.addQuadCurve(to:cuff(-10,0),control:shin(-16,30))
        c.addLine(to:cuff(-19,0))
        c.addLine(to:shin(-24,0))
        c.fillPath()
        c.move(to:thigh(15,-8))
        c.addQuadCurve(to:shin(9,7),control:thigh(5,-4))
        c.addLine(to:shin(16,2))
        c.fillPath()
        c.move(to:cuff(-15,-8))
        c.addQuadCurve(to:cuff(13,-4),control:cuff(3,-10))
        c.addLine(to:cuff(-11,-4))
        c.fillPath()
        c.setStrokeColor(shadow)
        c.setLineWidth(1.2)
        c.move(to:hip(-12,4))
        c.addLine(to:thigh(-10,-9))
        c.move(to:shin(-10,11))
        c.addQuadCurve(to:cuff(-10,-12),control:shin(-12,29))
        c.strokePath()
        c.restoreGState()
        shoe.draw(c,anchor:ankle,at:a,angle:level+foot.angle)
    }
}

private struct StrollFigure {
    let nearLeg,farLeg: StrollLeg
    let body,nearArm,farArm: StrollPiece
    let head, tail: StrollPiece?
    let back,front: CGPoint

    init(_ art:CGImage,top:CGImage? = nil) {
        let home = top != nil
        nearLeg = StrollLeg(art,home:home,near:true)
        farLeg = StrollLeg(art,home:home,near:false)
        if let top {
            front = CGPoint(x:185,y:340)
            back = CGPoint(x:249,y:340)
            head = StrollPiece(top,[110,40,331,40,325,166,318,174,312,182,303,185,300,248,282,304,239,303,198,299,131,303])
            tail = StrollPiece(top,[301,177,315,174,355,174,354,230,312,230,302,194])
            body = StrollPiece(art,[188,292,248,294,
                259,316,261,344,257,378,269,392,274,422,279,444,211,441,185,438,162,429,171,396,179,372,170,348,165,335,172,323,187,310])
            nearArm = StrollPiece(art,[171,328,180,326,188,330,194,339,197,347,185,368,177,383,164,410,157,432,144,455,124,440,126,390])
            farArm = StrollPiece(art,[243,331,249,328,258,332,262,342,307,392,320,426,305,445,282,427,270,411,259,394,256,370])
        } else {
            front = CGPoint(x:122,y:364)
            back = CGPoint(x:70,y:365)
            head = nil
            tail = nil
            body = StrollPiece(art,[15,177,201,177,196,343,139,349,141,370,136,379,134,403,142,418,153,439,162,464,119,472,109,458,
                 89,455,62,461,54,453,58,415,63,390,60,369,66,351,21,349])
            nearArm = StrollPiece(art,[124,355,132,352,139,356,148,367,190,428,185,469,161,466,156,445,149,433,139,411,128,395,119,383,124,365])
            farArm = StrollPiece(art,[3,388,55,366,66,357,70,363,64,386,58,417,31,454,12,457])
        }
    }

    func draw(_ c:CGContext, step s:StrollStep) {
        farLeg.draw(c,step:s,near:false)
        nearLeg.draw(c,step:s,near:true)
        c.saveGState()
        let pitch = 0.008*sin(.pi*s.phase)
        let axis = CGPoint(x:s.center,y:s.home ? 431 : 448)
        c.translateBy(x:s.hip.x,y:s.hip.y)
        c.rotate(by:pitch)
        c.translateBy(x:-axis.x,y:-axis.y)
        let reach = (1 + s.swing*s.direction)*0.5 - 0.08*s.handoff
        let tailPivot = CGPoint(x:305,y:181)
        tail?.draw(c,anchor:tailPivot,at:CGPoint(x:305,y:188),
                   angle:(-0.54 + s.swing*0.62 + 0.23*sin(.pi*s.phase))*(1-s.handoff))
        c.saveGState()
        c.clip(to:CGRect(x:0,y:s.home ? 333:364,width:450,height:180))
        farArm.draw(c,anchor:back,at:back,angle:s.direction*reach*(s.home ? 0.82 : 0.89))
        c.restoreGState()
        body.draw(c)
        head?.draw(c,at:CGPoint(x:0,y:7))
        nearArm.draw(c,anchor:front,at:front,angle:-s.direction*reach*(s.home ? 0.83 : 0.85))
        c.restoreGState()
    }
}

@MainActor final class StrollWalker {
    private let side,home:StrollFigure
    private let cat:StrollCat

    init?(folder:URL) {
        func art(_ file:String) -> CGImage? {
            guard let source = CGImageSourceCreateWithURL(folder.appendingPathComponent(file) as CFURL,nil) else {return nil}
            return CGImageSourceCreateImageAtIndex(source,0,[kCGImageSourceShouldCacheImmediately:true] as CFDictionary)
        }
        guard let a=art("019.png"),let b=art("Steps/head-154.png"),
              let top=art("Steps/head-146.png"),let cat=StrollCat(folder:folder) else {return nil}
        side = StrollFigure(a)
        home = StrollFigure(b,top:top)
        self.cat = cat
    }

    func draw(in c:CGContext, age:TimeInterval) {
        let returning = age>8
        let step = StrollStep(home:returning,age:age)
        c.saveGState()
        c.interpolationQuality = .medium
        c.setAllowsAntialiasing(true)
        c.translateBy(x:0,y:580)
        c.scaleBy(x:1,y:-1)
        (returning ? home : side).draw(c,step:step)
        if !returning {cat.draw(in:c,distance:step.distance)}
        c.restoreGState()
    }
}
