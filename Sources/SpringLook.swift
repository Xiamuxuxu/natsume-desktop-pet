import AppKit
import simd

/// Same order as Looks/spring-1 ... spring-4 and the click-to-change wardrobe.
enum SpringLook: Int, CaseIterable {
    case reading, breeze, snack, pat

    var key: String { "spring-\(rawValue + 1)" }
    var title: String {
        switch self {
        case .reading: "顶猫翻书"
        case .breeze: "迎风赏樱"
        case .snack: "头顶吃团子"
        case .pat: "弯腰摸头"
        }
    }

    var size: UV {
        switch self {
        case .reading: [499, 1248]
        case .breeze: [499, 1194]
        case .snack: [560, 929]
        case .pat: [546, 927]
        }
    }

    var animation: IdleAnimation {
        switch self {
        case .reading:
            IdleAnimation(duration: 4.2, attention: .hold(0.08, 0.78, 3.22, 4.06), subjectX: 0.74,
                          blink: .pulse(2.30, 2.42, 2.60), patches: [])
        case .breeze:
            IdleAnimation(duration: 4.2, attention: .hold(0.04, 0.64, 3.0, 3.97), subjectX: 0.28,
                          blink: .hold(0.86, 1.05, 1.67, 1.98), patches: [])
        case .snack:
            IdleAnimation(duration: SpringSnack.duration,
                          attention: IdleCurve([[0.20,0],[0.81,1],[1.36,1],[1.78,0.08],
                            [SpringSnack.landing,0.02],[SpringSnack.landing+0.46,1],
                            [SpringSnack.prelude+3.86,1],[SpringSnack.prelude+5.23,0]]),
                          subjectX: 0.79,
                          blink: IdleCurve([[1.12,0],[1.26,1],[1.35,1],[1.52,0],
                            [SpringSnack.landing+0.025,0],[SpringSnack.landing+0.105,1],
                            [SpringSnack.landing+0.235,1],[SpringSnack.landing+0.38,0]]), patches: [])
        case .pat:
            IdleAnimation(duration: SpringPatTiming.duration, attention: .hold(0, 0.49, 4.39, 5.30), subjectX: 0.8,
                          blink: .pulse(2.33, 2.48, 2.71), patches: [])
        }
    }
}

/// Play the reach and release at the pace of the half-speed close-up.
/// During contact, the cat and hand move at the original stroke speed.
enum SpringPatTiming {
    static let lastPose: Float = 5.32
    private static let strokeStart: Float = 3.2
    private static let strokeEnd: Float = 5.4
    static let duration: Float = 2 * 5.4 - (strokeEnd - strokeStart)

    static func poseTime(_ elapsed: Float) -> Float {
        // Integral of smoothstep. Blending speed over 0.6 s avoids a
        // sudden acceleration when the palm first touches or lifts off.
        func ramp(_ midpoint: Float) -> Float {
            let width: Float = 0.6
            let t = elapsed - midpoint + width * 0.5
            if t <= 0 { return 0 }
            if t >= width { return elapsed - midpoint }
            let u = t / width
            return t * u * u * (1 - 0.5 * u)
        }
        return 0.5 * (elapsed + ramp(strokeStart) - ramp(strokeEnd))
    }
}

/// Angles are measured around the joints in the original portrait, in radians.
/// Hands on a prop share that prop's transform. Foot placement is handled by SpringInteraction.
struct SpringGesture {
    let look: SpringLook
    let time: Float
    let focus: Float
    var wind: Float = 0
    var closeEyes: Float = 0
    var page: Float = 0
    var gaze: Float = 0
    private var head = Joint()
    private var body = Joint()
    private var prop = Joint()
    private var companion = Joint()
    private var reach: Float = 0
    private var reply: Float = 0
    private var accent: Float = 0
    private var crown = Joint()
    private var earLock = Joint()
    private var nape = Joint()
    var downward: Float = 0
    var interaction: SpringInteraction?
    var torsoBreath: Float = 1

