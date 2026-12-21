// swiftc -O Tools/PrepareStrollSteps.swift -o /tmp/stroll-steps
// /tmp/stroll-steps Assets/Stroll
// Close the two gait cycles from the original walk. All coordinates are
// measured on the transparent 450 x 580 frames, with the ground at y=567.
import AppKit
import simd

private let root = URL(fileURLWithPath:CommandLine.arguments[1])
private let output = root.appendingPathComponent("Steps")
private let w = 450, h = 580
private typealias Pixel = SIMD4<UInt8>
private func canvas() -> CGContext {
    CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
              space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
}

private func mix(_ a:Double, _ b:Double, _ t:Double) -> Double { a+(b-a)*min(1,max(0,t)) }
private func ease(_ x:Double) -> Double {
    let t = min(1,max(0,x))
    return t*t*(3-2*t)
}

private func prepare(_ frame: Int, _ name: String, at source: (Double,Double) -> (Double,Double)) throws {
    let src = canvas(), dst = canvas()
    defer { withExtendedLifetime(src) {} }
    let url = root.appendingPathComponent(String(format:"%03d.png",frame))
    let image = NSImage(contentsOf:url)!.cgImage(forProposedRect:nil,context:nil,hints:nil)!
    src.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
    let p = src.data!.assumingMemoryBound(to:Pixel.self)
    let q = dst.data!.assumingMemoryBound(to:Pixel.self)
    for y in 0..<h {
        for x in 0..<w {
            let (u,v) = source(Double(x),Double(y))
            guard u >= 0, v >= 0, u < Double(w-1), v < Double(h-1) else { continue }
            let l = Int(u), t = Int(v), i = t*w+l
            let fx = Float(u-Double(l)), fy = Float(v-Double(t))
            let top = SIMD4<Float>(p[i])*(1-fx) + SIMD4<Float>(p[i+1])*fx
            let bottom = SIMD4<Float>(p[i+w])*(1-fx) + SIMD4<Float>(p[i+w+1])*fx
            let pixel = top*(1-fy)+bottom*fy
            q[y*w+x] = Pixel(clamping:SIMD4<Int>(pixel.rounded(.toNearestOrEven)))
        }
    }
    let png = NSBitmapImageRep(cgImage:dst.makeImage()!).representation(using:.png,properties:[:])!
    try png.write(to:output.appendingPathComponent(name+".png"),options:.atomic)
}

// At the cut the near shoe bears weight. The far shoe passes behind
// the supporting shin and the free hand passes the shoulder line.
private func sideStep(_ n: Int) throws {
    let fromStart = n >= 29
    let blend = Double(n-27)/4
    try prepare(fromStart ? 0 : 27,"side-\(n)") { x,y in
        if x > 200 {
            let paw = ease((y-508)/40)*(1-ease((x-313)/29))
            let lift = paw*sin(.pi*blend)
            let reach = fromStart ? (1-blend)*12 : blend*12
            return (x-reach*paw,y+lift*9)
        }
        let arm = ease((y-340)/94)*(1-ease((y-452)/32))
        let leg = ease((y-457)/76)
        let swing = 1-ease((x-86)/19)
        let hand = fromStart ? 25*(1-blend) : -25*blend
        let stride = fromStart ? mix(-11,17,swing)*(1-blend)*2 : 5.5*Double(n-27)
        return (x-arm*hand-leg*stride,y+leg*swing*(fromStart ? 10*(1-blend) : 0))
    }
}

// The source camera zooms out as the cat settles. Remove that camera
// motion before repeating the steps and keep the natural head bob.
private func headStep(_ n: Int, closing: Bool) throws {
    let tops = [66,69,72,76,81,80,79,78,79,80,83,81,80,78,75,75,77,78,80,82,81,81,80,78,73,70,67,64,60,57,54]
    let centers = [193,194,195,196,197,198,200,202,204,206,207,208,210,212,213,215,217,218,218,218,219,219,219,219,219,218,218,218,219,219,219]
    let frame = n <= 162 ? n : (n == 163 ? 162 : 142)
    let settle = closing ? ease(Double(n-142)/8) : 0
    let steady = ease(Double(n-132)/10)
    let targetY = mix(66+5*cos(.pi*Double(n-142)/6),54,settle)
    let targetX = mix(193,218,steady)
    let dx = targetX-Double(centers[frame-132])
    let dy = targetY-Double(tops[frame-132])
    let name = (closing ? "stop-" : "head-")+String(n)
    try prepare(frame,name) { x,y in
        let leg = ease((y-439)/99)
        let rear = 1-ease((x-195)/29)
        var foot = 0.0, lift = 0.0
        if n < 142 {
            let k = Double(n-132)/10
            let rearX = [175,173,170,165,162,159,155,151,144,136]
            let frontX = [235,235,234,233,233,237,240,244,246,250]
            let support = 175-31*k*k - Double(rearX[n-132])
            let advance = 235+30*ease(k) - Double(frontX[n-132])
            foot = mix(advance,support,rear)
            lift = (1-rear)*sin(.pi*k)*11
        } else if n < 150 {
            let heel = [254,249,244,239,235,229,225,225]
            let toe = [132,147,158,168,179,188,196,205]
            let back = [151,158,165,173,181,189,196,205]
            let support = 265-7.6*Double(n-142)-Double(heel[n-142])
            foot = mix(support,Double(back[n-142]-toe[n-142]),rear)
            if n == 142 && !closing { lift = 1-rear }
        } else if n < 154 {
            foot = -Double(n-150)*3
        } else if n <= 163 {
            let heel = [264,261,255,249,244,239,234,229,225,225]
            let support = 265-7.6*Double(n-154)-Double(heel[n-154])
            foot = n >= 159 ? support : support*ease((x-177)/25)
        } else {
            let k = Double(n-164)
            foot = mix(-15+14*k,49-15*k,rear)
            lift = (1-rear)*(11-5*k)
        }
        let xShift = mix(dx,foot,leg)
        let yShift = dy*(1-ease((y-321)/235))
        return (x-xShift,y-yShift+leg*lift)
    }
}

