// swiftc -O Tools/PrepareStrollGait.swift -o /tmp/stroll-gait
// /tmp/stroll-gait Assets/Stroll
// Offline preparation from 0.47. Leave the approach untouched except for the pin.
// Work in source coordinates with y increasing downwards. Lock the soles before
// fitting the upper body. The head leads the shoulder on the glance.
import AppKit
import simd

private typealias P = SIMD2<Double>
private typealias RGBA = SIMD4<Double>
private typealias Byte = SIMD4<UInt8>
private let root = URL(fileURLWithPath:CommandLine.arguments[1])
private let dest = root.appendingPathComponent("Gait")
try FileManager.default.createDirectory(at:dest,withIntermediateDirectories:true)
private let rect = CGRect(x:0,y:0,width:450,height:580)
private func unit(_ x:Double)->Double {min(1,max(0,x))}
private func smooth(_ a:Double,_ b:Double,_ x:Double)->Double {
    let t=unit((x-a)/(b-a))
    return t*t*(3-2*t)
}
private func lerp(_ a:Double,_ b:Double,_ t:Double)->Double {a+(b-a)*t}
private func mix(_ a:RGBA,_ b:RGBA,_ t:Double)->RGBA {a+(b-a)*t}
private func curve(_ keys:[(Double,Double)],_ x:Double)->Double {
    guard let i=keys.firstIndex(where:{$0.0>x}) else{return keys.last!.1}
    if i==0{return keys[0].1}
    let a=keys[i-1],b=keys[i]
    return lerp(a.1,b.1,(x-a.0)/(b.0-a.0))
}
private final class Frame {
    let c=CGContext(data:nil,width:450,height:580,bitsPerComponent:8,bytesPerRow:1800,
      space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    let p:UnsafeMutablePointer<Byte>
    init(_ file:String?=nil) {
        p=c.data!.assumingMemoryBound(to:Byte.self)
        if let file {
            let src=CGImageSourceCreateWithURL(root.appendingPathComponent(file+".png") as CFURL,nil)!
            c.draw(CGImageSourceCreateImageAtIndex(src,0,nil)!,in:rect)
        }
    }
    subscript(_ x:Int,_ y:Int)->RGBA {
        get {RGBA(p[y*450+x])}
        set {p[y*450+x]=Byte(clamping:SIMD4<Int>(newValue.rounded(.toNearestOrEven)))}
    }
    func at(_ v:P)->RGBA {
        if v.x<0 || v.x>=449 || v.y<0 || v.y>=579 {return .zero}
        let x=Int(v.x),y=Int(v.y),u=v.x-Double(x)
        return mix(mix(self[x,y],self[x+1,y],u),mix(self[x,y+1],self[x+1,y+1],u),v.y-Double(y))
    }
    func save(_ name:String) throws {
        let png=NSBitmapImageRep(cgImage:c.makeImage()!).representation(using:.png,properties:[:])!
        try png.write(to:dest.appendingPathComponent(name+".png"),options:.atomic)
    }
}
private let outKeys=(150...238).filter {$0%2==0 || (160...175).contains($0)}
private let flower = Frame("Walk22/198")
// Measured centres of the pin before the source briefly draws two of them.
private let pins:[Int:P] = [
    150:P(121,235),152:P(122,235),154:P(123,237),156:P(124,241),158:P(124,244),
    160:P(124,245),161:P(124,244),162:P(124,242),163:P(124,241),164:P(125,240),
    165:P(125,239),166:P(125,237),167:P(125,236),168:P(124,235),169:P(124,236),
    170:P(123,237),171:P(123,239),172:P(122,241),173:P(122,242),174:P(121,243),
    175:P(121,244),176:P(120,242),178:P(120,239),180:P(120,237),182:P(121,235),
    184:P(122,236),186:P(123,238),188:P(124,242),190:P(125,244),192:P(138,243)
]
private func anchorPin(_ f:Frame,_ n:Int,at point:P?=nil) {
    guard let centre=point ?? pins[n] else {return}
    // Reconnect the strands above and below the misplaced pin along their slope.
    for y in Int(centre.y)-15...Int(centre.y)+15 {
        for x in Int(centre.x)-16...Int(centre.x)+16 {
            let r=P(Double(x),Double(y))-centre
            let u=r.x-0.26*r.y
            let range=n==192 ? 10.0:14.0
            if abs(u)>=range {continue}
            let half=15.0*sqrt(1-pow(u/range,2))
            if abs(r.y)>=half {continue}
            let a=f.at(centre+P(u-0.26*half,-half))
            let b=f.at(centre+P(u+0.26*half,half))
            let v=0.5+0.5*r.y/half
            let tint=mix(a,b,v)
            f[x,y]=mix(f[x,y],tint,smooth(0,2,half-abs(r.y)))
        }
    }
    // Same flower, foreshortened on the far temple. It stays on this strand
    // as the boy faces the viewer, then meets the pin already drawn on 194.
    let xy=n==192 ? P(53,240):centre+P(-76.5,-1)
    let width=n==192 ? 0.80 : 0.68
    for y in Int(xy.y)-12...Int(xy.y)+12 { for x in Int(xy.x)-12...Int(xy.x)+12 {
        let r=P(Double(x),Double(y))-xy
        let u=P(r.x/width,r.y)
        let inside=smooth(11.7,9.2,simd_length(u))
        if inside>0 {
            let v=flower.at(P(75.5,233.5)+u)
            f[x,y]=mix(f[x,y],v,inside)
        }
    }}
}
private let human=[158.0,174,190,206,224,242]
private func beat(_ n:Double)->Double {
    if n<158 {return (n-158)/16}
    let i=human.lastIndex(where:{$0<=n})!
    return Double(i)+(n-human[i])/(human[i+1]-human[i])
}
private let cycle=Double.pi*2
private func bake(_ n:Int) throws {
    let f=Frame("Walk22/"+String(n))
    anchorPin(f,n)
    // Never rebalance the approach. Start the overlapping action on the turn.
    if n<=190 {try f.save(String(n));return}
    let result=Frame()
    let t=Double(n),phase=cycle*beat(t)
    let weight=smooth(190,199,t)
    let gait=weight*smooth(239,227,t)
    let arm=cos(phase*0.5-0.16)*gait
    let lag=cos(phase*0.5-0.87)*gait
    let bob=2.65*cos(phase-0.67)*gait
    let bounce=0.8*sin(phase-0.7)*gait
    let hair=sin(phase-1.15)*gait
    let hem=sin(phase*0.5-0.95)*gait
    let toe=curve([(190,0),(194,-1),(198,0),(200,2),(206,0),(212,0),(216,0),(220,2),
                   (224,0),(228,1),(230,-1),(232,-3),(234,-9),(236,-17),(238,-23)],t)
    let catPhase=cycle*curve([(188,0),(194,0.5),(200,1),(206,1.5),(212,2),(216,2.5),(222,3),(228,3.5),(234,4),(238,4.3)],t)
    let spring=cos(catPhase-0.15)*smooth(239,230,t)*weight
    let tail=(sin(catPhase*0.5-0.8)*11.8+sin(catPhase-0.65)*2.2)*weight
    for iy in 171...578 {
        let y=Double(iy)
        let trunk=smooth(548,438,y), head=smooth(336,312,y)
        let fringe=smooth(249,192,y), sleeve=smooth(339,425,y)*smooth(466,437,y)
        let belt=smooth(364,417,y)*smooth(475,446,y)
        let edge=smooth(405,435,y)*smooth(457,443,y)
        let sole=smooth(454,537,y),ground=smooth(561,524,y)
        for ix in 0..<444 {
            let x=Double(ix)
            var dx=0.0,dy=0.0
            if ix>207 {
                if iy<357 {continue}
                let tip=smooth(389,415,x)*smooth(516,477,y)
                let rear=smooth(306,384,x)
                dy = (-3.3*spring+1.5*sin(catPhase)*rear*weight)*ground-tip*tail
                dx = 1.55*spring*(x-319)/88*ground - 0.20*tip*tail
                dx += 1.65*sin(catPhase-0.4)*smooth(507,556,y)*(1-2*rear)*weight
            } else {
                let left=smooth(69,47,x),right=smooth(85,125,x),strap=smooth(110,147,x)
                dx=toe*sole*smooth(67,93,x)
                dy=bob*trunk+head*bounce
                dx += sleeve*arm*(right-left)*5.4
                dx += strap*belt*(lag*2.9-arm*1.1)
                dy += strap*belt*(2.1*sin(phase-1.05)*gait-0.9*lag)
                dx += edge*hem*2.3
                dy += edge*sin(phase-1.2)*gait*1.35
                let lock=max(fringe,smooth(43,64,abs(x-98)))
                dx += head*lock*(1.65*hair+0.7*lag)
                dy += head*lock*hair*0.95
            }
            result[ix,iy]=f.at(P(x-dx,y-dy))
        }
    }
    try result.save(String(n))
}
for n in outKeys {try autoreleasepool {try bake(n)}}


// Optional white-background movie prefix. Preserve each original drawing
// including duplicate exposures. Only the hairpin patch changes.
if CommandLine.arguments.count==3 {
    let original=URL(fileURLWithPath:CommandLine.arguments[2])
    let prefix=original.appendingPathComponent("Prefix")
    try FileManager.default.createDirectory(at:prefix,withIntermediateDirectories:true)
    for n in 0..<190 {
        try autoreleasepool {
            let key=String(format:"%03d",n)
            let f=Frame()
            let url=original.appendingPathComponent("Walk22/"+key+".png")
            let src=CGImageSourceCreateWithURL(url as CFURL,nil)!
            f.c.draw(CGImageSourceCreateImageAtIndex(src,0,nil)!,in:rect)
            var sum=P.zero, mass=0.0
            for y in 213...263 {for x in 103...145 {
                let a=f[x,y]
                if a.x>190 && a.x-a.y>31 && a.z-a.y > -16 && a.w>192 {
                    sum+=P(Double(x),Double(y));mass+=1
                }
            }}
            precondition(mass>=15,"Check pin at \(key)")
            let centre=(sum/mass).rounded(.toNearestOrEven)
            anchorPin(f,n,at:centre)
            let png=NSBitmapImageRep(cgImage:f.c.makeImage()!).representation(using:.png,properties:[:])!
            try png.write(to:prefix.appendingPathComponent(key+".png"))
        }
    }
}
