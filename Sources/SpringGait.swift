import AppKit

// The walk strips contain several drawings with the same rear foot raised.
// Animate the painted thigh, shin and shoe separately so each foot can bear
// weight, including the short first and last steps of a three-second walk.
struct SpringGait {
    struct Foot {
        let x: Double
        let lift: Double
        let tilt: Double
    }
    struct Step {
        let near: Foot
        let far: Foot
        let bob: Double
    }

    private let leg: CGImage
    private let farLeg: CGImage
    private static let bounds = CGRect(x:148,y:488,width:94,height:226)
    init(_ art: SpringAtlas) {
        let source = art[SpriteFrame(.jumpUp,0)].pixels
        let cut = CGMutablePath()
        let points: [CGPoint] = [
            .init(x:159,y:508),.init(x:228,y:507),.init(x:225,y:514),.init(x:217,y:569),
            .init(x:213,y:600),.init(x:211,y:634),.init(x:214,y:646),.init(x:212,y:655),
            .init(x:215,y:671),.init(x:231,y:686),.init(x:231,y:701),.init(x:215,y:709),
            .init(x:163,y:707),.init(x:159,y:677),.init(x:154,y:566)]
        cut.addLines(between:points)
        cut.closeSubpath()
        let ctx = SpringAtlas.surface()
        ctx.translateBy(x:0,y:744)
        ctx.scaleBy(x:1,y:-1)
        ctx.addPath(cut)
        ctx.clip()
        ctx.translateBy(x:0,y:744)
        ctx.scaleBy(x:1,y:-1)
        ctx.draw(source,in:SpringAtlas.cell)
        let pixels = ctx.data!.assumingMemoryBound(to:UInt8.self)
        for y in 631..<655 {
            let alpha = SpritePlay.ease(Double(y-631)/24)
            for x in 158...229 {
                let i = 4*(y*SpringAtlas.width+x)
                for j in i...i+3 { pixels[j] = UInt8(Double(pixels[j])*alpha) }
            }
        }
        leg = ctx.makeImage()!.cropping(to:Self.bounds)!
        ctx.setBlendMode(.sourceAtop)
        ctx.setFillColor(red:0.25,green:0.17,blue:0.14,alpha:0.13)
        ctx.fill(SpringAtlas.cell)
        farLeg = ctx.makeImage()!.cropping(to:Self.bounds)!
    }

    func stride(_ play: SpritePlay,zoom: Double) -> Step {
        let natural = SpritePlay.walkSpeed*SpritePlay.strideTime/2
        let phase = play.walked/natural
        let span = min(82,natural*744/(203*zoom*play.screenScale))
        let finish = play.duration.isFinite
            ? (play.duration-SpritePlay.rampTime)*SpritePlay.walkSpeed/natural : Double.infinity
        let strength = play.speed/SpritePlay.walkSpeed
        if play.phase != .walking { return Step(near:Foot(x:191,lift:0,tilt:0),far:Foot(x:234,lift:0,tilt:0),bob:0) }
        // The support foot stays fixed in world space. The other shoe moves
        // between two footprints and rolls from toe-off to heel contact.
        let number = min(finish.isFinite ? 5 : Int.max,Int(phase+0.4))
        let start = max(0,Double(number)-0.4)
        let end = min(finish,Double(number)+0.6)
        let u = min(1,max(0,(phase-start)/(end-start)))
        func footprint(_ step: Int, _ near: Bool) -> Double {
            let neutral = near ? 191.0 : 234.0
            if step < 0 { return neutral }
            if finish.isFinite && step >= 4 { return finish*span+neutral }
            return (near ? 202 : 220) + (Double(step)+1.1)*span
        }
        func foot(_ near: Bool) -> Foot {
            let swing = near == (number%2 == 0)
            let a = footprint(number-(swing ? 2 : 1),near)
            let b = swing ? footprint(number,near) : a
            let stride = a + (b-a)*SpritePlay.ease(u) - phase*span
            let lift = swing ? pow(sin(.pi*u),2)*min(1,(end-start)*1.55) : 0
            let angle = swing ? sin(2 * .pi*u)*sin(.pi*u)*0.32 : 0
            let home = near ? 191.0 : 234.0
            let settling = play.elapsed > SpritePlay.rampTime && (!finish.isFinite || play.elapsed < play.duration-SpritePlay.rampTime)
            let weight = settling ? strength : 1
            return Foot(x:home+(stride-home)*weight,lift:lift*18*weight,tilt:angle*weight)
        }
        return Step(near:foot(true),far:foot(false),bob:strength*(1.8-5.5*pow(sin(.pi*u),2)))
    }

