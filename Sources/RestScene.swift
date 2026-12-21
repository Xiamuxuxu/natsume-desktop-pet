import AppKit
import Accelerate

/// A single camera for the entire ten-second scene. The desktop version
/// shares these poses, with the camera cropped to the moving stage.
@MainActor final class RestScene {
    static let duration=10.0
    private let face:RestPortrait
    init?(folder:URL) {
        guard let art=RestPortrait(folder) else{return nil}
        face=art
    }
    func draw(in c:CGContext,at age:Double) {
        c.saveGState()
        c.setShouldAntialias(true)
        c.interpolationQuality = .high
        let p=RestPaint(c)
        let m=RestMotion(age)
        p.actor(m,face)
        RestCompanion(age).draw(p)
        c.restoreGState()
    }

    // A fixed paper texture, independent of the animation clock. Mixing it
    // with soft light preserves pure white and avoids temporal noise.
    private lazy var paper:CGImage={
        let size=512
        var seed:UInt64=82739
        func random()->Double {
            seed=seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed>>40)/16777216-0.5
        }
        let pixels=CGContext(data:nil,width:size,height:size,bitsPerComponent:8,bytesPerRow:size,
                    space:CGColorSpaceCreateDeviceGray(),bitmapInfo:0)!
        let p=pixels.data!.assumingMemoryBound(to:UInt8.self)
        let noise=(0..<(size*size)).map{_ in random()}
        func grain(_ x:Int,_ y:Int,_ scale:Int)->Double {
            let i=x/scale,j=y/scale
            let u=Double(x%scale)/Double(scale),v=Double(y%scale)/Double(scale)
            func n(_ a:Int,_ b:Int)->Double {noise[(a%(size/scale))+(b%(size/scale))*size]}
            let a=n(i,j)*(1-u)+n(i+1,j)*u
            let b=n(i,j+1)*(1-u)+n(i+1,j+1)*u
            return a+(b-a)*v
        }
        for i in 0..<(size*size) {
            let x=i%size,y=i/size
            let f=112*noise[i]+90*grain(x,y,4)+56*grain(x,y,16)+64*grain(x,y,64)
            p[i]=UInt8(clamping:Int(128+f))
        }
        return pixels.makeImage()!
    }()
    private var softened:CGContext?
    func movie(in c:CGContext,at age:Double) {
        let w=Double(c.width),h=Double(c.height)
        c.saveGState()
        c.setFillColor(gray:1,alpha:1);c.fill(CGRect(x:0,y:0,width:w,height:h))
        c.translateBy(x:w*0.5,y:h*0.123)
        c.scaleBy(x:h/502,y:-h/502)
        c.translateBy(x:-452,y:0)
        draw(in:c,at:age)
        c.restoreGState()
        c.saveGState()
        c.setBlendMode(.softLight);c.setAlpha(0.32)
        c.draw(paper,in:CGRect(x:0,y:0,width:512,height:512),byTiling:true)
        c.restoreGState()
        if softened?.width != c.width || softened?.height != c.height {
            softened=CGContext(data:nil,width:c.width,height:c.height,bitsPerComponent:8,bytesPerRow:c.bytesPerRow,
                             space:RestPaint.space,bitmapInfo:c.bitmapInfo.rawValue)
        }
        if let scratch=softened,let src=c.data,let dst=scratch.data {
            var a=vImage_Buffer(data:src,height:vImagePixelCount(c.height),width:vImagePixelCount(c.width),rowBytes:c.bytesPerRow)
            var b=vImage_Buffer(data:dst,height:a.height,width:a.width,rowBytes:c.bytesPerRow)
            if vImageTentConvolve_ARGB8888(&a,&b,nil,0,0,3,3,nil,vImage_Flags(kvImageEdgeExtend))==kvImageNoError {
                memcpy(src,dst,c.height*c.bytesPerRow)
            }
        }
    }
}

extension RestScene {
    private static let scale=0.745
    static func displacement(_ age:Double)->Double {
        (500-RestMotion(age).hip.x)*scale
    }
    static func cat(at age:Double,x:Double)->Bool {
        x>81+(RestCompanion(age).x-RestMotion(age).hip.x-105)*scale
    }
    func desktop(in c:CGContext,at age:Double)->NSImage? {
        let m=RestMotion(age)
        c.clear(CGRect(x:0,y:0,width:450,height:580))
        c.saveGState()
        c.translateBy(x:81-m.hip.x*Self.scale,y:13)
        c.scaleBy(x:Self.scale,y:-Self.scale)
        draw(in:c,at:age)
        c.restoreGState()
        guard let frame=c.makeImage() else{return nil}
        return NSImage(cgImage:frame,size:.zero)
    }
}
