// Historical 0.49 experiment only. 0.50 uses the original 0.47 carry drawings.
// swiftc -O Tools/PrepareCarry22.swift -o /tmp/carry22
// /tmp/carry22 Assets/Stroll
// Keep the full unscaled walk intact. Only the passenger is composited.
import AppKit
private let root = URL(fileURLWithPath:CommandLine.arguments[1])
private let folder = root.appendingPathComponent("Walk22")
private func read(_ path:String) -> CGImage {
    let src=CGImageSourceCreateWithURL(root.appendingPathComponent(path) as CFURL,nil)!
    return CGImageSourceCreateImageAtIndex(src,0,nil)!
}
private func canvas()->CGContext {
    CGContext(data:nil,width:450,height:580,bitsPerComponent:8,bytesPerRow:1800,
              space:CGColorSpace(name:CGColorSpace.sRGB)!,
              bitmapInfo:CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
}
private let top = read("Steps/head-146.png")
private let full = CGRect(x:0,y:0,width:450,height:580)
private func polygon(_ pts:[CGFloat])->CGPath {
    let p=CGMutablePath()
    p.move(to:CGPoint(x:pts[0],y:pts[1]))
    for j in stride(from:2,to:pts.count,by:2) {p.addLine(to:CGPoint(x:pts[j],y:pts[j+1]))}
    p.closeSubpath()
    return p
}
private let passenger=polygon([118,25,340,25,328,165,315,176,309,182,301,186,293,194,282,200,
    275,194,268,194,262,190,256,182,251,178,243,181,230,189,222,190,218,188,
    219,182,223,174,215,173,211,177,204,177,200,174,201,185,198,190,190,190,
    181,183,176,176,167,170,118,162])
private let tail=polygon([301,177,315,174,355,174,354,230,312,230,302,194])
private func part(_ c:CGContext,_ path:CGPath) {
    c.saveGState()
    c.addPath(path); c.clip()
    c.translateBy(x:0,y:580); c.scaleBy(x:1,y:-1)
    c.draw(top,in:full)
    c.restoreGState()
}
private let frames=(150...232).filter { $0%2==0 || (160...175).contains($0) }
// Track the crown across the change in gaze. The isolated hair strand is
// not a supporting surface, so the middle of the hairline sets the height.
private func crown(_ n:Int)->CGPoint {
    let c=canvas()
    c.draw(read("Walk22/\(n).png"),in:full)
    let p=c.data!.assumingMemoryBound(to:UInt32.self)
    var xSum=0, mass=0
    for y in 208..<287 {for x in 10...190 where p[y*450+x]>>24 > 160 {xSum+=x;mass+=1}}
    let x=Double(xSum)/Double(mass)
    var heights=[Int]()
    for i in (Int(x)-29)...(Int(x)+29) {
        if let y=(180...255).first(where:{p[$0*450+i]>>24>170}) {heights.append(y)}
    }
    return CGPoint(x:320-x,y:Double(heights.sorted()[heights.count/2]))
}
private let crowns=frames.map{crown($0)}
private func make(_ i:Int) throws {
    let n=frames[i]
    let c=canvas()
    let previous=crowns[max(0,i-1)],next=crowns[min(i+1,crowns.count-1)],mid=crowns[i]
    let x=0.25*previous.x+0.6*mid.x+0.15*next.x
    let y=0.25*previous.y+0.6*mid.y+0.15*next.y
    let a = Double(n-150)*Double.pi/16
    let dx=x-224,dy=y-174+0.8*sin(a*2.0-0.5)
    // Mirror the human directly in pixel space, including the arms, strap,
    // bag and original gait. Do not reflect the other cat onto the ground.
    c.saveGState()
    c.translateBy(x:321,y:0);c.scaleBy(x:-1,y:1)
    c.clip(to:CGRect(x:0,y:0,width:201,height:580))
    c.interpolationQuality = .none
    c.draw(read("Walk22/\(n).png"),in:full)
    c.restoreGState()
    c.translateBy(x:0,y:580);c.scaleBy(x:1,y:-1)
    c.translateBy(x:dx+224,y:dy+174)
    c.rotate(by:0.018*sin(a-0.25))
    c.translateBy(x:-224,y:-174)
    c.interpolationQuality = .high
    c.saveGState()
    c.translateBy(x:305,y:181)
    c.rotate(by:-0.38+0.45*sin(a*0.8+0.35))
    c.translateBy(x:-305,y:-181)
    part(c,tail)
    c.restoreGState()
    part(c,passenger)
    let data=NSBitmapImageRep(cgImage:c.makeImage()!).representation(using:.png,properties:[:])!
    try data.write(to:folder.appendingPathComponent("carry-\(n).png"),options:.atomic)
}
for i in frames.indices {try autoreleasepool {try make(i)}}