    /// Inverse of a rotation followed by translation, for sampling the painted layers.
    private struct Joint {
        var pivot: UV = .zero, shift: UV = .zero
        var sine: Float = 0, oneMinusCos: Float = 0
        init(_ pivot: UV = .zero, _ angle: Float = 0, _ shift: UV = .zero) {
            self.pivot = pivot
            self.shift = shift
            sine = sin(angle)
            oneMinusCos = 1 - cos(angle)
        }
        func offset(_ p: UV) -> UV {
            let d = p - pivot - shift
            return shift + d * oneMinusCos + UV(-d.y, d.x) * sine
        }
    }

    init(look: SpringLook, age: Float, focus: Float) {
        self.look = look
        self.time = age
        self.focus = focus
        func step(_ a: Float, _ b: Float) -> Float { idleEase((age - a) / (b - a)) }
        func hold(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
            step(a, b) * (1 - step(c, d))
        }
        func pulse(_ a: Float, _ b: Float, _ c: Float) -> Float { hold(a, b, b, c) }
        switch look {
        case .reading:
            page = step(1.04, 2.20)
            gaze = 0.92 - 1.35 * step(0.72, 1.25) + 1.35 * step(1.79, 2.34) - 1.1 * step(2.53, 3.36)
            let turn = pulse(0.98, 1.56, 2.36)
            // Look down first. Keep the base of the jaw at the same point on the collar.
            downward = hold(0.02, 0.49, 3.31, 4.04)
            let nod = hold(0.28, 1.03, 2.99, 4.14)
            head = Joint([264, 606], 0.016 * nod + 0.004 * turn)
            // The cover rests against the shirt. Release the page with the thumb,
            // then catch the edge with the opposite fingers, keeping both cuffs still.
            reach = pulse(0.77, 1.16, 1.69)
            reply = pulse(1.78, 2.14, 2.64)
            torsoBreath = 1 - hold(0, 0.32, 3.8, 4.2)
            companion = Joint([238, 227], -0.034 * pulse(1.18, 1.94, 2.96), [0, 3 * turn])
            accent = pulse(1.48, 1.74, 2.16) - 0.6 * pulse(2.15, 2.43, 2.77)
        case .breeze:
            let gust = hold(0.21, 1.02, 1.31, 2.43)
            wind = gust + 0.46 * pulse(1.76, 2.35, 3.48)
            let lean = hold(0.41, 1.25, 1.53, 2.86) + 0.29 * pulse(2.38, 2.82, 3.69)
            let bag = pulse(0.54, 1.48, 2.44) - 0.32 * pulse(2.44, 2.91, 3.68)
            body = Joint([224, 865], 0.038 * lean)
            head = Joint([226, 541], 0.031 * lean - 0.028 * focus, [0, -11 * lean])
            companion = Joint([199, 193], 0.064 * wind, [6 * wind, 4 * lean])
            prop = Joint([197, 580], -0.074 * bag)
            // The loose ends turn successively, then drift just past rest.
            func flutter(_ delay: Float) -> Float {
                let t = age - delay
                let first = pulse(0.28 + delay, 1.02 + delay, 1.93 + delay)
                let second = pulse(1.60 + delay, 2.19 + delay, 3.14 + delay)
                let recoil = pulse(3.04 + delay, 3.34 + delay, 3.87 + delay)
                return 0.38 * wind + (0.66 * first + 0.57 * second) * (1 + 0.12 * sin(12.4 * t)) - 0.12 * recoil
            }
            crown = Joint([332, 228], -0.44 * flutter(0))
            earLock = Joint([352, 259], -0.36 * flutter(0.12))
            nape = Joint([94, 343], 0.36 * flutter(0.22))
            accent = flutter(0.30)
            reach = lean
            gaze = -0.92 + 1.78 * step(1.54, 2.78)
            closeEyes = hold(0.67, 0.87, 1.36, 1.64)
        case .snack:
            // Glance down after the first step and answer the meow with a nod.
            // Look away just long enough to be surprised by the leap.
            let turn = hold(0.34,0.91,1.32,1.90)
            let reply = pulse(1.04,1.28,1.58)
            reach = pulse(1.02,1.25,1.62)
            let hit = SpringSnack.landing
            // The weight arrives at the crown, then travels down through
            // the neck and torso. Keep both feet planted through the rebound.
            let nod = pulse(hit,hit+0.115,hit+0.50) - 0.18*pulse(hit+0.50,hit+0.65,hit+0.99)
            let catchWeight = pulse(hit+0.028,hit+0.185,hit+0.61)
            let rebound = pulse(hit+0.61,hit+0.76,hit+1.02)
            let bend = catchWeight - 0.16*rebound
            let look = hold(hit+0.32,hit+0.66,hit+1.34,hit+2.10)
            let brace = pulse(hit+0.07,hit+0.24,hit+0.71)
            accent = hold(hit+0.018,hit+0.12,hit+0.36,hit+0.62)
            downward = focus * (0.84 - 1.70*step(hit,hit+0.30) - 0.24*look)
            gaze = 0.97 - 1.37*step(hit,hit+0.4) + 0.25*step(hit+1.1,hit+1.91)
            body = Joint([191,637],0.219*bend,[7*turn-2*bend,4*turn+34*bend])
            let answer = 0.128*turn + 0.052*reply
            head = Joint([219,340],answer+0.171*nod-0.045*look,
                         [-4*nod,5*turn+7*reply+24*nod])
            prop = Joint([129,391],0.035*brace-0.029*rebound)
            companion = Joint([267,418],-0.085*brace+0.033*rebound)
            closeEyes = SpringSnack.lids(at:age)
        case .pat:
            // Keep both shoes still. The eyes meet first, then the cat
            // tips its face up under the resting hand and follows the stroke.
            // A quintic gives zero speed and acceleration at both ends.
            // Offset the turn and uncurl slightly from the forearm travel.
            func progress(_ start: Float, _ end: Float) -> Float {
                max(0, min(1, (age-start)/(end-start)))
            }
            func ease(_ u: Float) -> Float { u*u*u*(10 + u*(6*u-15)) }
            func sweep(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
                ease(progress(a,b)) * (1-ease(progress(c,d)))
            }
            let phase = progress(0.13,1.61) * (1-progress(3.78,5.24))
            let clearance = 4*phase*(1-phase)
            let arc = UV(24*phase-17,-40.5) * (clearance*clearance*clearance)
            let turn = sweep(0.18,1.47,3.92,5.17)
            let fingers = sweep(0.25,1.54,3.98,5.22)
            let stretch = hold(0.59,1.46,3.84,4.59)
            let rub = pulse(1.48,2.18,3.04) + 0.62*pulse(3.02,3.57,4.26)
            let touch = sweep(1.17,1.71,3.69,4.27)
            let stroke = hold(1.77,2.60,2.75,3.62) + 0.29*pulse(3.48,3.85,4.27)
            let roll = -0.062*stretch - 0.128*rub + 0.055*stroke
            companion = Joint([419,743], roll,
                              [-4*stretch - 4*rub + 2*stroke, -7*stretch - 13*rub + 3*touch])
            let nod = hold(0.03,0.69,4.41,SpringPatTiming.lastPose) + 0.33*pulse(1.63,2.24,2.95)
            interaction = SpringInteraction(look:.pat, bend:hold(0.20,1.55,3.96,5.21), lower:0,
                reach:ease(phase), press:touch, response:stroke,
                nod:nod, crownShift:companion.offset([429,616]), arc:arc, turn:turn, fingers:fingers)
            downward = focus
            reply = rub
            accent = stretch
            closeEyes = hold(1.59,1.94,3.72,4.19)
            gaze = 0.81 - 0.29*rub
        }
    }

