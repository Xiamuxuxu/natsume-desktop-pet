import AppKit

/// Spring 03. All joints use the original 560 × 929 painting, with y pointing down.
/// The cat's local origin is the collar. The crown is sampled from the live head
/// mesh, so nods, breathing and following the pointer do not dislodge the paws.
struct SpringSnack {
    static let prelude: Float = 1.80
    static let duration = prelude + 5.40
    static let takeoff = prelude + 0.34
    static let landing = prelude + 0.96
    static let crownPoint = UV(188,8)
    struct Perch {
        var shift = UV.zero
        var angle: CGFloat = 0
    }
    static let scale: CGFloat = 0.79
    static let origin = CGPoint(x:280-244*scale, y:929*(1-scale))
    let t, rub, clock: CGFloat
    let settled: Bool
    init(age: Float, settled: Bool = false, rub: Float = 0, clock: Float = 0) {
        self.t = CGFloat(age - Self.prelude)
        self.settled = settled
        self.rub = CGFloat(rub)
        self.clock = CGFloat(clock)
    }

    static func lids(at age: Float) -> Float {
        let t = age - prelude
        func close(_ a:Float,_ b:Float,_ c:Float,_ d:Float) -> Float {
            idleEase((t-a)/(b-a)) * (1-idleEase((t-c)/(d-c)))
        }
        return max(close(-0.81,-0.70,-0.57,-0.39), close(0.14,0.22,0.24,0.36),close(0.91,0.99,1.12,1.32),
                   close(2.26,2.45,2.98,3.28),close(3.64,3.81,4.69,5.14))
    }
    private func ease(_ a:CGFloat,_ b:CGFloat) -> CGFloat { CGFloat(idleEase(Float((t-a)/(b-a)))) }
    private func pulse(_ a:CGFloat,_ b:CGFloat,_ c:CGFloat) -> CGFloat { ease(a,b)*(1-ease(b,c)) }
    private var jump: CGFloat {
        // Round the changes of velocity at push-off and first contact.
        // The middle of the flight runs on a constant clock under gravity.
        func ramp(_ x: CGFloat, _ radius: CGFloat) -> CGFloat {
            if x < -radius { return 0 }
            if x > radius { return x }
            return (x + radius) * (x + radius) / (4 * radius)
        }
        let start = CGFloat(Self.takeoff-Self.prelude), end = CGFloat(Self.landing-Self.prelude)
        return (ramp(t-start,0.042) - ramp(t-end,0.016)) / (end-start)
    }
    private var load: CGFloat { pulse(0.03,0.23,0.34) }
    private var land: CGFloat { ease(0.74,0.96) }
    private var spring: CGFloat { pulse(0.96,1.035,1.20)-0.30*pulse(1.20,1.31,1.55) }
    private var thrust: CGFloat { pulse(0.25,0.36,0.53) }
    private var lift: CGFloat { pulse(2.03,2.43,2.91) + pulse(3.36,3.80,4.29) }
    private var swallow: CGFloat { pulse(3.04,3.23,3.46) + pulse(4.61,4.84,5.25) }
    private var chew: CGFloat {
        pulse(2.46,2.57,2.71) + 0.82*pulse(2.71,2.83,3.01)
        + pulse(3.83,3.95,4.10) + 0.91*pulse(4.10,4.23,4.37) + 0.63*pulse(4.37,4.47,4.61)
    }
    var floorOpacity: CGFloat { 1-ease(0.31,0.49) }
    // Each hind foot advances once. Their mean is the path of the hips.
    // The stance foot cancels the movement of the hips until its own step.
    private var nearStep: CGFloat { ease(-1.70,-1.28) }
    private var farStep: CGFloat { ease(-1.34,-0.92) }
    private var approach: CGFloat { 36*(2-nearStep-farStep) }
    private var rise: CGFloat { 7*sin(.pi*nearStep) + 6*sin(.pi*farStep) }
    private var lookUp: CGFloat { ease(-1.46,-0.91)*(1-ease(-0.39,0.09)) }
    private var meow: CGFloat { pulse(-1.00,-0.84,-0.63) }
    private var nudge: CGFloat { pulse(-0.84,-0.60,-0.31) }
    private var neck: CGPoint {
        let u = jump
        // Leave room for the whole belly to pass the side of the head.
        let x = 420 + approach + 76*ease(0.30,0.58) - 308*ease(0.57,0.96)
        let y = 727 - rise + 23*load - 725*u - 1610*u*(1-u) + 6*spring
        return CGPoint(x:x,y:y)
    }
    // Use the same rigid crown frame for the face, both paws and pointer hits.
    // A small counter-rotation lets the cat balance while the boy pitches forward.
    private func onCrown(_ perch:Perch) -> CGAffineTransform {
        let p = neck
        return CGAffineTransform(translationX:p.x + land*CGFloat(perch.shift.x),
                                 y:p.y + land*CGFloat(perch.shift.y)).rotated(by:land*perch.angle)
    }
    var center: CGPoint { center(on:Perch()) }
    func center(on perch:Perch) -> CGPoint {
        let p = CGPoint(x:0,y:-69).applying(onCrown(perch))
        return CGPoint(x:(Self.origin.x+p.x*Self.scale)/560, y:(Self.origin.y+p.y*Self.scale)/929)
    }

