// swiftc -O Tools/PrepareStrollInbetweens.swift -o /tmp/inbetweens
// /tmp/inbetweens Assets/Stroll
// Offline only. Interpolate the doubled drawings on the turn and the
// weight shift into sitting. The transparent silhouettes must stay sharp.
import AppKit
import Vision
import simd

let source = URL(fileURLWithPath:CommandLine.arguments[1])
let destination = source.appendingPathComponent("Inbetweens")
try FileManager.default.createDirectory(at:destination,withIntermediateDirectories:true)
let w = 450, h = 580
let colorSpace = CGColorSpace(name:CGColorSpace.sRGB)!
func buffer() -> CGContext {
    CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:colorSpace,
              bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
}
func read(_ frame:Int) -> CGContext {
    let url = source.appendingPathComponent(String(format:"%03d.png",frame))
    let image = NSImage(contentsOf:url)!.cgImage(forProposedRect:nil,context:nil,hints:nil)!
    let c = buffer()
    c.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
    return c
}

typealias Point = SIMD2<Float>
typealias Pixel = SIMD4<UInt8>
func flow(_ a:CGImage, _ b:CGImage) throws -> [Point] {
    let request = VNGenerateOpticalFlowRequest(targetedCGImage:b,options:[:])
    request.revision = VNGenerateOpticalFlowRequestRevision1
    request.computationAccuracy = .high
    request.outputPixelFormat = kCVPixelFormatType_TwoComponent32Float
    try VNImageRequestHandler(cgImage:a,options:[:]).perform([request])
    let map = request.results![0].pixelBuffer
    CVPixelBufferLockBaseAddress(map,.readOnly)
    defer {CVPixelBufferUnlockBaseAddress(map,.readOnly)}
    var vectors:[Point] = []
    vectors.reserveCapacity(w*h)
    for y in 0..<h {
        let row = CVPixelBufferGetBaseAddress(map)! + y*CVPixelBufferGetBytesPerRow(map)
        vectors.append(contentsOf:UnsafeBufferPointer(start:row.assumingMemoryBound(to:Point.self),count:w))
    }
    return vectors
}

// Smooth the flow rather than the ink. Without this, a fast hand motion
// can split a sleeve edge into several conflicting directions.
func smoothed(_ vectors:[Point]) -> [Point] {
    var v = vectors
    let r = 11
    var copy = v
    for _ in 0..<2 {
        for y in 0..<h {
            var t = Point.zero
            for x in -r..<w {
                t += v[y*w+min(w-1,x+r)]
                if x-r > 0 {t -= v[y*w+x-r-1]}
                if x>=0 {copy[y*w+x] = t/Float(min(x+r+1,2*r+1))}
            }
        }
        for x in 0..<w {
            var t = Point.zero
            for y in -r..<h {
                t += copy[min(h-1,y+r)*w+x]
                if y-r>0 {t -= copy[(y-r-1)*w+x]}
                if y>=0 {v[y*w+x] = t/Float(min(y+r+1,2*r+1))}
            }
        }
    }
    return v
}
func between(_ i:Int, _ j:Int) throws {
    let a = read(i), c = buffer()
    defer {withExtendedLifetime(a) {}}
    let forward = try smoothed(flow(a.makeImage()!, read(j).makeImage()!))
    let p = a.data!.assumingMemoryBound(to:Pixel.self)
    let result = c.data!.assumingMemoryBound(to:Pixel.self)
    func flowAt(_ point:Point)->Point {
        let v=simd_clamp(point,.zero,Point(Float(w-2),Float(h-2)))
        let l=SIMD2<Int>(v), u=v-Point(l)
        let k=l.y*w+l.x
        let a=forward[k]*(1-u.x)+forward[k+1]*u.x
        let b=forward[k+w]*(1-u.x)+forward[k+w+1]*u.x
        return a*(1-u.y)+b*u.y
    }
    func sample(_ data:UnsafePointer<Pixel>, _ xy:Point) -> SIMD4<Float> {
        let clamped = simd_clamp(xy,.zero,Point(Float(w-2),Float(h-2)))
        let origin = SIMD2<Int>(clamped)
        let t = clamped-Point(origin)
        let k = origin.y*w+origin.x
        let upper = SIMD4<Float>(data[k])*(1-t.x) + SIMD4<Float>(data[k+1])*t.x
        let lower = SIMD4<Float>(data[k+w])*(1-t.x) + SIMD4<Float>(data[k+w+1])*t.x
        return upper*(1-t.y) + lower*t.y
    }
    for k in 0..<(w*h) {
        let xy = Point(Float(k%w),Float(k/w))
        var f = forward[k]
        for _ in 0..<3 { f = flowAt(xy-f*0.5) }
        let value=sample(p,xy-f*0.5)
        result[k] = Pixel(clamping:SIMD4<Int>(value.rounded(.toNearestOrEven)))
    }
    let name = j == i+2 ? String(format:"%03d.png",i+1) : String(format:"%03d-half.png",i)
    let file = destination.appendingPathComponent(name)
    try NSBitmapImageRep(cgImage:c.makeImage()!).representation(using:.png,properties:[:])!.write(to:file)
}

// The turn uses paired exposures. While sitting, keep both originals
// and add an extra pose halfway between them.
for i in stride(from:30,through:46,by:2) { try autoreleasepool {try between(i,i+2)} }
for i in 162...174 { try autoreleasepool {try between(i,i+1)} }