    func displacement(at uv: UV) -> UV {
        let p = uv * look.size
        func ramp(_ a: Float, _ b: Float, _ t: Float) -> Float { idleEase((t - a) / (b - a)) }
        func mask(_ center: UV, _ radius: UV) -> Float {
            idleEase((1 - simd_length_squared((p - center) / radius)) * 1.38)
        }
        var d = UV.zero
        switch look {
        case .reading:
            d = head.offset(p) * ramp(586, 532, p.y)
            d.y += 3.4 * downward * ramp(586, 511, p.y) * ramp(261, 420, p.y)
            d += UV(4, -6) * reach * mask([430, 759], [34, 43])
            d += UV(-4, 5) * reply * mask([296, 778], [35, 37])
            d += companion.offset(p - d) * ramp(290, 186, p.y)
            d.y -= 17 * accent * mask([32, 219], [92, 87])
        case .breeze:
            d = body.offset(p) * ramp(1020, 855, p.y)
            d += head.offset(p - d) * ramp(618, 519, p.y)
            d += companion.offset(p - d) * ramp(252, 156, p.y)
            let strap = ramp(213, 375, p.x) * ramp(576, 811, p.y) * ramp(981, 898, p.y)
            d += prop.offset(p - d) * strap
            d.x += 16 * reach * mask([63, 856], [101, 213])
            let hair = p - d
            let outer = ramp(363, 459, hair.x) * ramp(505, 355, hair.y) * ramp(145, 202, hair.y)
            let upper = ramp(310, 212, hair.y)
            d += crown.offset(hair) * outer * upper
            d += earLock.offset(hair) * outer * (1 - upper)
            d += nape.offset(hair) * ramp(86, 5, hair.x) * ramp(290, 376, hair.y) * ramp(466, 399, hair.y)
            // Short wisps behind the ear catch the last of each gust.
            d += UV(-15, -8) * accent * ramp(168, 108, hair.x) * ramp(460, 519, hair.y) * ramp(562, 536, hair.y)
            d += UV(5, -3) * wind * mask([265, 314], [110, 66])
            d.y -= 18 * wind * mask([23, 221], [97, 98])
        case .snack:
            // Hinge at the hips. The feet stay fixed and the collar moves
            // with the shoulders, so the chin never pulls away from the shirt.
            d = body.offset(p)
            // Transfer only the hip translation below the cardigan. Rotating
            // the thighs with the torso creates a kink above a planted knee.
            if p.y > 640 {
                d.x = body.offset([p.x,640]).x
                d *= ramp(822,640,p.y)
            }
            let local = p-d
            d += head.offset(local) * ramp(379,304,local.y)
            d += prop.offset(local) * ramp(394,487,local.y)*ramp(217,158,local.x)*ramp(691,612,local.y)
            let sleeve = ramp(428,551,local.y)*ramp(281,316,local.x)*ramp(699,640,local.y)
            d += (companion.offset(local)+UV(-4,-6)*reach)*sleeve
        case .pat:
            // Rotate the face around the collar, taper through the chest
            // and leave the supporting foot fixed. The paws respond separately.
            d = companion.offset(p) * ramp(899,750,p.y) * ramp(492,561,p.y) * ramp(214,292,p.x)
            let nearPaw = ramp(370,311,p.x)*ramp(682,730,p.y)*ramp(811,755,p.y)
            d += UV(-5,-7)*reply*nearPaw
            d += UV(3,4)*reply*mask([504,620],[37,34])
            d += UV(6,-6)*(accent + 0.45*reply)*mask([520,763],[51,68])
            d += UV(5,-8)*(accent - 0.45*reply)*mask([461,853],[82,73])
            d += UV(-4,-10)*reply*mask([536,817],[47,51])
        }
        return d / look.size
    }
}