    static func removeCat(from c: CGContext, rect: CGRect) {
        c.saveGState()
        c.translateBy(x:rect.minX,y:rect.maxY)
        c.scaleBy(x:rect.width/560,y:-rect.height/929)
        // Follow the sliver of daylight between the dangling hand and left ear.
        let edge: [CGPoint] = [.init(x:322,y:657),.init(x:328,y:634),.init(x:336,y:620),
            .init(x:345,y:607),.init(x:342,y:520),.init(x:600,y:520),.init(x:600,y:955),
            .init(x:285,y:955),.init(x:285,y:662)]
        c.addLines(between:edge)
        c.closePath()
        c.clip()
        c.clear(c.boundingBoxOfClipPath)
        c.restoreGState()
    }

    func draw(person: CGImage, face: CGImage, in g: CGContext, cat: CGContext, rect: CGRect,
              perch: Perch, eyes: CGPoint) -> CGPoint {
        let canvas = CGRect(x:0,y:0,width:g.width,height:g.height)
        let sx = rect.width/560, sy = rect.height/929
        let plate = CGRect(x:-rect.minX/sx,y:-rect.minY/sy,width:canvas.width/sx,height:canvas.height/sy)
        let s = Self.scale, o = Self.origin
        func start(_ c: CGContext) {
            c.clear(canvas)
            c.saveGState()
            c.interpolationQuality = .high
            c.translateBy(x:rect.minX+o.x*sx,y:rect.maxY-o.y*sy)
            c.scaleBy(x:sx*s,y:-sy*s)
            c.setLineCap(.round)
            c.setLineJoin(.round)
        }
        func portrait(_ c: CGContext, _ image: CGImage) {
            c.saveGState()
            c.scaleBy(x:1,y:-1)
            c.draw(image,in:CGRect(x:plate.minX,y:-plate.maxY,width:plate.width,height:plate.height))
            c.restoreGState()
        }
        start(g)
        portrait(g,person)
        g.restoreGState()
        start(cat)
        let frame = onCrown(perch)
        cat.saveGState()
        cat.concatenate(frame)
        hindquarters(cat)
        cat.restoreGState()
        // Keep the back layer behind the hair for the entire arc. Only the
        // overlap with the crown hides the belly, never a timed cut or resize.
        cat.saveGState()
        cat.setBlendMode(.destinationOut)
        portrait(cat,person)
        cat.restoreGState()
        cat.concatenate(frame)
        if land > 0 {
            g.saveGState()
            g.translateBy(x:rect.minX+o.x*sx,y:rect.maxY-o.y*sy)
            g.scaleBy(x:sx*s,y:-sy*s)
            g.concatenate(frame)
            g.translateBy(x:0,y:14)
            g.scaleBy(x:112,y:44)
            g.setBlendMode(.sourceAtop)
            let shadow = CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB)!,
                colors:[color(0x57271d,0.34*land),color(0x57271d,0)] as CFArray,locations:nil)!
            g.drawRadialGradient(shadow,startCenter:.zero,startRadius:0.14,endCenter:.zero,endRadius:1,
                                 options:[.drawsBeforeStartLocation])
            g.restoreGState()
        }
        let bob = 2.3*sin(2.22*clock) - 4.8*chew + 5.7*swallow - 4.7*lift
        let tilt = 0.24*lookUp + 0.09*pulse(0,0.17,0.34) - 0.14*pulse(0.30,0.58,0.91)
            - 0.115*land + 0.073*lift - 0.037*chew + 0.105*rub
        forepaw(cat)
        // Incline the face about its centre so the chin comes towards the sleeve.
        cat.translateBy(x:6*rub-23*lookUp-6*nudge,y:-bob+2*abs(rub)-8*lookUp-4*meow-6*nudge)
        cat.rotate(by:tilt - 0.35*perch.angle*land)
        // Collar, bell and chin stay together as he turns to the skewer.
        collar(cat)
        cat.saveGState()
        cat.translateBy(x:-420,y:-727)
        cat.move(to:pt(323,657))
        cat.addLines(between:[pt(330,635),pt(337,622),pt(346,607),pt(344,520),pt(547,520),pt(531,690),pt(505,711)])
        cat.addCurve(to:pt(342,713),control1:pt(478,749),control2:pt(378,745))
        cat.addLine(to:pt(317,690))
        cat.closePath()
        cat.clip()
        portrait(cat,face)
        glanceUp(cat)
        // Restore the muzzle behind the three coloured dumplings.
        cat.move(to:pt(380,680))
        cat.addQuadCurve(to:pt(425,681),control:pt(404,679))
        cat.addLine(to:pt(444,742))
        cat.addLine(to:pt(391,739))
        cat.addQuadCurve(to:pt(380,680),control:pt(375,717))
        cat.setFillColor(color(0xfffbf7))
        cat.fillPath()
        cat.restoreGState()
        chin(cat)
        snack(cat)
        cat.restoreGState()
        g.draw(cat.makeImage()!,in:canvas)
        return CGPoint(x:(o.x+eyes.x*560*s)/560, y:(o.y+eyes.y*929*s)/929)
    }

    private func pt(_ x:CGFloat,_ y:CGFloat) -> CGPoint { CGPoint(x:x,y:y) }
    private func color(_ rgb:Int,_ alpha:CGFloat=1) -> CGColor {
        CGColor(srgbRed:CGFloat(rgb>>16)/255,green:CGFloat(rgb>>8 & 255)/255,blue:CGFloat(rgb & 255)/255,alpha:alpha)
    }
    private var ink: CGColor { color(0x4d3328) }
    private func shade(_ c:CGContext,_ top:Int,_ base:Int,_ a:CGPoint,_ b:CGPoint,_ width:CGFloat=3.4) {
        guard let outline = c.path else { return }
        c.saveGState()
        c.clip()
        let colors = [color(top),color(top),color(base)] as CFArray
        let paint = CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB)!,colors:colors,locations:[0,0.56,1])!
        c.drawLinearGradient(paint,start:a,end:b,options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        c.restoreGState()
        c.addPath(outline)
        stroke(c,width)
    }
    private func stroke(_ c:CGContext,_ width:CGFloat=3.4) {
        c.setStrokeColor(ink)
        c.setLineWidth(width)
        c.strokePath()
    }
    private func ball(_ c:CGContext,_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ light:Int,_ dark:Int) {
        c.addEllipse(in:CGRect(x:x-r,y:y-r,width:r*2,height:r*2))
        shade(c,light,dark,pt(x-r*0.4,y-r),pt(x+r*0.26,y+r),2.7)
        c.setFillColor(color(0xffffff,0.54))
        c.fillEllipse(in:CGRect(x:x-r*0.58,y:y-r*0.65,width:r*0.55,height:r*0.29))
    }

    private func glanceUp(_ c:CGContext) {
        // The gaze leads the chin. Clip the pupils inside the painted lids,
        // leaving the existing closed-eye and mouse responses unobstructed.
        let glance = ease(-1.63,-1.09)*(1-ease(-0.34,0.18))
        let visible = 1 - CGFloat(Self.lids(at:Float(t)+Self.prelude))
        guard glance > 0, visible > 0, abs(rub) < 0.001 else { return }
        func iris(_ left: CGPoint, _ right: CGPoint, _ a: CGPoint, _ b: CGPoint,
                  _ bottom: CGPoint, _ center: CGPoint, _ r: CGFloat) {
            c.saveGState()
            c.move(to:left)
            c.addCurve(to:right,control1:a,control2:b)
            c.addQuadCurve(to:left,control:bottom)
            c.clip()
            c.setAlpha(min(1,glance*4)*visible*visible)
            c.beginTransparencyLayer(auxiliaryInfo:nil)
            c.setFillColor(color(0xfffdfb))
            c.fill(c.boundingBoxOfClipPath)
            c.translateBy(x:center.x-6.5*glance,y:center.y-3.1*glance)
            c.rotate(by:0.10)
            c.setFillColor(color(0x402c22))
            c.fillEllipse(in:CGRect(x:-r,y:-14,width:r*2,height:28))
            c.setFillColor(color(0xfffcf7))
            c.fillEllipse(in:CGRect(x:-5,y:-5,width:5.5,height:4.8))
            c.endTransparencyLayer()
            c.restoreGState()
        }
        iris(pt(347,657),pt(383,666),pt(355,632),pt(383,636),pt(365,657),pt(368,651),8.4)
        iris(pt(429,671),pt(473,675),pt(438,643),pt(469,648),pt(451,669),pt(447,662),9.1)
    }

    private func hindquarters(_ c:CGContext) {
        // The torso is a rigid, round volume. Lower the pelvis over the
        // planted paws, then bring it up behind the shoulders to perch.
        let tuck = ease(0.48,0.81)
        let trail = pulse(0.38,0.67,0.97)
        let pitch = -0.14*trail - 0.08*tuck
        c.saveGState()
        c.translateBy(x:20*tuck,y:-7*load + 3*thrust - 12*tuck - 39*ease(0.81,1.02) - 5*spring)
        c.rotate(by:pitch)
        c.saveGState()
        c.translateBy(x:80,y:118-79*tuck)
        let flick = -0.74*pulse(-1.24,-0.86,-0.38) + 0.3*pulse(-0.38,-0.21,0.04)
        c.rotate(by:0.24*sin(3.64*clock)+0.52*thrust-0.94*ease(0.58,0.96)+0.31*rub+flick)
        c.move(to:pt(-10,-12))
        c.addCurve(to:pt(42,-14),control1:pt(17,-5),control2:pt(27,-60))
        c.addCurve(to:pt(-6,22),control1:pt(48,13),control2:pt(23,31))
        shade(c,0xfffbf6,0xccbdc3,pt(14,-25),pt(22,23))
        c.restoreGState()
        for side:CGFloat in [-1,1] {
            c.saveGState()
            // Both toes hold the floor during anticipation. The far foot
            // follows a little later on the way up, folding behind the belly.
            let lag: CGFloat = side > 0 ? 0.045 : 0
            let fold = ease(0.44+lag,0.72+lag)
            let kick = pulse(0.31,0.39+lag,0.56+lag)
            let step = side < 0 ? nearStep : farStep
            let liftFoot = sin(.pi*step)
            let plant = 72*(1-step)-approach
            c.translateBy(x:side*(48-11*fold)+9*kick+plant, y:146-16*load+9*kick-12*fold+rise-16*liftFoot)
            c.rotate(by:-0.23*side-0.29*fold*side-0.15*kick+0.24*liftFoot)
            c.move(to:pt(-20,-2))
            c.addCurve(to:pt(-12,39),control1:pt(-20,10),control2:pt(-23,34))
            c.addCurve(to:pt(22,3),control1:pt(12,48),control2:pt(20,27))
            shade(c,0xfbf7f3,0xdbced3,pt(8,31),pt(1,9))
            for a:CGFloat in [-9,-2] {
                c.move(to:pt(a,39))
                c.addQuadCurve(to:pt(a+2,32),control:pt(a,35))
                stroke(c,1.6)
            }
            c.restoreGState()
        }
        c.move(to:pt(-63,-24))
        c.addCurve(to:pt(-91,126),control1:pt(-76,18),control2:pt(-114,82))
        c.addCurve(to:pt(77,144),control1:pt(-70,175),control2:pt(43,178))
        c.addCurve(to:pt(64,-21),control1:pt(119,106),control2:pt(92,36))
        c.addCurve(to:pt(-63,-24),control1:pt(46,-73),control2:pt(-47,-73))
        c.closePath()
        let body = c.path!
        shade(c,0xfffcf7,0xd6c9cd,pt(-10,7),pt(2,163))
        c.saveGState()
        c.addPath(body)
        c.clip()
        c.setFillColor(color(0xa19792,0.93))
        c.fillEllipse(in:CGRect(x:71,y:2,width:73,height:118))
        c.setFillColor(color(0xe9a86c,0.98))
        c.fillEllipse(in:CGRect(x:43,y:-80,width:78,height:121))
        c.restoreGState()
        c.addPath(body)
        stroke(c)
        c.restoreGState()
    }
    private func forepaw(_ c:CGContext) {
        // Rotate a fixed-length foreleg at the shoulder. Once planted it
        // shares the crown's motion, independently of the chewing head.
        let reach = pulse(0.23,0.49,0.86)
        c.saveGState()
        c.translateBy(x:-57,y:-12-16*land-7*spring)
        let swing = 0.19*sin(.pi*farStep) - 0.19*sin(.pi*nearStep)
        c.rotate(by:-0.61+0.76*reach+0.13*load-0.77*land+swing+0.58*lookUp)
        c.move(to:pt(7,-21))
        c.addCurve(to:pt(-61,-12),control1:pt(-14,-19),control2:pt(-46,-19))
        c.addCurve(to:pt(-60,13),control1:pt(-77,-5),control2:pt(-74,9))
        c.addQuadCurve(to:pt(4,15),control:pt(-35,19))
        shade(c,0xfffcf7,0xe0d3d3,pt(-34,-16),pt(-44,17))
        for a:CGFloat in [1,7] {
            c.move(to:pt(-69,a))
            c.addQuadCurve(to:pt(-63,a-1),control:pt(-66,a-2))
            stroke(c,1.5)
        }
        c.restoreGState()
    }
    private func collar(_ c:CGContext) {
        c.move(to:pt(-80,-26))
        c.addQuadCurve(to:pt(78,-25),control:pt(-7,39))
        c.addQuadCurve(to:pt(-80,-26),control:pt(-2,63))
        shade(c,0xaa5148,0x853939,pt(1,0),pt(0,20),2.9)
        let x = -27 - 7*thrust + 4*spring + 3*sin(3*clock)
        ball(c,x,22,13,0xffdb77,0xbe8235)
        c.move(to:pt(x-11,19))
        c.addQuadCurve(to:pt(x+12,23),control:pt(x,16))
        c.move(to:pt(x-1,27))
        c.addLine(to:pt(x-3,33))
        stroke(c,2.3)
        c.setFillColor(ink)
        c.fillEllipse(in:CGRect(x:x-4,y:23,width:6,height:6))
    }
    private func chin(_ c:CGContext) {
        let y = 9 + 4*chew + 2*lift
        c.move(to:pt(-84,-27))
        c.addCurve(to:pt(83,-18),control1:pt(-54,19),control2:pt(57,22))
        c.addCurve(to:pt(-84,-27),control1:pt(56,12),control2:pt(-44,9))
        c.setFillColor(color(0xe2d7d6))
        c.fillPath()
        c.move(to:pt(-86,-27))
        c.addCurve(to:pt(4,y),control1:pt(-69,-2),control2:pt(-33,y))
        c.addQuadCurve(to:pt(84,-20),control:pt(63,y+2))
        stroke(c,3.1)
        let open = max(0.92*meow,0.68*lift+0.52*chew-0.10)
        if open > 0 {
            c.move(to:pt(-28,-39))
            c.addCurve(to:pt(-9,-38),control1:pt(-26,-39+25*open),control2:pt(-13,-38+24*open))
            c.setFillColor(color(0xdb8081))
            c.setStrokeColor(ink)
            c.setLineWidth(2.3)
            c.drawPath(using:.fillStroke)
        }
        c.move(to:pt(-35,-46))
        c.addQuadCurve(to:pt(-19,-44),control:pt(-32,-35))
        c.addQuadCurve(to:pt(1,-41),control:pt(-6,-32))
        stroke(c,2.5)
    }
    private func snack(_ c:CGContext) {
        // Each bite removes the leading dumpling at the lips. Slide the next
        // dumpling along the bamboo instead of regrowing the previous one.
        let first = settled ? 1 : ease(2.40,2.56)
        let second = settled ? 1 : ease(3.77,3.95)
        let advance = settled ? 2 : ease(2.52,2.92)+ease(3.93,4.35)
        let u = lift
        let x = -14 - 5*u + 5*chew
        let y = 2 - 36*u + 3*chew + 4*load - 9*thrust - 3*land
        let angle = -0.51 - 0.16*land + 0.15*u - 0.23*thrust + 0.07*chew
        c.saveGState()
        c.translateBy(x:x,y:y)
        c.rotate(by:angle)
        let grip = 80 - 21*advance
        // Keep the bamboo tip under the first visible dumpling as it slides up.
        let tip = max(0,(first + second - advance)*27)
        c.move(to:pt(0,tip))
        c.addLine(to:pt(0,grip+26))
        stroke(c,6.5)
        c.move(to:pt(0,tip))
        c.addLine(to:pt(0,grip+26))
        c.setStrokeColor(color(0xce9660))
        c.setLineWidth(2.9)
        c.strokePath()
        let palette = [(0xf4b6be,0xd78799),(0xfff6e1,0xdcc4a7),(0xb7ce83,0x7da057)]
        for i in 0..<3 {
            let size = [1-first,1-second,1][i]
            guard size > 0.02 else { continue }
            let at = (CGFloat(i)-advance)*27
            ball(c,0,at,15.7*size,palette[i].0,palette[i].1)
        }
        c.translateBy(x:0,y:grip)
        c.rotate(by:-angle)
        // A bent foreleg links the gripping paw to the right shoulder.
        let dx = 71 - x + sin(angle)*grip
        let dy = 10 - y - cos(angle)*grip
        c.move(to:pt(dx-2,dy-19))
        c.addCurve(to:pt(-8,-6),control1:pt(dx*0.75,dy+3),control2:pt(-3,-21))
        c.addCurve(to:pt(7,15),control1:pt(-17,2),control2:pt(-5,14))
        c.addQuadCurve(to:pt(dx+17,dy+6),control:pt(dx+20,18+dy*0.52))
        c.addQuadCurve(to:pt(dx+10,dy-29),control:pt(dx+17,dy-13))
        shade(c,0xfffbf7,0xe0d4d3,pt(0,-10),pt(2,16))
        c.move(to:pt(dx-3,dy-18))
        c.addQuadCurve(to:pt(dx+10,dy-29),control:pt(dx+6,dy-24))
        stroke(c,3.0)
        c.move(to:pt(-10,1))
        c.addQuadCurve(to:pt(-3,0),control:pt(-6,-1))
        stroke(c,1.7)
        c.restoreGState()
    }
}
