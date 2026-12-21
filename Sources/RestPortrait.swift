import AppKit
import simd

final class RestPortrait {
    typealias V=RestPoint
    typealias Pixel=SIMD4<UInt8>
    private final class Art {
        let c:CGContext
        let p:UnsafeMutablePointer<Pixel>
        let anchor:V
        let marks:[V]
        init?(_ folder:URL,_ frame:Int,_ mid:Double,_ chin:Double,_ landmarks:[V],_ cut:[V]) {
            guard let src=CGImageSourceCreateWithURL(folder.appendingPathComponent("Gait/\(frame).png") as CFURL,nil),
                  let image=CGImageSourceCreateImageAtIndex(src,0,nil),
                  let bitmap=RestPortrait.canvas(450,580) else {return nil}
            c=bitmap;p=bitmap.data!.assumingMemoryBound(to:Pixel.self)
            anchor=V(mid,chin)
            marks=landmarks.map{$0-V(mid,chin)}
            let mask=CGMutablePath()
            mask.move(to:CGPoint(x:0,y:165));mask.addLine(to:CGPoint(x:195,y:165))
            for v in cut {mask.line(v)}
            mask.addLine(to:CGPoint(x:0,y:cut.last!.y));mask.closeSubpath()
            c.saveGState()
            c.translateBy(x:0,y:580);c.scaleBy(x:1,y:-1)
            c.addPath(mask);c.clip()
            c.translateBy(x:0,y:580);c.scaleBy(x:1,y:-1)
            c.draw(image,in:CGRect(x:0,y:0,width:450,height:580));c.restoreGState()
        }
        @inline(__always) func sample(_ r:V)->SIMD4<Float> {
            let v=r+anchor
            guard v.x>1,v.x<196,v.y>160,v.y<340 else{return .zero}
            let x=Int(v.x),y=Int(v.y),k=y*450+x
            let u=Float(v.x-Double(x)),t=Float(v.y-Double(y))
            let a=SIMD4<Float>(p[k])*(1-u)+SIMD4<Float>(p[k+1])*u
            let b=SIMD4<Float>(p[k+450])*(1-u)+SIMD4<Float>(p[k+451])*u
            return a*(1-t)+b*t
        }
    }
    private static func canvas(_ w:Int,_ h:Int)->CGContext? {
        CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:RestPaint.space,
                  bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)
    }
    private let keys:[Art]
    private let opened=canvas(190,164)!
    private let eyelids=canvas(190,164)!
    private let plate=canvas(190,164)!
    private var cache=[Int:CGImage]()
    private let values=[0.0,0.28,0.47,0.62,0.80,1.0]
    init?(_ folder:URL) {
        // Registration of the two eyes, fringe pin, part, crown, ears, lips
        // and chin in six distinct drawings of the supplied head turn.
        let a=[
            Art(folder,190,92,326,[V(61,285),V(98,286),V(48,243),V(77,246),V(85,197),V(33,272),V(159,270),V(81,314),V(80,325),V(132,305)],
                [V(189,325),V(113,323),V(110,317),V(98,323),V(86,326),V(77,326),V(63,322),V(48,322)]),
            Art(folder,192,94,326,[V(73,288),V(112,289),V(53,242),V(91,244),V(91,195),V(42,270),V(163,267),V(93,314),V(93,325),V(137,304)],
                [V(188,323),V(112,322),V(110,321),V(98,325),V(86,326),V(73,323),V(66,320)]),
            Art(folder,194,96,324,[V(81,285),V(121,285),V(61,238),V(104,244),V(100,194),V(45,269),V(165,269),V(99,312),V(99,323),V(143,301)],
                [V(191,315),V(121,317),V(114,322),V(103,324),V(90,324),V(78,321),V(71,318)]),
            Art(folder,196,98,322,[V(88,284),V(128,286),V(69,235),V(114,242),V(110,192),V(46,267),V(163,267),V(106,310),V(105,321),V(143,299)],
                [V(190,321),V(117,321),V(107,322),V(98,322),V(87,319),V(78,314),V(65,315)]),
            Art(folder,198,100,318,[V(96,282),V(134,282),V(76,232),V(123,239),V(118,188),V(48,264),V(165,265),V(111,306),V(111,318),V(146,297)],
                [V(189,315),V(124,317),V(112,318),V(102,318),V(90,314),V(82,309),V(67,311)]),
            Art(folder,200,102,318,[V(102,282),V(139,285),V(83,231),V(132,239),V(124,188),V(49,265),V(171,264),V(116,306),V(117,317),V(150,296)],
                [V(193,321),V(126,319),V(111,318),V(98,316),V(88,311),V(81,307),V(73,313)])]
        keys=a.compactMap{$0}
        guard keys.count==a.count else{return nil}
    }
    private func face(_ index:Int)->CGImage {
        if let found=cache[index] {return found}
        let u=Double(index)/96
        let i=min(4,values.lastIndex(where:{$0<=u}) ?? 0)
        let t=(u-values[i])/(values[i+1]-values[i])
        let a=keys[i], b=keys[i+1]
        let landmarks=zip(a.marks,b.marks).map { (restMix($0,$1,t),$1-$0) }
        let ptr=plate.data!.assumingMemoryBound(to:Pixel.self)
        var mesh=[V]()
        for y in 0...41 {for x in 0...48 {
            let v=V(Double(4*x-95),Double(4*y-156))
            var sum=V.zero,mass=0.0
            for (k,d) in landmarks {
                let r=simd_distance_squared(v,k)+85
                let w=1/(r*r)
                sum+=d*w;mass+=w
            }
            mesh.append(sum/mass)
        }}
        for y in 0..<164 {for x in 0..<190 {
            let k=y/4*49+x/4,fx=Double(x%4)*0.25,fy=Double(y%4)*0.25
            let d=restMix(restMix(mesh[k],mesh[k+1],fx),restMix(mesh[k+49],mesh[k+50],fx),fy)
            let at=V(Double(x-95),Double(y-156))
            let l=a.sample(at-d*t), r=b.sample(at+d*(1-t))
            let w=Float(restEase(0.18,0.82,t))
            let v=abs(l.w-r.w)>72 ? (t<0.5 ? l:r) : l+(r-l)*w
            ptr[y*190+x]=Pixel(clamping:SIMD4<Int>(v.rounded(.toNearestOrEven)))
        }}
        let cg=plate.makeImage()!
        cache[index]=cg
        return cg
    }
    func draw(_ paint:RestPaint,_ m:RestMotion) {
        let c=paint.c
        let position=m.neck+V((m.look-0.5)*8+0.8*m.lag,-1.5+0.76*m.hair)
        let nod=restSmooth([(0,0),(2.98,0),(3.53,-0.034),(3.99,0.016),(4.49,0.127),(5.26,0.066),
                            (6.62,0.08),(7.59,0.01),(8.55,-0.065),(9.30,0.126),(9.78,0.185),(10,0.17)],m.t)
        let angle=m.lean*0.52+nod+0.009*m.lag+0.007*m.breath
        var head=face(Int((m.look*96).rounded()))
        if m.look==0 || m.look==1 {
            let glance=restEase(3.42,3.64,m.t)*(1-restEase(3.64,4.5,m.t))
            let down=restEase(4.49,4.78,m.t)
            var blink=0.0
            for at in [1.68,3.48,6.97,9.43] {
                blink=max(blink,restEase(at-0.081,at,m.t)*(1-restEase(at+0.024,at+0.157,m.t)))
            }
            if blink>0 || glance>0 || down>0 {
                let key=keys[m.look==0 ? 0:5]
                opened.clear(CGRect(x:0,y:0,width:190,height:164))
                opened.draw(head,in:CGRect(x:0,y:0,width:190,height:164))
                memcpy(eyelids.data!,opened.data!,190*164*4)
                for i in 0...1 {
                    let eye=key.marks[i]+V(95,156)
                    let wide=(m.look==0) == (i==1)
                    let w:Float=wide ? 28:21
                    drawPetEyeDirected(opened.data!.assumingMemoryBound(to:UInt32.self),
                        eyelids.data!.assumingMemoryBound(to:UInt32.self),190,164,
                        Float(eye.x)-w/2,Float(eye.y)-12,w,24,0.02,
                        Float(blink),Float(glance),0,Float(0.41*down))
                }
                head=eyelids.makeImage()!
            }
        }
        c.saveGState()
        c.translateBy(x:position.x,y:position.y)
        c.rotate(by:angle)
        c.translateBy(x:-95,y:8);c.scaleBy(x:1,y:-1)
        c.draw(head,in:CGRect(x:0,y:0,width:190,height:164))
        c.restoreGState()
    }
}