extension SpringGesture {
    // Draw on the unposed portrait so these details share the parent joint's motion.
    func paintDetails(in c: CGContext, rect: CGRect, original: CGContext) {
        guard closeEyes > 0 || (look == .snack && accent > 0) || (page > 0 && page < 1) else { return }
        c.saveGState()
        c.translateBy(x: rect.minX, y: rect.maxY)
        c.scaleBy(x: rect.width / CGFloat(look.size.x), y: -rect.height / CGFloat(look.size.y))
        c.setLineJoin(.round)
        c.setLineCap(.round)
        if page > 0 && page < 1 { turnPage(c) }
        if look == .snack && accent > 0 {
            let a = CGFloat(accent)
            c.saveGState()
            c.setAlpha(min(1,4*a))
            c.beginTransparencyLayer(auxiliaryInfo:nil)
            c.saveGState()
            c.translateBy(x:223,y:305)
            c.scaleBy(x:37,y:15)
            let skin = CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB)!,
                colors:[CGColor(srgbRed:1,green:0.927,blue:0.828,alpha:1),
                        CGColor(srgbRed:1,green:0.927,blue:0.828,alpha:0)] as CFArray,locations:nil)!
            c.drawRadialGradient(skin,startCenter:.zero,startRadius:0.74,endCenter:.zero,endRadius:1,options:[.drawsBeforeStartLocation])
            c.restoreGState()
            c.setFillColor(CGColor(srgbRed:0.80,green:0.45,blue:0.38,alpha:1))
            c.setStrokeColor(CGColor(srgbRed:0.33,green:0.18,blue:0.14,alpha:1))
            c.setLineWidth(2.7)
            c.addEllipse(in:CGRect(x:216-3*a,y:304-8*a,width:16+6*a,height:2+18*a))
            c.drawPath(using:.fillStroke)
            c.endTransparencyLayer()
            c.restoreGState()
        }

        if closeEyes > 0, let pixels = original.makeImage() {
            // Close each eye about its own sloping lash line, reusing the actual iris.
            func smile(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ slope: CGFloat) {
                let fraction = CGFloat(closeEyes)
                let sx = rect.width / CGFloat(look.size.x), sy = rect.height / CGFloat(look.size.y)
                let sample = CGRect(x: rect.minX + sx * x, y: rect.minY + sy * y, width: w*sx, height: h*sy).integral
                guard let eye = pixels.cropping(to: sample) else { return }
                let box = CGRect(x: (sample.minX - rect.minX)/sx, y: (sample.minY - rect.minY)/sy,
                                 width: sample.width/sx, height: sample.height/sy)
                c.saveGState()
                c.setFillColor(red: 1, green: 0.985, blue: 0.964, alpha: 1)
                c.addEllipse(in: CGRect(x: x - 2, y: y - 1, width: w + 4, height: h + 2))
                c.clip()
                c.fill(box.insetBy(dx: -3, dy: -3))
                let mid = y + h * 0.64
                if fraction < 0.98 {
                    c.saveGState()
                    c.translateBy(x: 0, y: mid)
                    c.scaleBy(x: 1, y: -(1 - 0.94 * fraction))
                    c.translateBy(x: 0, y: mid - box.maxY)
                    c.setAlpha(min(1, 4 * (1 - fraction)))
                    c.draw(eye, in: CGRect(x: box.minX, y: 0, width: box.width, height: box.height))
                    c.restoreGState()
                }
                c.setStrokeColor(red: 0.24, green: 0.145, blue: 0.10, alpha: min(1, fraction * 1.5))
                c.setLineWidth(w * 0.095)
                c.move(to: CGPoint(x: x + 4, y: mid - slope))
                c.addQuadCurve(to: CGPoint(x: x + w - 4, y: mid + slope),
                               control: CGPoint(x: x + w * 0.5, y: mid - h * (look == .pat ? 0.20 : 0.42) * fraction))
                c.strokePath()
                c.restoreGState()
            }
            switch look {
            case .reading: break
            case .breeze:
                smile(175, 125, 57, 35, 2)
                smile(278, 119, 49, 36, -5)
            case .snack:
                smile(344, 636, 43, 33, 5)
                smile(425, 647, 52, 32, 3)
            case .pat:
                smile(351, 663, 39, 30, 4)
                smile(419, 676, 47, 32, 2)
                // Let the existing cheek markings show through a warm flush.
                let wash = CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),
                    colors:[CGColor(red:0.98,green:0.49,blue:0.50,alpha:0.29*CGFloat(closeEyes)),
                            CGColor(red:0.98,green:0.51,blue:0.48,alpha:0)] as CFArray, locations:nil)!
                for spot in [CGPoint(x:363,y:697),CGPoint(x:459,y:711)] {
                    c.saveGState()
                    c.translateBy(x:spot.x,y:spot.y)
                    c.scaleBy(x:25,y:12)
                    c.drawRadialGradient(wash,startCenter:.zero,startRadius:0,endCenter:.zero,endRadius:1,options:[])
                    c.restoreGState()
                }
            }
        }
        c.restoreGState()
    }

    private func turnPage(_ c: CGContext) {
        // A sheet rotates about the spine. Only the portion above the covers
        // is visible from this angle. Its outer corner trails the inner edge.
        let u = CGFloat(page), theta = CGFloat.pi * u
        let rise = sin(theta)
        let edge = CGPoint(x: 382 + 76 * cos(theta), y: 675 - 13 * cos(theta) - 62 * rise)
        let spine = CGPoint(x: 403, y: 720)
        c.saveGState()
        c.setAlpha(min(1, rise * 7))
        c.move(to: CGPoint(x: 260, y: 530))
        c.addLine(to: CGPoint(x: 486, y: 530))
        c.addLine(to: CGPoint(x: 486, y: 660))
        c.addQuadCurve(to: spine, control: CGPoint(x: 425, y: 676))
        c.addQuadCurve(to: CGPoint(x: 264, y: 687), control: CGPoint(x: 379, y: 693))
        c.closePath()
        c.clip()
        let paper = CGMutablePath()
        paper.move(to: spine)
        paper.addCurve(to: edge, control1: CGPoint(x: 408 + 13 * cos(theta), y: 695 - 24 * rise),
                       control2: CGPoint(x: edge.x + 11 * rise, y: edge.y + 3 * rise))
        paper.addQuadCurve(to: CGPoint(x: edge.x - 47, y: edge.y + 169),
                           control: CGPoint(x: edge.x - 40 - 4 * rise, y: edge.y + 81))
        paper.addLine(to: CGPoint(x: 372, y: 823))
        paper.closeSubpath()
        c.saveGState()
        c.addPath(paper)
        c.clip()
        let colors = [CGColor(red: 1, green: 0.99, blue: 0.91, alpha: 1),
                      CGColor(red: 0.96, green: 0.89, blue: 0.76, alpha: 1),
                      CGColor(red: 0.78, green: 0.66, blue: 0.5, alpha: 1)]
        c.drawLinearGradient(CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray,
                                        locations: [0, 0.56, 1])!,
                             start: edge, end: spine, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        c.restoreGState()
        c.addPath(paper)
        c.setLineWidth(3.3)
        c.setStrokeColor(red: 0.33, green: 0.23, blue: 0.15, alpha: 1)
        c.strokePath()
        c.restoreGState()
    }

    // A short flight through the foreground, with foreshortening as petals roll.
    func petals(in c: CGContext, rect: CGRect) {
        guard look == .breeze else { return }
        let paths: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (0.12, 224, -92, 0.89), (0.38, 681, -109, 0.70), (0.55, 574, -248, 1.07),
            (0.83, 1032, -143, 0.77), (1.12, 245, 85, 0.66), (1.56, 807, -272, 0.96),
            (1.94, 421, 224, 0.76)
        ]
        c.saveGState()
        c.translateBy(x: rect.minX, y: rect.minY)
        let scale = rect.height / CGFloat(look.size.y)
        c.scaleBy(x: scale, y: scale)
        for (i, path) in paths.enumerated() {
            let (delay, height, rise, size) = path
            let u = (CGFloat(time) - delay) / (1.48 + 0.21 * CGFloat(i % 3))
            guard u > 0 && u < 1 else { continue }
            let roll = CGFloat(i) + u * 7
            c.saveGState()
            c.setAlpha(min(1, min(u, 1-u) * 6) * 0.94)
            c.translateBy(x: -290 + 1080 * u, y: height + rise*u + 79 * sin(roll))
            c.rotate(by: roll + 0.47 * cos(roll))
            c.scaleBy(x: size * (0.18 + 0.82 * abs(sin(roll))), y: size)
            c.move(to: CGPoint(x: 0, y: 28))
            c.addCurve(to: CGPoint(x: -5, y: -27), control1: CGPoint(x: -13, y: 18), control2: CGPoint(x: -27, y: -6))
            c.addLine(to: CGPoint(x: 1, y: -18))
            c.addLine(to: CGPoint(x: 8, y: -27))
            c.addCurve(to: CGPoint(x: 0, y: 28), control1: CGPoint(x: 23, y: -11), control2: CGPoint(x: 17, y: 17))
            c.setFillColor(red: 1, green: 0.87, blue: 0.87, alpha: 1)
            c.setStrokeColor(red: 0.76, green: 0.46, blue: 0.48, alpha: 1)
            c.setLineWidth(2.6)
            c.drawPath(using: .fillStroke)
            c.restoreGState()
        }
        c.restoreGState()
    }
}
