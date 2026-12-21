import AppKit
import simd

/// Joint positions and the occlusion order of the two standing spring portraits.
/// All measurements use the unscaled, top-left-origin coordinates of each drawing.
struct SpringInteraction {
    let look: SpringLook
    private var patting: Bool { look == .pat }
    let bend, lower, reach, press, response: Float

    var nod: Float = 0
    var crownShift: UV = .zero
    var arc: UV = .zero
    var turn: Float = 0
    var fingers: Float = 0
    var active: Bool { bend > 0 || lower > 0 || reach > 0 || nod > 0 }

    // Use the very same hand and cuff at rest and in motion. Cache this
    // once per portrait size so idle frames only need the normal mesh pass.
    static func preparePatRest(in layer: CGContext, source: CGContext, rect: CGRect) {
        let rest = SpringInteraction(look:.pat, bend:0, lower:0, reach:0, press:0, response:0)
        let portrait = source.makeImage()!
        let bytes = source.bytesPerRow * source.height
        memcpy(layer.data!,source.data!,bytes)
        rest.isolateCat(in:layer,rect:rect)
        let cat = layer.makeImage()!
        rest.draw(in:layer,rect:rect,original:portrait,cat:cat)
    }

    /// The cat and the dangling fingertips share a contour in the original drawing.
    /// Remove the person from the input to the cat's motion field before posing either.
    @discardableResult
    func isolateCat(in surface: CGContext, rect: CGRect) -> CGPoint {
        let size = look.size
        let edge: [CGPoint] = patting ? [
            .init(x: 361,y: 630), .init(x: 365,y: 615), .init(x: 374,y: 601),
            .init(x: 382,y: 595), .init(x: 388,y: 598), .init(x: 403,y: 610),
            .init(x: 445,y: 534), .init(x: 600,y: 534), .init(x: 600,y: 955),
            .init(x: 310,y: 955), .init(x: 310,y: 672), .init(x: 351,y: 649)
        ] : [
            .init(x: 322,y: 657), .init(x: 328,y: 634), .init(x: 336,y: 620),
            .init(x: 345,y: 607), .init(x: 342,y: 520), .init(x: 600,y: 520),
            .init(x: 600,y: 955), .init(x: 285,y: 955), .init(x: 285,y: 662)
        ]
        surface.saveGState()
        surface.translateBy(x: rect.minX, y: rect.maxY)
        surface.scaleBy(x: rect.width / CGFloat(size.x), y: -rect.height / CGFloat(size.y))
        let bounds = surface.boundingBoxOfClipPath
        surface.addRect(bounds)
        surface.addLines(between: edge)
        surface.closePath()
        surface.clip(using: .evenOdd)
        surface.clear(bounds)
        surface.restoreGState()
        // Return the top-left bound of the mask in bitmap coordinates.
        let left = edge.map(\.x).min() ?? 0
        let top = edge.map(\.y).min() ?? 0
        return CGPoint(x: rect.minX + left * rect.width / CGFloat(size.x),
                       y: rect.minY + top * rect.height / CGFloat(size.y))
    }

    @discardableResult
    func draw(in surface: CGContext, rect: CGRect, original: CGImage, cat: CGImage,
              eyes: CGPoint = .zero, attention: Float = 0) -> CGPoint {
        let size = look.size
        let sx = rect.width / CGFloat(size.x), sy = rect.height / CGFloat(size.y)
        let plate = CGRect(x: -rect.minX / sx, y: -rect.minY / sy,
                           width: CGFloat(surface.width) / sx, height: CGFloat(surface.height) / sy)
        surface.clear(CGRect(x: 0, y: 0, width: surface.width, height: surface.height))
        surface.saveGState()
        surface.translateBy(x: rect.minX, y: rect.maxY)
        surface.scaleBy(x: sx, y: -sy)
        surface.setAllowsAntialiasing(true)
        surface.setShouldAntialias(true)
        surface.setLineCap(.round)
        surface.setLineJoin(.round)
        surface.interpolationQuality = .high
        let painter = Painter(g: surface, portrait: original, plate: plate, patting: patting,
                              bend: Double(bend), lower: Double(lower), reach: Double(reach),
                              press: Double(press), response: Double(response), nod: Double(nod),
                              crownShift: SIMD2<Double>(crownShift), attention: Double(attention),
                              arc: SIMD2<Double>(arc), turn: Double(turn), fingers: Double(fingers))
        painter.scene(cat)
        surface.restoreGState()
        let eye = CGPoint(x:eyes.x*Double(size.x), y:eyes.y*Double(size.y))
        let projected = eye.applying(painter.headTransform)
        return CGPoint(x:projected.x/Double(size.x), y:projected.y/Double(size.y))
    }