try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
for n in 27...30 { try autoreleasepool {try sideStep(n)} }
for n in 132...165 { try autoreleasepool {try headStep(n,closing:false)} }
for n in 143...149 { try autoreleasepool {try headStep(n,closing:true)} }

// The video turns before the far shoe reappears. Carry the swinging leg
// through that occlusion behind the supporting shin. Both shoes and trouser
// legs are sampled from the corresponding forward stride in this clip.
private func bridge(_ name:String, home:Bool, phase:Int) throws {
    func bitmap(_ file:URL) -> CGContext {
        let c = canvas()
        let cg = NSImage(contentsOf:file)!.cgImage(forProposedRect:nil,context:nil,hints:nil)!
        c.draw(cg,in:CGRect(x:0,y:0,width:w,height:h))
        return c
    }
    let url = output.appendingPathComponent(name+".png")
    let pose = bitmap(url)
    let contact = bitmap(home ? output.appendingPathComponent("head-142.png") : root.appendingPathComponent("000.png"))
    let dst = canvas()
    defer {withExtendedLifetime((pose,contact)) {}}
    typealias RGBA = SIMD4<Float>
    func sample(_ c:CGContext, _ x:Double, _ y:Double) -> RGBA {
        guard x>=0, y>=0, x<449, y<579 else {return .zero}
        let p = c.data!.assumingMemoryBound(to:Pixel.self)
        let i = Int(y)*w+Int(x)
        let u = Float(x-Double(Int(x))), v = Float(y-Double(Int(y)))
        return (RGBA(p[i])*(1-u)+RGBA(p[i+1])*u)*(1-v) + (RGBA(p[i+w])*(1-u)+RGBA(p[i+w+1])*u)*v
    }
    let q = dst.data!.assumingMemoryBound(to:Pixel.self)
    let arm = (home ? [4.0,9,-9,-5] : [0.0,-2,3,1])[phase]
    for row in 0..<h {
        let y = Double(row)
        let shin = ease((y-463)/78)
        let armHeight = ease((y-327)/100)*(1-ease((y-443)/28))
        let mixLegs = Float(ease((y-(home ? 452:463))/25))
        for col in 0..<w {
            let x = Double(col)
            let reach = home ? ease((x-162)/36)*(1-ease((x-222)/46)) : ease((x-74)/26)
            var rgba = sample(pose,x-arm*reach*armHeight,y)
            if mixLegs > 0 && phase>0 && (home || x<192) {
                // Ankle positions for the grounded and the lifted foot are
                // independent. The knee leads the ankle during the swing.
                let support = (home ? [0.0,44,33,17] : [0.0,-25,-16,-8])[phase]
                let swing = (home ? [0.0,-54,-36,-17] : [0.0,42,25,11])[phase]
                let lift = (home ? [0.0,25,16,8] : [0.0,24,14,6])[phase]
                let u = x-support*ease((y-427)/107)
                let v = y+lift*ease((y-461)/65)
                let f = x-swing*shin
                let nearEdge = home ? mix(218,228,(y-455)/88) : mix(94,105,(y-480)/70)
                let farEdge = home ? mix(218,228,(v-455)/88) : mix(94,105,(v-480)/70)
                var near = sample(contact,u,y)
                var far = sample(contact,f,v)
                if home ? u>nearEdge : u<nearEdge {near = .zero}
                if home ? f<farEdge : f>farEdge {far = .zero}
                // Above the knee only mix the trouser fabric. The bag and
                // jacket edges keep the silhouette of the original pose.
                let legs = near + far*(1-near.w/255)
                let amount = mixLegs < 1 && legs.w > rgba.w ? mixLegs*mixLegs : mixLegs
                rgba = rgba*(1-amount)+legs*amount
            }
            q[row*w+col] = Pixel(clamping:SIMD4<Int>(rgba.rounded(.toNearestOrEven)))
        }
    }
    let image = NSBitmapImageRep(cgImage:dst.makeImage()!)
    try image.representation(using:.png,properties:[:])!.write(to:url,options:.atomic)
}
for n in 28...30 {try autoreleasepool {try bridge("side-\(n)",home:false,phase:n-27)}}
for n in 162...165 {try autoreleasepool {try bridge("head-\(n)",home:true,phase:n-162)}}