    func drawLegs(_ step: Step,in ctx: CGContext) {
        let rect = Self.bounds
        func draw(_ foot: Foot, near: Bool) {
            let hip = CGPoint(x:near ? 192 : 235,y:517+step.bob)
            let ankle = CGPoint(x:foot.x,y:(near ? 666 : 662)-foot.lift)
            let dx = ankle.x-hip.x,dy = ankle.y-hip.y
            let length = max(1,hypot(dx,dy))
            // A two-link knee bends forwards. At full extension a soft
            // limit keeps the joint from popping at heel strike.
            let extra = (near ? 150.0 : 146.0)-length
            let bend = min(29,sqrt(64*0.5*(extra+hypot(extra,1.1))))
            let knee = CGPoint(x:(hip.x+ankle.x)/2+dy*bend/length,
                               y:(hip.y+ankle.y)/2-dx*bend/length)
            let image = near ? leg : farLeg
            let width = near ? 23.0 : 22.0
            func pt(_ a: CGPoint,_ x: Double,_ y: Double) -> CGPoint { CGPoint(x:a.x+x,y:a.y+y) }
            // A continuous trouser contour spans the two bones. The cuff
            // and shoe retain the original linework and rotate as one piece.
            let cloth = CGMutablePath()
            let cuff = pt(ankle,11*sin(foot.tilt),-11)
            let back = pt(knee,-width,0)
            let front = pt(knee,width,0)
            cloth.move(to:pt(hip,-width-5,-31))
            cloth.addCurve(to:pt(back,0,-5),control1:pt(hip,-width-3,2),control2:pt(back,0,-11))
            cloth.addQuadCurve(to:pt(back,0,5),control:pt(back,-3,0))
            cloth.addCurve(to:pt(cuff,-21,4),control1:pt(back,1,11),control2:pt(cuff,-23,-9))
            cloth.addLine(to:pt(cuff,21,4))
            cloth.addCurve(to:pt(front,-1,8),control1:pt(cuff,20,-12),control2:pt(front,-2,14))
            cloth.addQuadCurve(to:pt(front,-1,-9),control:pt(front,3,0))
            cloth.addCurve(to:pt(hip,width+4,-31),control1:pt(front,-3,-16),control2:pt(hip,width+2,2))
            ctx.saveGState()
            ctx.addPath(cloth)
            ctx.clip()
            let tint = near ? 1.0 : 0.923
            func color(_ r:Double,_ g:Double,_ b:Double) -> CGColor {
                CGColor(red:r*tint,green:g*tint,blue:b*tint,alpha:1)
            }
            let colors = [color(0.85,0.76,0.71),color(0.94,0.88,0.84),color(0.94,0.90,0.86),
                          color(0.93,0.87,0.82),color(0.85,0.77,0.72)]
            let gradient = CGGradient(colorsSpace:SpringAtlas.space,colors:colors as CFArray,
                                      locations:[0,0.22,0.58,0.88,1])!
            ctx.drawLinearGradient(gradient,start:pt(hip,0,-16),end:pt(hip,0,150),
                                   options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
            ctx.setFillColor(red:0.40,green:0.24,blue:0.20,alpha:0.15)
            ctx.move(to:pt(hip,-width-5,-21))
            ctx.addLine(to:pt(hip,width+8,-23))
            ctx.addLine(to:pt(hip,8,5))
            ctx.addLine(to:pt(hip,17,-2))
            ctx.addLine(to:pt(hip,-width+9,14))
            ctx.fillPath()
            ctx.setFillColor(red:1,green:0.96,blue:0.91,alpha:0.43)
            ctx.move(to:pt(hip,-width+9,14))
            ctx.addLine(to:pt(hip,-width+13,9))
            ctx.addLine(to:pt(back,13,-7))
            ctx.addLine(to:pt(back,9,-4))
            ctx.fillPath()
            ctx.setFillColor(red:0.40,green:0.24,blue:0.20,alpha:0.17)
            ctx.move(to:pt(hip,-width-5,0))
            ctx.addLine(to:pt(hip,-width+7,0))
            ctx.addQuadCurve(to:pt(back,8,0),control:pt(hip,-width+2,19))
            ctx.addLine(to:pt(back,21,-5))
            ctx.addLine(to:pt(back,5,6))
            ctx.addLine(to:pt(cuff,-15,1))
            ctx.addLine(to:pt(cuff,-33,2))
            ctx.addLine(to:pt(back,-12,0))
            ctx.fillPath()
            ctx.restoreGState()
            ctx.setLineWidth(2.65)
            ctx.setStrokeColor(red:0.205,green:0.123,blue:0.095,alpha:1)
            ctx.addPath(cloth)
            ctx.strokePath()
            ctx.saveGState()
            ctx.translateBy(x:ankle.x,y:ankle.y)
            ctx.rotate(by:foot.tilt)
            ctx.scaleBy(x:near ? 1 : 0.96,y:1)
            ctx.translateBy(x:-191,y:-666)
            ctx.clip(to:CGRect(x:rect.minX,y:638,width:rect.width,height:76))
            ctx.translateBy(x:0,y:rect.minY+rect.maxY)
            ctx.scaleBy(x:1,y:-1)
            ctx.draw(image,in:rect)
            ctx.restoreGState()
        }
        draw(step.far,near:false)
        draw(step.near,near:true)
    }
}