    private struct Painter {
        typealias P = SIMD2<Double>
        let g: CGContext
        let portrait: CGImage
        let plate: CGRect
        let patting: Bool
        let bend, lower, reach, press, response: Double
        let nod: Double
        let crownShift: P
        let attention: Double
        let arc: P
        let turn, fingers: Double

        func color(_ value: Int, _ opacity: Double = 1) -> CGColor {
            CGColor(red: Double(value >> 16)/255, green: Double(value >> 8 & 255)/255,
                    blue: Double(value & 255)/255, alpha: opacity)
        }
        func point(_ p: P) -> CGPoint { CGPoint(x: p.x, y: p.y) }
        func saved(_ block: () -> Void) {
            g.saveGState()
            block()
            g.restoreGState()
        }
        func image(_ pixels: CGImage) {
            saved {
                g.scaleBy(x: 1, y: -1)
                g.draw(pixels, in: CGRect(x: plate.minX, y: -plate.maxY, width: plate.width, height: plate.height))
            }
        }
        func patch(_ xy: [Double]) {
            saved {
                g.move(to: CGPoint(x: xy[0], y: xy[1]))
                for i in stride(from: 2, to: xy.count, by: 2) {
                    g.addLine(to: CGPoint(x: xy[i], y: xy[i+1]))
                }
                g.closePath()
                g.clip()
                image(portrait)
            }
        }
        func stroke(_ path: CGPath, _ rgb: Int, _ width: Double) {
            g.addPath(path)
            g.setLineWidth(width)
            g.setStrokeColor(color(rgb))
            g.strokePath()
        }
        func fold(_ a: P, _ b: P, _ c: P, _ rgb: Int, _ alpha: Double) {
            g.move(to: point(a))
            g.addQuadCurve(to: point(c), control: point(b))
            g.addLine(to: point(b))
            g.setFillColor(color(rgb,alpha))
            g.fillPath()
        }
        func fill(_ path: CGPath, _ from: P, _ to: P, _ colors: [Int]) {
            saved {
                g.addPath(path)
                g.clip()
                let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                          colors: colors.map { color($0) } as CFArray, locations: nil)!
                g.drawLinearGradient(gradient, start: point(from), end: point(to),
                                     options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
        }
        var origin: P { patting ? P(214,605) : P(184,624) }
        var angle: Double {
            if patting { return 0.374*bend + 0.020*press + 0.014*response }
            return 0.305*bend + 0.028*press + 0.012*response + 0.32*attention
        }
        var pelvis: P {
            if patting { return origin }
            return origin + P(-14*lower, 14*lower + 4*press)
        }
        var projection: P {
            patting ? P(1-0.055*bend, 1) : P(1,1)
        }
        func world(_ p: P) -> P {
            let d = (p-origin)*projection
            return pelvis + P(d.x*cos(angle) - d.y*sin(angle), d.x*sin(angle) + d.y*cos(angle))
        }
        func torsoSpace(_ block: () -> Void) {
            saved {
                g.translateBy(x:pelvis.x,y:pelvis.y)
                g.rotate(by:angle)
                g.scaleBy(x:projection.x,y:projection.y)
                g.translateBy(x:-origin.x,y:-origin.y)
                block()
            }
        }

        // Share a single transform with pointer tracking, including when the
        // head is moving forward over the cat.
        var headTransform: CGAffineTransform {
            if !patting {
                return CGAffineTransform(translationX:pelvis.x,y:pelvis.y)
                    .rotated(by:angle).translatedBy(x:-origin.x,y:-origin.y)
            }
            let neck = world(P(216,308))
            let pitch = angle + 0.137*nod - 0.054*bend + attention
            return CGAffineTransform(translationX:neck.x,y:neck.y)
                .rotated(by:pitch)
                .scaledBy(x:1-0.035*bend, y:1)
                .translatedBy(x:-216,y:-308)
        }

        func scene(_ cat: CGImage) {
            if patting {
                // Keep both shoes, knees and trouser folds at their original
                // coordinates. Only the shirt swings across the waistband.
                torsoSpace {
                    g.translateBy(x:310,y:546)
                    g.rotate(by:-0.62*angle)
                    g.translateBy(x:-310,y:-546)
                    // The part against the coat is hidden in the resting art.
                    // Complete it behind the strap as the satchel swings clear.
                    let inside = CGMutablePath()
                    inside.move(to:point(P(267,526)))
                    inside.addLine(to:point(P(318,539)))
                    inside.addLine(to:point(P(324,654)))
                    inside.addQuadCurve(to:point(P(268,644)),control:point(P(289,664)))
                    inside.closeSubpath()
                    fill(inside,P(275,583),P(313,589),[0x927b69,0xb9a08b,0xc7af97])
                    stroke(inside,0x503a30,3.1)
                    patch([301,527, 330,533, 347,585, 347,649, 339,658, 297,664,
                           297,620, 310,610, 309,585, 311,558])
                }
                let waist = CGMutablePath()
                waist.move(to:point(P(131,641)))
                waist.addQuadCurve(to:point(P(129,566)),control:point(P(122,599)))
                waist.addLine(to:point(P(274,565)))
                waist.addLine(to:point(P(296,618)))
                waist.addLine(to:point(P(293,643)))
                waist.addLine(to:point(P(278,671)))
                waist.addLine(to:point(P(151,665)))
                waist.closeSubpath()
                fill(waist,P(132,604),P(274,633),[0xb7a79c,0xd7cabe,0xe7ded4])
                stroke(waist,0x51392c,3)
                patch([127,629, 165,636, 182,636, 198,633, 202,615, 231,620, 240,597, 249,619,
                       276,608, 278,628, 294,625, 294,735, 246,805, 258,873, 289,930, 114,931])
            } else {
                // The hem moves across the waistband when leaning forward.
                g.setFillColor(color(0x928675))
                g.fillEllipse(in: CGRect(x: 104, y: 575, width: 176, height: 90))
                patch([98,640, 178,649, 181,630, 211,633, 218,602, 228,632, 262,624,
                       268,644, 282,643, 286,942, 86,942])
            }
            sleeve()
            torsoSpace {
                if patting {
                    let edge = CGMutablePath()
                    edge.move(to: CGPoint(x: 249, y: 322))
                    edge.addQuadCurve(to: CGPoint(x: 296, y: 362), control: CGPoint(x: 289, y: 339))
                    g.addPath(edge)
                    g.addLine(to: CGPoint(x: 253, y: 388))
                    g.setFillColor(color(0xc5daa9))
                    g.fillPath()
                    stroke(edge, 0x4c392e, 3)
                    patch([0,300, 150,300, 178,288, 247,302, 254,320, 266,341, 284,376, 293,405, 300,473, 312,531,
                           324,548, 309,560, 312,595, 310,611, 296,620, 278,625, 277,606,
                           248,617, 241,588, 232,618, 199,612, 196,632, 181,632,
                           164,634, 130,627, 114,639, 21,617, 0,610])
                } else {
                    patch([0,0, 423,0, 423,332, 261,353, 270,380, 277,419, 285,488, 298,555,
                           305,594, 298,639, 265,650, 261,623, 227,634, 219,597,
                           211,635, 179,632, 174,655, 141,654, 98,645, 85,642, 84,705, 0,705])
                }
            }
            if patting {
                // Separate head and shoulder turns share the collar pivot.
                saved {
                    g.concatenate(headTransform)
                    patch([0,0, 429,0, 429,325, 257,321, 235,319, 195,312, 165,301, 128,307, 0,315])
                }
            }
            // Change depth only in clear air. A cropped finger must never
            // emerge from the ear and no translucent copy is needed.
            let aboveEar = reach >= (patting ? 0.50 : 0.24)
            if !aboveEar { openHand() }
            image(cat)
            if aboveEar { openHand() }
            guard !patting else { return }
            let join = Double(idleEase(Float(lower/0.025)))
            if join < 1 {
                saved {
                    g.setAlpha(1 - join)
                    g.clip(to: CGRect(x: 229, y: 320, width: 188, height: 340))
                    image(portrait)
                }
            }
        }

        var wristOrigin: P { patting ? P(366, 573) : P(321, 595) }
        var wrist: P {
            let t = reach
            if patting {
                // A low clearance arc passes over the ear with lateral
                // velocity at the apex. The forearm follows the moving crown.
                let travel = P(31,20)*t + arc
                let contact = P(0,15)*press + P(21,1)*response
                return wristOrigin + travel + contact + crownShift*t
            }
            // Retract the hand beside the coat, clear the ear, then extend
            // gently over the crown. Both the forward and return arcs stay
            // entirely outside the cat until the soft contact at the end.
            let u = 1-t
            let lift = wristOrigin*(u*u*u) + P(303,492)*(3*u*u*t)
            let over = P(342,446)*(3*u*t*t) + P(398,553)*(t*t*t)
            // Follow the same point on the crown as it moves under the hand.
            // The wrist rolls forward once, without bouncing off between pats.
            let follow = Double(idleEase(Float((t-0.76)/0.24)))
            return lift + over + crownShift*follow + P(0,9)*press + P(13,2)*response
        }

        private var handPitch: Double {
            if patting { return 1.08 - 0.78*turn - 0.21*press + 0.08*response }
            let unfurl = Double(idleEase(Float((reach-0.12)/0.65)))
            return 1.40 - 1.21*unfurl - 0.16*sin(.pi*reach) - 0.108*press + 0.055*response
        }

        var raisedElbow: P {
            let shoulder = world(P(252,391))
            let fold = sin(.pi*reach)
            return shoulder + P(26-39*reach-10*fold, 105-13*reach-21*fold)
        }

        var cuffAngle: Double {
            if patting {
                let v = wrist - leftElbow
                return 0.40*atan2(-v.x,v.y) + 0.60*(handPitch - .pi/2)
            }
            let v = wrist - raisedElbow
            return 0.58*atan2(-v.x,v.y) + 0.42*(handPitch - .pi/2)
        }

        // Local +x runs along the back of the hand. The thumb is on the
        // near side, the four finger pads settle in succession on the fur.
        func openHand() {
            saved {
                g.translateBy(x: wrist.x, y: wrist.y)
                // Clip the base of the wrist to the curved knit edge, so
                // the sleeve wraps over it at every angle of the hand.
                g.rotate(by: cuffAngle)
                g.move(to: CGPoint(x:-21,y:3))
                g.addQuadCurve(to: CGPoint(x:21,y:3), control: CGPoint(x:0,y:8))
                g.addLine(to: CGPoint(x:90,y:90))
                g.addLine(to: CGPoint(x:-90,y:90))
                g.closePath()
                g.clip()
                g.rotate(by: handPitch - cuffAngle)
                let extend = patting ? fingers : Double(idleEase(Float((reach-0.13)/0.56)))
                let curl = 1-extend + (patting ? 0.17*press : 0)
                let settle = patting ? 0.68*press : press
                let spread = patting ? 0.38*extend : extend
                let relax = 2.7*curl + (patting ? 0.1 : 1.8)*press
                // Extend the fingers from the knuckles. The wrist itself
                // stays seated in the cuff throughout the reach.
                func pad(_ x: Double, _ y: Double) -> P {
                    let length = min(1, max(0, (x-13)/38))
                    return P(x + 8*length*spread, y + length*length*settle*3)
                }
                let palm = CGMutablePath()
                func q(_ x: Double, _ y: Double, _ u: Double, _ v: Double) {
                    palm.addQuadCurve(to:point(pad(u,v)),control:point(pad(x,y)))
                }
                palm.move(to: CGPoint(x:-9,y:-12))
                q(4,-12,15,-15)
                q(25,-17,32,-13)
                q(41-2*curl,-10,49-6*curl,-5+relax)
                q(55-7*curl,1+relax,52-8*curl,5+relax)
                q(51-7*curl,7+relax,48-7*curl,6+relax)
                q(49-6*curl,13+relax,43-6*curl,12+relax)
                q(42-6*curl,18+relax,36-6*curl,16+relax)
                q(32-5*curl,20+relax,27-4*curl,16+relax)
                q(18,14,11,12)
                q(5,11,-10,12)
                palm.closeSubpath()
                if settle > 0 {
                    saved {
                        g.translateBy(x:1,y:2.8*settle)
                        g.addPath(palm)
                        g.setFillColor(color(0x86583c, 0.23*settle))
                        g.fillPath()
                    }
                }
                fill(palm,P(18,14),P(26,-14),[0xe8aa8c,0xfad7b9,0xffead2])
                stroke(palm,0x57342a,2.7)
                func crease(_ a:P,_ b:P,_ c:P,_ width:Double) {
                    let p = CGMutablePath()
                    p.move(to:point(pad(a.x,a.y)))
                    p.addQuadCurve(to:point(pad(c.x,c.y)),control:point(pad(b.x,b.y)))
                    stroke(p,0x764236,width)
                }
                crease(P(48-7*curl,6+relax),P(44-6*curl,1+relax),P(37-5*curl,-1+relax),2.2)
                crease(P(43-6*curl,12+relax),P(39-5*curl,7+relax),P(33-5*curl,6+relax),2)
                crease(P(36-6*curl,16+relax),P(34-6*curl,12+relax),P(29-5*curl,11+relax),1.8)
                let thumb = CGMutablePath()
                thumb.move(to:point(P(3,10)))
                thumb.addCurve(to:point(P(31-4*curl+3*spread,13+relax+3*settle)),control1:point(P(14,9+4*settle)),
                               control2:point(P(19,23+relax+4*settle)))
                thumb.addQuadCurve(to:point(P(26,6)),control:point(P(34-4*curl+4*spread,9+relax+3*settle)))
                thumb.addQuadCurve(to:point(P(17,1)),control:point(P(21,5)))
                g.addPath(thumb)
                g.setFillColor(color(0xfad7b8))
                g.fillPath()
                stroke(thumb,0x714034,2.1)
            }
        }

        private func knitCuff(_ n: P, _ end: P) {
            let axis = P(-n.y,n.x)
            let top = end - axis*22
            let band = CGMutablePath()
            band.move(to:point(top-n*23))
            band.addQuadCurve(to:point(top+n*23),control:point(top+axis*4))
            band.addLine(to:point(end+n*21))
            band.addQuadCurve(to:point(end-n*21),control:point(end+axis*5))
            band.closeSubpath()
            let shades = patting ? [0x91aa7d,0xb4cc98,0xc7dca9] : [0x909d78,0xb5be95,0xc6cda2]
            fill(band,top-n*19,top+n*23,shades)
            stroke(band,0x503a2c,3.0)
            for x in [-14.0,-5.0,5.0,14.0] {
                let line = CGMutablePath()
                line.move(to:point(top+n*x+axis*5))
                line.addLine(to:point(end+n*(x*0.94)-axis*3))
                stroke(line,0x707855,1.45)
            }
        }

        var leftElbow: P {
            let shoulder = world(P(266,366))
            let axis = wrist - shoulder
            let span = max(1, simd_length(axis))
            let normal = P(-axis.y,axis.x)/span
            let depth = sqrt(max(0, 115*115 - 0.25*span*span))
            return (wrist+shoulder)/2 + normal*(depth*reach*0.70+5)
        }

        func sleeve() {
            let shoulder = world(patting ? P(266,366) : P(252,391))
            let cuff = wrist
            let elbow = patting ? leftElbow : raisedElbow
            let u = simd_normalize(elbow - shoulder), v = simd_normalize(cuff - elbow)
            let x = P(u.y,-u.x), z = P(v.y,-v.x)
            let theta = cuffAngle
            let n = P(cos(theta),sin(theta)), end = cuff + P(-n.y,n.x)*2
            let outer = shoulder + x * 30
            let inner = elbow + (x + z) * (26 / max(0.75, 1 + simd_dot(x,z)))
            let path = CGMutablePath()
            func q(_ p:P, _ c:P) { path.addQuadCurve(to:point(p), control:point(c)) }
            path.move(to:point(outer))
            q(inner - u*10, (outer + inner)*0.5 + x*3)
            q(inner + v*10, inner - x*3)
            q(end + n*20, (inner + end + n*20)*0.5 + z*5)
            path.addLine(to:point(end - n*21))
            q(elbow - z*29 + v*9, (elbow + cuff)*0.5 - z*30)
            q(elbow - x*29 - u*9, elbow - (x + z)*22)
            q(shoulder - x*30, (elbow + shoulder)*0.5 - x*34)
            q(outer, shoulder - u*56)
            path.closeSubpath()
            let dark = patting ? 0x91a77d : 0x89946d
            let light = patting ? 0xc5daa9 : 0xc1c9a3
            fill(path, elbow - z*27, elbow + z*21, [dark,light,light])
            stroke(path, 0x4c392e, 3.4)
            saved {
                g.addPath(path)
                g.clip()
                fold(inner-u*23, elbow-z*6, inner+v*12, 0x475333, 0.40)
                fold(elbow-z*23, elbow-z*15, elbow+v*27, 0x75875d, 0.52)
            }
            knitCuff(n, end)
        }
    }
}
